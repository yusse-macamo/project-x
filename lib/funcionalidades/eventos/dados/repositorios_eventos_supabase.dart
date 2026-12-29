import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/eventos/dados/erros_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dados/repositorio_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/bilhete.dart';
import 'package:project_x/funcionalidades/eventos/dominio/encomenda.dart';
import 'package:project_x/funcionalidades/eventos/dominio/evento.dart';
import 'package:project_x/funcionalidades/eventos/dominio/excecao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/gestao_eventos.dart';
import 'package:project_x/funcionalidades/eventos/dominio/portaria.dart';

const String _bucketCartazes = 'cartazes';
const String _colunasEvento = '*, tipos_bilhete(*)';
const String _colunasEncomenda = '*, eventos(titulo), tipos_bilhete(nome)';

double _numero(Object? valor) => (valor as num?)?.toDouble() ?? 0;

DateTime _data(Object? valor) => DateTime.parse(valor! as String).toLocal();

DateTime? _dataOpcional(Object? valor) =>
    valor == null ? null : DateTime.parse(valor as String).toLocal();

Map<String, dynamic>? _embutido(Object? valor) => switch (valor) {
  final Map<String, dynamic> mapa => mapa,
  final List<dynamic> lista when lista.isNotEmpty =>
    lista.first as Map<String, dynamic>,
  _ => null,
};

Evento _evento(SupabaseClient cliente, Map<String, dynamic> linha) {
  final List<TipoBilhete> tipos =
      ((linha['tipos_bilhete'] as List<dynamic>?) ?? <dynamic>[]).map((
          dynamic t,
        ) {
          final Map<String, dynamic> tipo = t as Map<String, dynamic>;
          return TipoBilhete(
            id: tipo['id'] as String,
            nome: tipo['nome'] as String,
            precoMt: _numero(tipo['preco_mt']),
            lotacao: tipo['lotacao'] as int?,
            ordem: (tipo['ordem'] as int?) ?? 0,
            precosLotes: <double>[
              for (final Object? p
                  in (tipo['precos_lotes'] as List<dynamic>?) ??
                      const <dynamic>[])
                _numero(p),
            ],
          );
        }).toList()
        ..sort((TipoBilhete a, TipoBilhete b) => a.ordem.compareTo(b.ordem));
  final String? cartaz = linha['cartaz_caminho'] as String?;
  return Evento(
    id: linha['id'] as String,
    cidade: Cidade.deCodigo(linha['cidade']) ?? Cidade.vilankulos,
    titulo: linha['titulo'] as String,
    descricao: (linha['descricao'] as String?) ?? '',
    localNome: linha['local_nome'] as String,
    inicio: _data(linha['inicio']),
    fim: _dataOpcional(linha['fim']),
    cartazCaminho: cartaz,
    cartazUrl: cartaz == null
        ? null
        : cliente.storage.from(_bucketCartazes).getPublicUrl(cartaz),
    organizadorNome: linha['organizador_nome'] as String,
    organizadorTelefone: linha['organizador_telefone'] as String?,
    comissaoPercentual: _numero(linha['comissao_percentual']),
    taxaPagaPeloCliente: (linha['taxa_paga_pelo_cliente'] as bool?) ?? false,
    estado: EstadoEvento.deCodigo(linha['estado']),
    tipos: tipos,
    numeroLotes: (linha['numero_lotes'] as int?) ?? 1,
    loteAtual: (linha['lote_atual'] as int?) ?? 1,
  );
}

EncomendaBilhetes _encomenda(Map<String, dynamic> linha) {
  return EncomendaBilhetes(
    id: linha['id'] as String,
    eventoId: linha['evento_id'] as String,
    eventoTitulo: _embutido(linha['eventos'])?['titulo'] as String?,
    tipoNome: _embutido(linha['tipos_bilhete'])?['nome'] as String?,
    quantidade: linha['quantidade'] as int,
    precoUnitario: _numero(linha['preco_unitario']),
    taxaUnitaria: _numero(linha['taxa_unitaria']),
    total: _numero(linha['total']),
    referencia: linha['referencia'] as String,
    metodo: MetodoPagamento.deCodigo(linha['metodo']),
    estado: EstadoEncomenda.deCodigo(linha['estado']),
    telefonePagamento: linha['telefone_pagamento'] as String?,
    comprovativo: linha['comprovativo'] as String?,
    motivoRejeicao: linha['motivo_rejeicao'] as String?,
    criadaEm: _data(linha['criada_em']),
    expiraEm: _data(linha['expira_em']),
    descontoPercentual: _numero(linha['desconto_percentual']),
    nomes: _textos(linha['nomes']),
    codigoEntrada: linha['codigo_entrada'] as String?,
  );
}

List<String> _textos(Object? valor) => <String>[
  for (final Object? v in (valor as List<dynamic>?) ?? const <dynamic>[])
    if (v is String) v,
];

Validacao _validacao(String codigo, List<dynamic> linhas) {
  final Map<String, dynamic> l = linhas.first as Map<String, dynamic>;
  return Validacao(
    codigo: (l['codigo_lido'] as String?) ?? normalizarCodigoBilhete(codigo),
    resultado: ResultadoValidacao.deCodigo(l['resultado']),
    quantidade: (l['quantidade'] as int?) ?? 0,
    nomes: _textos(l['nomes']),
    tipoNome: l['tipo_nome'] as String?,
    comprador: l['comprador'] as String?,
    encerradoEm: _dataOpcional(l['encerrado_em']),
    encerradoPor: l['encerrado_por'] as String?,
    papel: l['origem'] == 'papel',
  );
}

DefinicoesPagamento _definicoes(Map<String, dynamic>? linha) {
  return DefinicoesPagamento(
    mpesaNumero: linha?['mpesa_numero'] as String?,
    mpesaTitular: linha?['mpesa_titular'] as String?,
    emolaNumero: linha?['emola_numero'] as String?,
    emolaTitular: linha?['emola_titular'] as String?,
  );
}

Future<T> _protegido<T>(
  Future<T> Function() acao, {
  required String porOmissao,
}) async {
  try {
    return await acao();
  } catch (erro) {
    throw excecaoEventos(erro, porOmissao: porOmissao);
  }
}

class RepositorioEventosSupabase implements RepositorioEventos {
  RepositorioEventosSupabase({required this._cliente});

  final SupabaseClient _cliente;

  String get _uid {
    final String? id = _cliente.auth.currentUser?.id;
    if (id == null) {
      throw const ExcecaoEventos('A tua sessão terminou. Entra de novo.');
    }
    return id;
  }

  @override
  Future<List<Evento>> eventosPublicados(Cidade cidade) {
    return _protegido(() async {
      final List<Map<String, dynamic>> linhas = await _cliente
          .from('eventos')
          .select(_colunasEvento)
          .eq('cidade', cidade.codigo)
          .eq('estado', EstadoEvento.publicado.codigo)
          // Os que começaram há poucos dias ainda podem estar a decorrer; o
          // domínio tira os que já terminaram.
          .gte(
            'inicio',
            DateTime.now()
                .subtract(const Duration(days: 3))
                .toUtc()
                .toIso8601String(),
          )
          .order('inicio');
      return linhas
          .map((Map<String, dynamic> l) => _evento(_cliente, l))
          .toList();
    }, porOmissao: 'Não foi possível carregar os eventos. Tenta de novo.');
  }

  @override
  Future<Evento> evento(String id) {
    return _protegido(() async {
      final Map<String, dynamic>? linha = await _cliente
          .from('eventos')
          .select(_colunasEvento)
          .eq('id', id)
          .maybeSingle();
      if (linha == null) {
        throw const ExcecaoEventos('Este evento já não existe.');
      }
      return _evento(_cliente, linha);
    }, porOmissao: 'Não foi possível abrir o evento. Tenta de novo.');
  }

  @override
  Future<DefinicoesPagamento> definicoesPagamento() {
    return _protegido(() async {
      return _definicoes(
        await _cliente.from('definicoes_pagamento').select().maybeSingle(),
      );
    }, porOmissao: 'Não foi possível carregar os números de pagamento.');
  }

  @override
  Future<EncomendaBilhetes> comprar({
    required String tipoBilheteId,
    required int quantidade,
    required MetodoPagamento metodo,
    required List<String> nomes,
  }) {
    return _protegido(() async {
      final Map<String, dynamic> nova = await _cliente
          .rpc<Map<String, dynamic>>(
            'comprar_bilhetes',
            params: <String, Object?>{
              'tipo': tipoBilheteId,
              'quantidade': quantidade,
              'metodo': metodo.codigo,
              'nomes': nomes,
            },
          );
      return encomenda(nova['id'] as String);
    }, porOmissao: 'Não foi possível fazer a compra. Tenta de novo.');
  }

  @override
  Future<EncomendaBilhetes> encomenda(String id) {
    return _protegido(() async {
      final Map<String, dynamic>? linha = await _cliente
          .from('encomendas_bilhetes')
          .select(_colunasEncomenda)
          .eq('id', id)
          .maybeSingle();
      if (linha == null) {
        throw const ExcecaoEventos('Não encontrámos esta compra.');
      }
      return _encomenda(linha);
    }, porOmissao: 'Não foi possível abrir a compra. Tenta de novo.');
  }

  @override
  Future<EncomendaBilhetes> indicarPagamento({
    required String encomendaId,
    required String telefone,
    String? comprovativo,
  }) {
    return _protegido(() async {
      await _cliente.rpc<Object?>(
        'indicar_pagamento',
        params: <String, Object?>{
          'encomenda': encomendaId,
          'telefone': telefone,
          'comprovativo': comprovativo,
        },
      );
      return encomenda(encomendaId);
    }, porOmissao: 'Não foi possível avisar do pagamento. Tenta de novo.');
  }

  @override
  Future<void> cancelarEncomenda(String id) {
    return _protegido(
      () => _cliente.rpc<void>(
        'cancelar_encomenda',
        params: <String, Object?>{'encomenda': id},
      ),
      porOmissao: 'Não foi possível cancelar a compra. Tenta de novo.',
    );
  }

  @override
  Future<List<EncomendaBilhetes>> minhasEncomendas() {
    return _protegido(() async {
      final List<Map<String, dynamic>> linhas = await _cliente
          .from('encomendas_bilhetes')
          .select(_colunasEncomenda)
          .eq('comprador_id', _uid)
          .order('criada_em', ascending: false)
          .limit(50);
      return linhas.map(_encomenda).toList();
    }, porOmissao: 'Não foi possível carregar as tuas compras.');
  }

  @override
  Future<List<Bilhete>> meusBilhetes() {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'minhas_entradas',
      );
      return linhas.map((dynamic linha) {
        final Map<String, dynamic> l = linha as Map<String, dynamic>;
        return Bilhete(
          id: l['encomenda_id'] as String,
          codigo: l['codigo'] as String,
          eventoId: l['evento_id'] as String,
          eventoTitulo: (l['evento_titulo'] as String?) ?? 'Evento',
          eventoInicio: _data(l['evento_inicio']),
          localNome: (l['local_nome'] as String?) ?? '',
          tipoNome: (l['tipo_nome'] as String?) ?? '',
          quantidade: (l['quantidade'] as int?) ?? 1,
          porEntrar: (l['por_entrar'] as int?) ?? 0,
          nomes: _textos(l['nomes']),
          encerradoEm: _dataOpcional(l['encerrado_em']),
        );
      }).toList();
    }, porOmissao: 'Não foi possível carregar os teus bilhetes.');
  }
}

class RepositorioGestaoEventosSupabase implements RepositorioGestaoEventos {
  RepositorioGestaoEventosSupabase({required this._cliente});

  final SupabaseClient _cliente;

  @override
  Future<List<Evento>> todosEventos() {
    return _protegido(() async {
      final List<Map<String, dynamic>> linhas = await _cliente
          .from('eventos')
          .select(_colunasEvento)
          .order('inicio', ascending: false);
      return linhas
          .map((Map<String, dynamic> l) => _evento(_cliente, l))
          .toList();
    }, porOmissao: 'Não foi possível carregar os eventos. Tenta de novo.');
  }

  @override
  Future<Evento> guardarEvento(Evento evento, {String? cartazLocal}) {
    return _protegido(() async {
      final Map<String, Object?> dados = <String, Object?>{
        'cidade': evento.cidade.codigo,
        'titulo': evento.titulo.trim(),
        'descricao': evento.descricao.trim(),
        'local_nome': evento.localNome.trim(),
        'inicio': evento.inicio.toUtc().toIso8601String(),
        'fim': evento.fim?.toUtc().toIso8601String(),
        'organizador_nome': evento.organizadorNome.trim(),
        'organizador_telefone': evento.organizadorTelefone,
        'comissao_percentual': evento.comissaoPercentual,
        'taxa_paga_pelo_cliente': evento.taxaPagaPeloCliente,
      };
      // Os lotes só vão quando existem, para um evento de preço único
      // continuar a gravar-se num servidor ainda sem a migração 000012.
      final bool comLotes =
          evento.temLotes ||
          evento.tipos.any((TipoBilhete t) => t.precosLotes.isNotEmpty);
      if (comLotes) {
        dados['numero_lotes'] = evento.numeroLotes;
      }
      String id = evento.id;
      if (id.isEmpty) {
        final Map<String, dynamic> criado = await _cliente
            .from('eventos')
            .insert(dados)
            .select('id')
            .single();
        id = criado['id'] as String;
      } else {
        await _cliente.from('eventos').update(dados).eq('id', id);
      }

      if (cartazLocal != null) {
        final String caminho =
            '$id/${DateTime.now().millisecondsSinceEpoch}.jpg';
        await _cliente.storage
            .from(_bucketCartazes)
            .uploadBinary(
              caminho,
              await XFile(cartazLocal).readAsBytes(),
              fileOptions: const FileOptions(contentType: 'image/jpeg'),
            );
        await _cliente
            .from('eventos')
            .update(<String, Object?>{'cartaz_caminho': caminho})
            .eq('id', id);
      }

      final List<Map<String, dynamic>> existentes = await _cliente
          .from('tipos_bilhete')
          .select('id')
          .eq('evento_id', id);
      final Set<String> mantidos = evento.tipos
          .map((TipoBilhete t) => t.id)
          .where((String i) => i.isNotEmpty)
          .toSet();
      for (final Map<String, dynamic> linha in existentes) {
        final String antigo = linha['id'] as String;
        if (!mantidos.contains(antigo)) {
          await _cliente.from('tipos_bilhete').delete().eq('id', antigo);
        }
      }
      for (int i = 0; i < evento.tipos.length; i++) {
        final TipoBilhete tipo = evento.tipos[i];
        final Map<String, Object?> dadosTipo = <String, Object?>{
          'evento_id': id,
          'nome': tipo.nome.trim(),
          'preco_mt': tipo.precoMt,
          'lotacao': tipo.lotacao,
          'ordem': i,
          if (comLotes)
            'precos_lotes': tipo.precosLotes.isEmpty
                ? <double>[tipo.precoMt]
                : tipo.precosLotes,
        };
        if (tipo.id.isEmpty) {
          await _cliente.from('tipos_bilhete').insert(dadosTipo);
        } else {
          await _cliente
              .from('tipos_bilhete')
              .update(dadosTipo)
              .eq('id', tipo.id);
        }
      }
      final Map<String, dynamic> guardado = await _cliente
          .from('eventos')
          .select(_colunasEvento)
          .eq('id', id)
          .single();
      return _evento(_cliente, guardado);
    }, porOmissao: 'Não foi possível guardar o evento. Tenta de novo.');
  }

  @override
  Future<void> mudarLote(String eventoId, int lote) {
    return _protegido(
      () => _cliente.rpc<Object?>(
        'mudar_lote',
        params: <String, Object?>{'evento': eventoId, 'lote': lote},
      ),
      porOmissao: 'Não foi possível mudar de lote. Tenta de novo.',
    );
  }

  @override
  Future<void> mudarEstado(String eventoId, EstadoEvento estado) {
    return _protegido(
      () => _cliente
          .from('eventos')
          .update(<String, Object?>{'estado': estado.codigo})
          .eq('id', eventoId),
      porOmissao: 'Não foi possível mudar o estado do evento.',
    );
  }

  @override
  Future<List<PagamentoPorConfirmar>> pagamentosPorConfirmar() {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'encomendas_por_confirmar',
      );
      return linhas.map((dynamic linha) {
        final Map<String, dynamic> l = linha as Map<String, dynamic>;
        return PagamentoPorConfirmar(
          encomendaId: l['id'] as String,
          referencia: l['referencia'] as String,
          eventoTitulo: l['evento_titulo'] as String,
          tipoNome: l['tipo_nome'] as String,
          quantidade: l['quantidade'] as int,
          total: _numero(l['total']),
          metodo: MetodoPagamento.deCodigo(l['metodo']),
          estado: EstadoEncomenda.deCodigo(l['estado']),
          compradorNome: l['comprador_nome'] as String?,
          telefonePagamento: l['telefone_pagamento'] as String?,
          comprovativo: l['comprovativo'] as String?,
          pagamentoIndicadoEm: _dataOpcional(l['pagamento_indicado_em']),
          criadaEm: _data(l['criada_em']),
        );
      }).toList();
    }, porOmissao: 'Não foi possível carregar os pagamentos.');
  }

  @override
  Future<void> decidirPagamento({
    required String encomendaId,
    required bool aprovar,
    String? motivo,
  }) {
    return _protegido(
      () => _cliente.rpc<Object?>(
        'decidir_pagamento',
        params: <String, Object?>{
          'encomenda': encomendaId,
          'aprovar': aprovar,
          'motivo': motivo,
        },
      ),
      porOmissao: 'Não foi possível guardar a decisão. Tenta de novo.',
    );
  }

  @override
  Future<DefinicoesPagamento> definicoesPagamento() {
    return _protegido(() async {
      return _definicoes(
        await _cliente.from('definicoes_pagamento').select().maybeSingle(),
      );
    }, porOmissao: 'Não foi possível carregar os números de pagamento.');
  }

  @override
  Future<void> guardarDefinicoes(DefinicoesPagamento definicoes) {
    return _protegido(
      () => _cliente
          .from('definicoes_pagamento')
          .update(<String, Object?>{
            'mpesa_numero': definicoes.mpesaNumero,
            'mpesa_titular': definicoes.mpesaTitular,
            'emola_numero': definicoes.emolaNumero,
            'emola_titular': definicoes.emolaTitular,
          })
          .eq('id', true),
      porOmissao: 'Não foi possível guardar os números. Tenta de novo.',
    );
  }

  @override
  Future<List<LotePapel>> lotes(String eventoId) {
    return _protegido(() async {
      final List<Map<String, dynamic>> linhas = await _cliente
          .from('lotes_papel')
          .select('id, quantidade, criado_em, tipos_bilhete(nome)')
          .eq('evento_id', eventoId)
          .order('criado_em', ascending: false);
      return linhas
          .map(
            (Map<String, dynamic> l) => LotePapel(
              id: l['id'] as String,
              tipoNome:
                  (_embutido(l['tipos_bilhete'])?['nome'] as String?) ?? '',
              quantidade: l['quantidade'] as int,
              criadoEm: _data(l['criado_em']),
            ),
          )
          .toList();
    }, porOmissao: 'Não foi possível carregar os bilhetes em papel.');
  }

  @override
  Future<String> gerarLote({
    required String tipoBilheteId,
    required int quantidade,
  }) {
    return _protegido(
      () => _cliente.rpc<String>(
        'gerar_lote_papel',
        params: <String, Object?>{
          'tipo': tipoBilheteId,
          'quantidade': quantidade,
        },
      ),
      porOmissao: 'Não foi possível gerar os bilhetes. Tenta de novo.',
    );
  }

  @override
  Future<List<BilhetePapel>> bilhetesDoLote(String loteId) {
    return _protegido(() async {
      final List<Map<String, dynamic>> linhas = await _cliente
          .from('bilhetes')
          .select('codigo, tipos_bilhete(nome)')
          .eq('lote_id', loteId)
          .order('criado_em')
          .order('codigo');
      return linhas
          .map(
            (Map<String, dynamic> l) => BilhetePapel(
              codigo: l['codigo'] as String,
              tipoNome:
                  (_embutido(l['tipos_bilhete'])?['nome'] as String?) ?? '',
            ),
          )
          .toList();
    }, porOmissao: 'Não foi possível carregar os bilhetes do lote.');
  }

  @override
  Future<RelatorioEvento> relatorio(String eventoId) {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'relatorio_evento',
        params: <String, Object?>{'evento': eventoId},
      );
      final List<Map<String, dynamic>> pagamentos = await _cliente
          .from('pagamentos_organizador')
          .select('valor, nota, criado_em')
          .eq('evento_id', eventoId)
          .order('criado_em', ascending: false);
      List<VendaPorLote> porLote = const <VendaPorLote>[];
      try {
        final List<dynamic> vendas = await _cliente.rpc<List<dynamic>>(
          'vendas_por_lote',
          params: <String, Object?>{'evento': eventoId},
        );
        porLote = vendas.map((dynamic linha) {
          final Map<String, dynamic> l = linha as Map<String, dynamic>;
          return VendaPorLote(
            tipoNome: l['tipo_nome'] as String,
            lote: l['lote'] as int,
            vendidos: l['vendidos'] as int,
            recebido: _numero(l['recebido']),
          );
        }).toList();
      } on PostgrestException {
        // Sem a migração 000012 o relatório mostra-se sem a divisão por lote.
      }
      return RelatorioEvento(
        vendasPorLote: porLote,
        linhas: linhas.map((dynamic linha) {
          final Map<String, dynamic> l = linha as Map<String, dynamic>;
          return LinhaRelatorio(
            tipoNome: l['tipo_nome'] as String,
            preco: _numero(l['preco']),
            vendidosApp: l['vendidos_app'] as int,
            recebidoApp: _numero(l['recebido_app']),
            organizadorApp: _numero(l['organizador_app']),
            comissaoApp: _numero(l['comissao_app']),
            papelGerados: l['papel_gerados'] as int,
            papelUsados: l['papel_usados'] as int,
            comissaoPapel: _numero(l['comissao_papel']),
            entradas: l['entradas'] as int,
          );
        }).toList(),
        pagamentos: pagamentos
            .map(
              (Map<String, dynamic> p) => PagamentoAoOrganizador(
                valor: _numero(p['valor']),
                nota: p['nota'] as String?,
                em: _data(p['criado_em']),
              ),
            )
            .toList(),
      );
    }, porOmissao: 'Não foi possível carregar o relatório.');
  }

  @override
  Future<void> registarPagamentoOrganizador({
    required String eventoId,
    required double valor,
    String? nota,
  }) {
    return _protegido(
      () => _cliente.rpc<void>(
        'registar_pagamento_organizador',
        params: <String, Object?>{
          'evento': eventoId,
          'valor': valor,
          'nota': nota,
        },
      ),
      porOmissao: 'Não foi possível registar o pagamento. Tenta de novo.',
    );
  }

  @override
  Future<List<Porteiro>> porteiros(String eventoId) {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'listar_porteiros',
        params: <String, Object?>{'evento': eventoId},
      );
      return linhas.map((dynamic linha) {
        final Map<String, dynamic> l = linha as Map<String, dynamic>;
        return Porteiro(
          id: l['utilizador_id'] as String,
          nome: l['nome'] as String?,
          email: l['email'] as String?,
        );
      }).toList();
    }, porOmissao: 'Não foi possível carregar os porteiros.');
  }

  @override
  Future<void> nomearPorteiro({
    required String eventoId,
    required String email,
  }) {
    return _protegido(
      () => _cliente.rpc<void>(
        'nomear_porteiro',
        params: <String, Object?>{'evento': eventoId, 'email_alvo': email},
      ),
      porOmissao: 'Não foi possível nomear o porteiro. Tenta de novo.',
    );
  }

  @override
  Future<void> retirarPorteiro({
    required String eventoId,
    required String porteiroId,
  }) {
    return _protegido(
      () => _cliente.rpc<void>(
        'retirar_porteiro',
        params: <String, Object?>{'evento': eventoId, 'alvo': porteiroId},
      ),
      porOmissao: 'Não foi possível retirar o porteiro. Tenta de novo.',
    );
  }
}

class RepositorioPortariaSupabase implements RepositorioPortaria {
  RepositorioPortariaSupabase({required this._cliente});

  final SupabaseClient _cliente;

  @override
  Future<List<Evento>> eventosParaValidar() {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'eventos_para_validar',
      );
      return linhas
          .map((dynamic l) => _evento(_cliente, l as Map<String, dynamic>))
          .toList();
    }, porOmissao: 'Não foi possível carregar os eventos.');
  }

  @override
  Future<Validacao> consultar({
    required String eventoId,
    required String codigo,
  }) {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'consultar_entrada',
        params: <String, Object?>{'evento': eventoId, 'codigo': codigo},
      );
      return _validacao(codigo, linhas);
    }, porOmissao: 'Não foi possível ler o bilhete. Tenta de novo.');
  }

  @override
  Future<Validacao> encerrar({
    required String eventoId,
    required String codigo,
  }) {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'encerrar_entrada',
        params: <String, Object?>{'evento': eventoId, 'codigo': codigo},
      );
      return _validacao(codigo, linhas);
    }, porOmissao: 'Não foi possível encerrar a entrada. Tenta de novo.');
  }

  @override
  Future<List<BilhetePortaria>> listaSemRede(String eventoId) {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'entradas_para_portaria',
        params: <String, Object?>{'evento': eventoId},
      );
      return linhas.map((dynamic linha) {
        final Map<String, dynamic> l = linha as Map<String, dynamic>;
        return BilhetePortaria(
          codigo: l['codigo'] as String,
          quantidade: (l['quantidade'] as int?) ?? 1,
          encerrado: (l['encerrado'] as bool?) ?? false,
          tipoNome: (l['tipo_nome'] as String?) ?? '',
          nomes: _textos(l['nomes']),
          papel: l['origem'] == 'papel',
        );
      }).toList();
    }, porOmissao: 'Não foi possível descarregar a lista de bilhetes.');
  }

  @override
  Future<List<String>> enviarEntradasSemRede({
    required String eventoId,
    required List<EntradaSemRede> entradas,
  }) {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'registar_entradas_offline',
        params: <String, Object?>{
          'evento': eventoId,
          'entradas': <Map<String, String>>[
            for (final EntradaSemRede e in entradas)
              <String, String>{
                'codigo': e.codigo,
                'em': e.em.toUtc().toIso8601String(),
              },
          ],
        },
      );
      return <String>[
        for (final dynamic linha in linhas)
          if ((linha as Map<String, dynamic>)['conflito'] == true)
            linha['codigo'] as String,
      ];
    }, porOmissao: 'Não foi possível enviar as entradas. Tenta de novo.');
  }
}
