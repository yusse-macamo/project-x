import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:project_x/funcionalidades/corrida/dominio/corrida.dart';
import 'package:project_x/funcionalidades/inicio/dados/repositorio_precos.dart';
import 'package:project_x/funcionalidades/inicio/dominio/excecao_precos.dart';
import 'package:project_x/funcionalidades/inicio/dominio/tipo_veiculo.dart';
import 'package:project_x/funcionalidades/localizacao/dominio/coordenada.dart';
import 'package:project_x/nucleo/configuracao/configuracao_supabase.dart';
import 'package:project_x/nucleo/constantes/padrao_capulana.dart';
import 'package:project_x/nucleo/supabase/cliente_supabase.dart';

/// Lado do passageiro. O servidor conduz a corrida: o passageiro pede, e o
/// resto (aceitar, iniciar com o código, terminar) é o motorista que faz;
/// a app só acompanha com [acompanhar].
abstract interface class RepositorioCorrida {
  /// `true` enquanto o motorista for fictício. Os ecrãs têm de o dizer.
  bool get modoDeTeste;

  Future<PedidoEnviado> pedir(PedidoCorrida pedido);

  /// Consulta o servidor de poucos em poucos segundos. Falhas de rede não
  /// fecham o stream: a próxima consulta tenta de novo.
  Stream<SituacaoCorrida> acompanhar(String corridaId);

  /// Motorista e código de subida, depois de a corrida ser aceite.
  Future<Corrida> detalhes(PedidoEnviado enviado, PedidoCorrida pedido);

  Future<void> cancelar(String corridaId);
  Future<void> avaliar(AvaliacaoCorrida avaliacao);
  Future<List<ViagemPassada>> historico();
  Future<void> registarSos(String? corridaId, Coordenada? posicao);

  /// A corrida que ficou a decorrer (app fechada a meio), para retomar.
  Future<({PedidoEnviado enviado, PedidoCorrida pedido})?> corridaAtiva();
}

/// Lado do motorista. O controlador decide quando consultar; cada método é
/// uma só chamada ao servidor.
abstract interface class RepositorioPedidosMotoqueiro {
  bool get modoDeTeste;
  String? get codigoDeTeste;

  Future<void> atualizarPosicao(Coordenada posicao, {required bool disponivel});
  Future<List<PedidoParaMotoqueiro>> pedidosDisponiveis();

  /// Devolve o pedido com o telefone do passageiro.
  Future<PedidoParaMotoqueiro> aceitar(PedidoParaMotoqueiro pedido);

  /// Lança [ExcecaoCorrida] se o código não for o do passageiro.
  Future<void> iniciar(PedidoParaMotoqueiro pedido, String codigo);
  Future<void> terminar(PedidoParaMotoqueiro pedido);
  Future<void> cancelar(PedidoParaMotoqueiro pedido);
  Future<EstadoServidorCorrida?> estado(String corridaId);

  /// A corrida aceite que ficou a decorrer (app fechada a meio).
  Future<({PedidoParaMotoqueiro pedido, EstadoServidorCorrida estado})?>
  corridaAtiva();

  /// Corridas terminadas hoje e quanto renderam.
  Future<({int corridas, double ganhos})> resumoHoje();
}

const Duration _intervaloConsulta = Duration(seconds: 3);

int _minutosDeViagem(double km) => max(2, (km * 3.2).round());

// ---------------------------------------------------------------------------
// Simulados (sem Supabase)
// ---------------------------------------------------------------------------

class _CorridaSimulada {
  _CorridaSimulada(this.pedido, this.enviado) : inicio = DateTime.now();

  final PedidoCorrida pedido;
  final PedidoEnviado enviado;
  final DateTime inicio;
  bool cancelada = false;
  bool registada = false;
}

/// Um motorista fictício aceita ao fim de 4 s, chega em 30 s, "introduz o
/// código" aos 36 s e termina aos 76 s.
class RepositorioCorridaSimulado implements RepositorioCorrida {
  RepositorioCorridaSimulado({required this._precos});

  final RepositorioPrecos _precos;
  final Random _aleatorio = Random();
  final Map<String, _CorridaSimulada> _corridas = <String, _CorridaSimulada>{};
  final List<ViagemPassada> _historico = <ViagemPassada>[];

  @override
  bool get modoDeTeste => true;

  @override
  Future<PedidoEnviado> pedir(PedidoCorrida pedido) async {
    await Future<void>.delayed(const Duration(milliseconds: 800));
    final Map<TipoVeiculo, double> precos;
    try {
      precos = await _precos.estimarPrecos(
        origem: pedido.origem,
        destino: pedido.destino,
        modo: pedido.modoPreco,
      );
    } on ExcecaoPrecos catch (e) {
      throw ExcecaoCorrida(e.mensagem);
    }
    final double? precoBase = precos[pedido.tipoVeiculo];
    if (precoBase == null) {
      throw const ExcecaoCorrida(
        'Este veículo não está disponível agora. Escolhe outro.',
      );
    }
    final double preco =
        precoBase + (pedido.comCarga ? (_precos.extraCargaMt ?? 0) : 0);
    final int? nota = pedido.notaPagamento;
    if (nota != null && nota < preco) {
      throw const ExcecaoCorrida(
        'Essa nota não chega para o preço. Escolhe uma nota maior.',
      );
    }
    final PedidoEnviado enviado = PedidoEnviado(
      id: 'c-${DateTime.now().millisecondsSinceEpoch}',
      preco: preco,
      distanciaKm: pedido.origem.distanciaEmMetrosAte(pedido.destino) / 1000,
    );
    _corridas[enviado.id] = _CorridaSimulada(pedido, enviado);
    return enviado;
  }

  @override
  Stream<SituacaoCorrida> acompanhar(String corridaId) async* {
    final _CorridaSimulada? corrida = _corridas[corridaId];
    if (corrida == null) {
      return;
    }
    final Coordenada origem = corrida.pedido.origem;
    final Coordenada destino = corrida.pedido.destino;
    final Coordenada partida = Coordenada(
      latitude: origem.latitude + 0.004,
      longitude: origem.longitude - 0.001,
    );
    while (true) {
      final double s =
          DateTime.now().difference(corrida.inicio).inMilliseconds / 1000;
      final SituacaoCorrida situacao;
      if (corrida.cancelada) {
        situacao = const SituacaoCorrida(
          estado: EstadoServidorCorrida.cancelada,
          canceladaPorMim: true,
        );
      } else if (s < 4) {
        situacao = const SituacaoCorrida(estado: EstadoServidorCorrida.pedida);
      } else if (s < 36) {
        situacao = SituacaoCorrida(
          estado: EstadoServidorCorrida.aceite,
          posicaoMotoqueiro: partida.interpolarAte(
            origem,
            min(1, (s - 4) / 26),
          ),
        );
      } else if (s < 76) {
        situacao = SituacaoCorrida(
          estado: EstadoServidorCorrida.emCurso,
          posicaoMotoqueiro: origem.interpolarAte(destino, (s - 36) / 40),
          iniciadaEm: corrida.inicio.add(const Duration(seconds: 36)),
        );
      } else {
        if (!corrida.registada) {
          corrida.registada = true;
          _historico.insert(
            0,
            ViagemPassada(
              id: corridaId,
              tipoVeiculo: corrida.pedido.tipoVeiculo,
              origemNome: corrida.pedido.origemNome,
              destinoNome: corrida.pedido.destinoNome,
              distanciaKm: corrida.enviado.distanciaKm,
              preco: corrida.enviado.preco,
              data: DateTime.now(),
              motoqueiroNome: 'Abílio',
            ),
          );
        }
        situacao = SituacaoCorrida(
          estado: EstadoServidorCorrida.terminada,
          preco: corrida.enviado.preco,
        );
      }
      yield situacao;
      if (situacao.estado == EstadoServidorCorrida.terminada ||
          situacao.estado == EstadoServidorCorrida.cancelada) {
        return;
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
  }

  @override
  Future<Corrida> detalhes(PedidoEnviado enviado, PedidoCorrida pedido) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return Corrida(
      id: enviado.id,
      pedido: pedido,
      motoqueiro: const MotoqueiroAtribuido(
        nome: 'Abílio M.',
        avaliacao: 4.8,
        viagens: 312,
        numeroColete: '027',
        matricula: 'AFR 482 MP',
        descricaoVeiculo: 'Mota Boxer branca',
        telefone: '841234567',
        praca: 'praça das Bombas',
        registadoNaAssociacao: true,
        temCapaceteExtra: true,
      ),
      preco: enviado.preco,
      distanciaKm: enviado.distanciaKm,
      minutosViagem: _minutosDeViagem(enviado.distanciaKm),
      codigoSubida: (1000 + _aleatorio.nextInt(9000)).toString(),
    );
  }

  @override
  Future<void> cancelar(String corridaId) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final _CorridaSimulada? corrida = _corridas[corridaId];
    final double segundos = corrida == null
        ? 0
        : DateTime.now().difference(corrida.inicio).inMilliseconds / 1000;
    if (segundos >= 36) {
      throw const ExcecaoCorrida(
        'A viagem já começou: já não dá para cancelar.',
      );
    }
    corrida?.cancelada = true;
  }

  @override
  Future<void> avaliar(AvaliacaoCorrida avaliacao) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  @override
  Future<List<ViagemPassada>> historico() async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return List<ViagemPassada>.unmodifiable(_historico);
  }

  @override
  Future<void> registarSos(String? corridaId, Coordenada? posicao) async {}

  @override
  Future<({PedidoEnviado enviado, PedidoCorrida pedido})?>
  corridaAtiva() async => null;
}

class RepositorioPedidosMotoqueiroSimulado
    implements RepositorioPedidosMotoqueiro {
  static const String _codigo = '4721';

  DateTime? _disponivelDesde;
  int _numero = 0;
  int _corridasHoje = 0;
  double _ganhosHoje = 0;

  @override
  bool get modoDeTeste => true;

  @override
  String? get codigoDeTeste => _codigo;

  @override
  Future<void> atualizarPosicao(
    Coordenada posicao, {
    required bool disponivel,
  }) async {
    _disponivelDesde = disponivel ? (_disponivelDesde ?? DateTime.now()) : null;
  }

  /// Um pedido novo a cada 6 s enquanto disponível.
  @override
  Future<List<PedidoParaMotoqueiro>> pedidosDisponiveis() async {
    final DateTime? desde = _disponivelDesde;
    if (desde == null || DateTime.now().difference(desde).inSeconds < 6) {
      return const <PedidoParaMotoqueiro>[];
    }
    _disponivelDesde = DateTime.now();
    _numero++;
    return <PedidoParaMotoqueiro>[
      PedidoParaMotoqueiro(
        id: 'pedido-$_numero',
        passageiroNome: 'Emanuel',
        passageiroAvaliacao: 4.9,
        capulanaPassageiro: PadraoCapulana.folhasDoMar,
        origemNome: 'Barraca da Tia Rosa',
        destinoNome: 'Mercado Municipal',
        distanciaKm: 3.4,
        preco: 100,
        metrosAteRecolha: 450,
        minutosAteRecolha: 2,
        formaPagamento: FormaPagamento.dinheiro,
        notaPagamento: 500,
      ),
    ];
  }

  @override
  Future<PedidoParaMotoqueiro> aceitar(PedidoParaMotoqueiro pedido) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    return pedido.comTelefone('841234567');
  }

  @override
  Future<void> iniciar(PedidoParaMotoqueiro pedido, String codigo) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (codigo != _codigo) {
      throw const ExcecaoCorrida(
        'Código errado. Pede de novo os 4 números ao passageiro.',
      );
    }
  }

  @override
  Future<void> terminar(PedidoParaMotoqueiro pedido) async {
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _corridasHoje++;
    _ganhosHoje += pedido.preco;
  }

  @override
  Future<void> cancelar(PedidoParaMotoqueiro pedido) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
  }

  @override
  Future<EstadoServidorCorrida?> estado(String corridaId) async => null;

  @override
  Future<({PedidoParaMotoqueiro pedido, EstadoServidorCorrida estado})?>
  corridaAtiva() async => null;

  @override
  Future<({int corridas, double ganhos})> resumoHoje() async =>
      (corridas: _corridasHoje, ganhos: _ganhosHoje);
}

// ---------------------------------------------------------------------------
// Supabase
// ---------------------------------------------------------------------------

EstadoServidorCorrida _estadoDe(String valor) => switch (valor) {
  'pedida' => EstadoServidorCorrida.pedida,
  'aceite' => EstadoServidorCorrida.aceite,
  'em_curso' => EstadoServidorCorrida.emCurso,
  'terminada' => EstadoServidorCorrida.terminada,
  _ => EstadoServidorCorrida.cancelada,
};

FormaPagamento _formaDe(String? valor) => switch (valor) {
  'mpesa' => FormaPagamento.mpesa,
  'emola' => FormaPagamento.emola,
  _ => FormaPagamento.dinheiro,
};

double? _numero(Object? valor) => switch (valor) {
  final num n => n.toDouble(),
  final String t => double.tryParse(t),
  _ => null,
};

Future<T> _chamar<T>(Future<T> Function() acao, String porOmissao) async {
  try {
    return await acao();
  } on ExcecaoCorrida {
    rethrow;
  } catch (e) {
    throw ExcecaoCorrida(traduzirErroSupabase(e, porOmissao: porOmissao));
  }
}

class RepositorioCorridaSupabase implements RepositorioCorrida {
  RepositorioCorridaSupabase(this._cliente);

  final SupabaseClient _cliente;

  @override
  bool get modoDeTeste => false;

  @override
  Future<PedidoEnviado> pedir(PedidoCorrida pedido) {
    return _chamar(() async {
      final Map<String, dynamic> linha = await _cliente
          .rpc<Map<String, dynamic>>(
            'pedir_corrida',
            params: <String, Object?>{
              'origem_latitude': pedido.origem.latitude,
              'origem_longitude': pedido.origem.longitude,
              'origem_nome': pedido.origemNome,
              'destino_latitude': pedido.destino.latitude,
              'destino_longitude': pedido.destino.longitude,
              'destino_nome': pedido.destinoNome,
              'tipo_veiculo': pedido.tipoVeiculo.name,
              'forma_pagamento': pedido.formaPagamento.name,
              'nota_pagamento': pedido.notaPagamento,
            },
          );
      return PedidoEnviado(
        id: linha['id'] as String,
        preco: _numero(linha['preco_estimado']) ?? 0,
        distanciaKm: _numero(linha['distancia_km']) ?? 0,
      );
    }, 'Não foi possível pedir a viagem. Tenta de novo.');
  }

  @override
  Stream<SituacaoCorrida> acompanhar(String corridaId) async* {
    while (true) {
      SituacaoCorrida? situacao;
      try {
        final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
          'estado_corrida',
          params: <String, Object?>{'corrida_id': corridaId},
        );
        if (linhas.isNotEmpty) {
          final Map<String, dynamic> l = linhas.first as Map<String, dynamic>;
          final double? lat = _numero(l['motoqueiro_latitude']);
          final double? lng = _numero(l['motoqueiro_longitude']);
          final String? iniciada = l['iniciada_em'] as String?;
          situacao = SituacaoCorrida(
            estado: _estadoDe(l['estado'] as String),
            posicaoMotoqueiro: lat == null || lng == null
                ? null
                : Coordenada(latitude: lat, longitude: lng),
            iniciadaEm: iniciada == null
                ? null
                : DateTime.tryParse(iniciada)?.toLocal(),
            preco: _numero(l['preco']),
            canceladaPorMim: l['cancelada_por_mim'] == true,
            semMotorista: l['motivo_cancelamento'] == 'sem_motorista',
          );
        }
      } catch (_) {
        // Sem rede: tenta na próxima volta.
      }
      if (situacao != null) {
        yield situacao;
        if (situacao.estado == EstadoServidorCorrida.terminada ||
            situacao.estado == EstadoServidorCorrida.cancelada) {
          return;
        }
      }
      await Future<void>.delayed(_intervaloConsulta);
    }
  }

  @override
  Future<Corrida> detalhes(PedidoEnviado enviado, PedidoCorrida pedido) {
    return _chamar(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'motoqueiro_da_corrida',
        params: <String, Object?>{'corrida_id': enviado.id},
      );
      if (linhas.isEmpty) {
        throw const ExcecaoCorrida('Ainda não há motorista para esta viagem.');
      }
      final Map<String, dynamic> m = linhas.first as Map<String, dynamic>;
      final String? codigo = await _cliente.rpc<String?>(
        'codigo_subida',
        params: <String, Object?>{'corrida_id': enviado.id},
      );
      final String tipo = switch (m['tipo_veiculo'] as String?) {
        'txopela' => 'Txopela',
        'carro' => 'Táxi',
        _ => 'Mota',
      };
      final String descricao = <String?>[
        tipo,
        m['marca'] as String?,
        m['modelo'] as String?,
        (m['cor'] as String?)?.toLowerCase(),
      ].whereType<String>().where((String t) => t.isNotEmpty).join(' ');
      final String? telefone = m['telefone'] as String?;
      return Corrida(
        id: enviado.id,
        pedido: pedido,
        motoqueiro: MotoqueiroAtribuido(
          nome: (m['nome'] as String?) ?? 'Motorista',
          avaliacao: _numero(m['avaliacao']),
          viagens: (_numero(m['viagens']) ?? 0).toInt(),
          matricula: (m['matricula'] as String?) ?? '—',
          descricaoVeiculo: descricao,
          telefone: telefone == null ? null : telefoneLocal(telefone),
        ),
        preco: enviado.preco,
        distanciaKm: enviado.distanciaKm,
        minutosViagem: _minutosDeViagem(enviado.distanciaKm),
        codigoSubida: codigo,
      );
    }, 'Não foi possível carregar os dados do motorista.');
  }

  @override
  Future<void> cancelar(String corridaId) {
    return _chamar(
      () => _cliente.rpc<void>(
        'cancelar_corrida',
        params: <String, Object?>{'corrida_id': corridaId},
      ),
      'Não foi possível cancelar. Tenta de novo.',
    );
  }

  @override
  Future<void> avaliar(AvaliacaoCorrida avaliacao) {
    return _chamar(
      () => _cliente.rpc<void>(
        'avaliar_corrida',
        params: <String, Object?>{
          'corrida_id': avaliacao.corridaId,
          'nota': avaliacao.nota,
          'comentario': avaliacao.comentario,
          'etiquetas': avaliacao.etiquetas.toList(),
        },
      ),
      'Não foi possível enviar a avaliação. Tenta de novo.',
    );
  }

  @override
  Future<List<ViagemPassada>> historico() {
    return _chamar(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'minhas_viagens',
      );
      return linhas.cast<Map<String, dynamic>>().map((Map<String, dynamic> l) {
        final String data =
            (l['terminada_em'] as String?) ?? (l['pedida_em'] as String);
        return ViagemPassada(
          id: l['id'] as String,
          tipoVeiculo: TipoVeiculo.values.firstWhere(
            (TipoVeiculo t) => t.name == l['tipo_veiculo'],
            orElse: () => TipoVeiculo.mota,
          ),
          origemNome: l['origem_nome'] as String?,
          destinoNome: (l['destino_nome'] as String?) ?? 'Destino',
          distanciaKm: _numero(l['distancia_km']) ?? 0,
          preco: _numero(l['preco']) ?? 0,
          data: DateTime.parse(data).toLocal(),
          motoqueiroNome: l['motoqueiro_nome'] as String?,
        );
      }).toList();
    }, 'Não foi possível carregar as viagens.');
  }

  @override
  Future<void> registarSos(String? corridaId, Coordenada? posicao) {
    return _chamar(
      () => _cliente.rpc<void>(
        'registar_sos',
        params: <String, Object?>{
          'corrida_id': corridaId,
          'latitude': posicao?.latitude,
          'longitude': posicao?.longitude,
        },
      ),
      'Não foi possível registar o alerta.',
    );
  }

  @override
  Future<({PedidoEnviado enviado, PedidoCorrida pedido})?>
  corridaAtiva() async {
    final Map<String, dynamic>? l = await _linhaAtiva(_cliente, 'passageiro');
    if (l == null) {
      return null;
    }
    final Coordenada origem = Coordenada(
      latitude: _numero(l['origem_latitude'])!,
      longitude: _numero(l['origem_longitude'])!,
    );
    final Coordenada destino = Coordenada(
      latitude: _numero(l['destino_latitude'])!,
      longitude: _numero(l['destino_longitude'])!,
    );
    return (
      enviado: PedidoEnviado(
        id: l['id'] as String,
        preco: _numero(l['preco']) ?? 0,
        distanciaKm: _numero(l['distancia_km']) ?? 0,
      ),
      pedido: PedidoCorrida(
        origem: origem,
        origemNome: (l['origem_nome'] as String?) ?? 'Local de recolha',
        destino: destino,
        destinoNome: (l['destino_nome'] as String?) ?? 'Destino',
        tipoVeiculo: TipoVeiculo.values.firstWhere(
          (TipoVeiculo t) => t.name == l['tipo_veiculo'],
          orElse: () => TipoVeiculo.mota,
        ),
        modoPreco: ModoPreco.quilometro,
        comCarga: false,
        temBarco: false,
        formaPagamento: _formaDe(l['forma_pagamento'] as String?),
        notaPagamento: _numero(l['nota_pagamento'])?.toInt(),
      ),
    );
  }
}

/// Falhas de rede dão `null`: sem rede não há o que retomar agora, e a app
/// volta a tentar da próxima vez que abrir.
Future<Map<String, dynamic>?> _linhaAtiva(
  SupabaseClient cliente,
  String papel,
) async {
  try {
    final List<dynamic> linhas = await cliente.rpc<List<dynamic>>(
      'corrida_ativa',
    );
    for (final Map<String, dynamic> l in linhas.cast<Map<String, dynamic>>()) {
      if (l['papel'] == papel) {
        return l;
      }
    }
  } catch (_) {}
  return null;
}

class RepositorioPedidosMotoqueiroSupabase
    implements RepositorioPedidosMotoqueiro {
  RepositorioPedidosMotoqueiroSupabase(this._cliente);

  final SupabaseClient _cliente;

  @override
  bool get modoDeTeste => false;

  @override
  String? get codigoDeTeste => null;

  @override
  Future<void> atualizarPosicao(
    Coordenada posicao, {
    required bool disponivel,
  }) {
    return _chamar(
      () => _cliente.rpc<void>(
        'atualizar_posicao',
        params: <String, Object?>{
          'latitude': posicao.latitude,
          'longitude': posicao.longitude,
          'disponivel': disponivel,
        },
      ),
      'Não foi possível enviar a tua posição.',
    );
  }

  @override
  Future<List<PedidoParaMotoqueiro>> pedidosDisponiveis() {
    return _chamar(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'corridas_disponiveis',
      );
      return linhas.cast<Map<String, dynamic>>().map((Map<String, dynamic> l) {
        final double km = _numero(l['distancia_ate_origem_km']) ?? 0;
        final double? oLat = _numero(l['origem_latitude']);
        final double? oLng = _numero(l['origem_longitude']);
        final double? dLat = _numero(l['destino_latitude']);
        final double? dLng = _numero(l['destino_longitude']);
        return PedidoParaMotoqueiro(
          id: l['id'] as String,
          passageiroNome: (l['passageiro_nome'] as String?) ?? 'Passageiro',
          passageiroAvaliacao: _numero(l['passageiro_avaliacao']),
          capulanaPassageiro: PadraoCapulana.folhasDoMar,
          origemNome: (l['origem_nome'] as String?) ?? 'Local de recolha',
          destinoNome: (l['destino_nome'] as String?) ?? 'Destino',
          distanciaKm: _numero(l['distancia_km']) ?? 0,
          preco: _numero(l['preco_estimado']) ?? 0,
          metrosAteRecolha: km * 1000,
          minutosAteRecolha: max(1, (km * 3).round()),
          formaPagamento: _formaDe(l['forma_pagamento'] as String?),
          notaPagamento: (_numero(l['nota_pagamento']))?.toInt(),
          origem: oLat == null || oLng == null
              ? null
              : Coordenada(latitude: oLat, longitude: oLng),
          destino: dLat == null || dLng == null
              ? null
              : Coordenada(latitude: dLat, longitude: dLng),
        );
      }).toList();
    }, 'Não foi possível ver os pedidos.');
  }

  @override
  Future<PedidoParaMotoqueiro> aceitar(PedidoParaMotoqueiro pedido) {
    return _chamar(() async {
      await _cliente.rpc<void>(
        'aceitar_corrida',
        params: <String, Object?>{'corrida_id': pedido.id},
      );
      String? telefone;
      try {
        final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
          'passageiro_da_corrida',
          params: <String, Object?>{'corrida_id': pedido.id},
        );
        if (linhas.isNotEmpty) {
          final String? t =
              (linhas.first as Map<String, dynamic>)['telefone'] as String?;
          telefone = t == null ? null : telefoneLocal(t);
        }
      } catch (_) {
        // O telefone é útil mas não essencial: a corrida já está aceite.
      }
      return pedido.comTelefone(telefone);
    }, 'Este pedido já não está disponível.');
  }

  @override
  Future<void> iniciar(PedidoParaMotoqueiro pedido, String codigo) {
    return _chamar(() async {
      final Object? resultado = await _cliente.rpc<Object?>(
        'iniciar_corrida',
        params: <String, Object?>{'corrida_id': pedido.id, 'codigo': codigo},
      );
      if (resultado == null || (resultado is Map && resultado['id'] == null)) {
        throw const ExcecaoCorrida(
          'Código errado. Pede de novo os 4 números ao passageiro.',
        );
      }
    }, 'Não foi possível iniciar a viagem. Tenta de novo.');
  }

  @override
  Future<void> terminar(PedidoParaMotoqueiro pedido) {
    return _chamar(
      () => _cliente.rpc<void>(
        'terminar_corrida',
        params: <String, Object?>{'corrida_id': pedido.id},
      ),
      'Não foi possível terminar a viagem. Tenta de novo.',
    );
  }

  @override
  Future<void> cancelar(PedidoParaMotoqueiro pedido) {
    return _chamar(
      () => _cliente.rpc<void>(
        'cancelar_corrida',
        params: <String, Object?>{'corrida_id': pedido.id},
      ),
      'Não foi possível cancelar. Tenta de novo.',
    );
  }

  @override
  Future<EstadoServidorCorrida?> estado(String corridaId) async {
    try {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'estado_corrida',
        params: <String, Object?>{'corrida_id': corridaId},
      );
      if (linhas.isEmpty) {
        return null;
      }
      return _estadoDe(
        (linhas.first as Map<String, dynamic>)['estado'] as String,
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<({PedidoParaMotoqueiro pedido, EstadoServidorCorrida estado})?>
  corridaAtiva() async {
    final Map<String, dynamic>? l = await _linhaAtiva(_cliente, 'motoqueiro');
    if (l == null) {
      return null;
    }
    final String? telefone = l['passageiro_telefone'] as String?;
    return (
      pedido: PedidoParaMotoqueiro(
        id: l['id'] as String,
        passageiroNome: (l['passageiro_nome'] as String?) ?? 'Passageiro',
        passageiroAvaliacao: null,
        capulanaPassageiro: PadraoCapulana.folhasDoMar,
        origemNome: (l['origem_nome'] as String?) ?? 'Local de recolha',
        destinoNome: (l['destino_nome'] as String?) ?? 'Destino',
        distanciaKm: _numero(l['distancia_km']) ?? 0,
        preco: _numero(l['preco']) ?? 0,
        metrosAteRecolha: 0,
        minutosAteRecolha: 0,
        formaPagamento: _formaDe(l['forma_pagamento'] as String?),
        notaPagamento: _numero(l['nota_pagamento'])?.toInt(),
        origem: Coordenada(
          latitude: _numero(l['origem_latitude'])!,
          longitude: _numero(l['origem_longitude'])!,
        ),
        destino: Coordenada(
          latitude: _numero(l['destino_latitude'])!,
          longitude: _numero(l['destino_longitude'])!,
        ),
        passageiroTelefone: telefone == null ? null : telefoneLocal(telefone),
      ),
      estado: _estadoDe(l['estado'] as String),
    );
  }

  @override
  Future<({int corridas, double ganhos})> resumoHoje() {
    return _chamar(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'resumo_motoqueiro_hoje',
      );
      final Map<String, dynamic>? l = linhas.isEmpty
          ? null
          : linhas.first as Map<String, dynamic>;
      return (
        corridas: (_numero(l?['corridas']) ?? 0).toInt(),
        ganhos: _numero(l?['ganhos']) ?? 0,
      );
    }, 'Não foi possível carregar os ganhos de hoje.');
  }
}

final Provider<RepositorioCorrida> repositorioCorridaProvider =
    Provider<RepositorioCorrida>(
      (Ref ref) => ConfiguracaoSupabase.configurado
          ? RepositorioCorridaSupabase(ref.watch(clienteSupabaseProvider))
          : RepositorioCorridaSimulado(
              precos: ref.watch(repositorioPrecosProvider),
            ),
    );

final Provider<RepositorioPedidosMotoqueiro>
repositorioPedidosMotoqueiroProvider = Provider<RepositorioPedidosMotoqueiro>(
  (Ref ref) => ConfiguracaoSupabase.configurado
      ? RepositorioPedidosMotoqueiroSupabase(ref.watch(clienteSupabaseProvider))
      : RepositorioPedidosMotoqueiroSimulado(),
);
