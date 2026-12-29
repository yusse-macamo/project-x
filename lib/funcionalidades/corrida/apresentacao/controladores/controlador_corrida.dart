import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/utilizador.dart';
import 'package:project_x/funcionalidades/corrida/dados/repositorio_corrida.dart';
import 'package:project_x/funcionalidades/corrida/dominio/corrida.dart';
import 'package:project_x/funcionalidades/inicio/dados/repositorio_precos.dart';
import 'package:project_x/funcionalidades/inicio/dominio/tipo_veiculo.dart';
import 'package:project_x/funcionalidades/localizacao/apresentacao/controladores/controlador_mapa.dart';
import 'package:project_x/funcionalidades/localizacao/dominio/coordenada.dart';
import 'package:project_x/funcionalidades/localizacao/dominio/local.dart';
import 'package:project_x/funcionalidades/voz/dominio/nota_voz.dart';

enum FaseCorrida {
  semCorrida,
  aProcurar,
  motoqueiroACaminho,
  emViagem,
  avaliacao,
}

class EstadoCorrida {
  const EstadoCorrida({
    this.fase = FaseCorrida.semCorrida,
    this.enviado,
    this.pedido,
    this.corrida,
    this.tipoVeiculo = TipoVeiculo.mota,
    this.comCarga = false,
    this.temBarco = false,
    this.formaPagamento = FormaPagamento.dinheiro,
    this.notaPagamento = 500,
    this.notaVoz,
    this.aproximacao,
    this.progresso,
    this.aProcessar = false,
    this.erro,
  });

  final FaseCorrida fase;

  /// O pedido feito ao servidor, ainda sem motorista.
  final PedidoEnviado? enviado;
  final PedidoCorrida? pedido;

  /// Só existe depois de um motorista aceitar.
  final Corrida? corrida;
  final TipoVeiculo tipoVeiculo;
  final bool comCarga;
  final bool temBarco;
  final FormaPagamento formaPagamento;
  final int notaPagamento;
  final NotaVoz? notaVoz;
  final AproximacaoMotoqueiro? aproximacao;
  final ProgressoViagem? progresso;
  final bool aProcessar;
  final String? erro;

  EstadoCorrida copiarCom({
    FaseCorrida? fase,
    PedidoEnviado? enviado,
    PedidoCorrida? pedido,
    Corrida? corrida,
    TipoVeiculo? tipoVeiculo,
    bool? comCarga,
    bool? temBarco,
    FormaPagamento? formaPagamento,
    int? notaPagamento,
    NotaVoz? notaVoz,
    AproximacaoMotoqueiro? aproximacao,
    ProgressoViagem? progresso,
    bool? aProcessar,
    String? erro,
    bool limparErro = false,
  }) {
    return EstadoCorrida(
      fase: fase ?? this.fase,
      enviado: enviado ?? this.enviado,
      pedido: pedido ?? this.pedido,
      corrida: corrida ?? this.corrida,
      tipoVeiculo: tipoVeiculo ?? this.tipoVeiculo,
      comCarga: comCarga ?? this.comCarga,
      temBarco: temBarco ?? this.temBarco,
      formaPagamento: formaPagamento ?? this.formaPagamento,
      notaPagamento: notaPagamento ?? this.notaPagamento,
      notaVoz: notaVoz ?? this.notaVoz,
      aproximacao: aproximacao ?? this.aproximacao,
      progresso: progresso ?? this.progresso,
      aProcessar: aProcessar ?? this.aProcessar,
      erro: limparErro ? null : (erro ?? this.erro),
    );
  }

  /// Só as escolhas do passageiro, para o próximo pedido.
  EstadoCorrida limpo({String? erro}) => EstadoCorrida(
    tipoVeiculo: tipoVeiculo,
    formaPagamento: formaPagamento,
    notaPagamento: notaPagamento,
    erro: erro,
  );
}

/// A corrida é conduzida pelo servidor: depois de pedir, o passageiro só
/// acompanha. Aceitar, iniciar (com o código) e terminar são do motorista;
/// cada mudança chega por [RepositorioCorrida.acompanhar] e muda a fase.
class ControladorCorrida extends Notifier<EstadoCorrida> {
  static const Coordenada _centroVilankulos = Coordenada(
    latitude: -21.9833,
    longitude: 35.3167,
  );

  /// Depois disto, sem motorista, o pedido é cancelado.
  static const Duration _esperaMaxima = Duration(minutes: 5);

  StreamSubscription<SituacaoCorrida>? _subSituacao;
  Timer? _limiteProcura;
  SituacaoCorrida? _ultimaSituacao;
  bool _aCarregarDetalhes = false;

  @override
  EstadoCorrida build() {
    // Só o id e o tipo: guardar o nome não pode apagar a corrida a meio.
    final (String?, TipoUtilizador?) sessao = ref.watch(
      controladorAutenticacaoProvider.select(
        (EstadoAutenticacao estado) =>
            (estado.utilizador?.id, estado.utilizador?.tipo),
      ),
    );
    ref.onDispose(_pararAcompanhamento);
    if (sessao.$1 != null && sessao.$2 == TipoUtilizador.passageiro) {
      Future<void>.microtask(_retomar);
    }
    return const EstadoCorrida();
  }

  RepositorioCorrida get _repositorio => ref.read(repositorioCorridaProvider);

  bool get modoDeTeste => _repositorio.modoDeTeste;

  double? get extraCargaMt => ref.read(repositorioPrecosProvider).extraCargaMt;

  void _pararAcompanhamento() {
    _subSituacao?.cancel();
    _subSituacao = null;
    _limiteProcura?.cancel();
    _limiteProcura = null;
    _ultimaSituacao = null;
    _aCarregarDetalhes = false;
  }

  /// Preço a mostrar antes de pedir: a estimativa com o suplemento que o
  /// repositório indicar. O valor final vem sempre do servidor.
  double? precoApresentado(Map<TipoVeiculo, double>? precos, TipoVeiculo tipo) {
    final double? base = precos?[tipo];
    if (base == null) {
      return null;
    }
    return base + (state.comCarga ? (extraCargaMt ?? 0) : 0);
  }

  bool notaChega(int nota, double? preco) => preco == null || nota >= preco;

  void escolherVeiculo(TipoVeiculo tipo) {
    state = state.copiarCom(tipoVeiculo: tipo);
  }

  void definirCarga(bool valor) => state = state.copiarCom(comCarga: valor);

  void definirBarco(bool valor) => state = state.copiarCom(temBarco: valor);

  void escolherPagamento(FormaPagamento forma) {
    state = state.copiarCom(formaPagamento: forma);
  }

  void escolherNota(int nota) => state = state.copiarCom(notaPagamento: nota);

  void definirNotaVoz(NotaVoz nota) => state = state.copiarCom(notaVoz: nota);

  void limparErro() => state = state.copiarCom(limparErro: true);

  Future<void> _retomar() async {
    if (state.fase != FaseCorrida.semCorrida) {
      return;
    }
    final ({PedidoEnviado enviado, PedidoCorrida pedido})? ativa =
        await _repositorio.corridaAtiva();
    if (ativa == null || state.fase != FaseCorrida.semCorrida) {
      return;
    }
    state = state.copiarCom(
      fase: FaseCorrida.aProcurar,
      enviado: ativa.enviado,
      pedido: ativa.pedido,
    );
    _acompanhar(ativa.enviado.id);
  }

  Future<void> pedir({required String origemNome}) async {
    final EstadoMapa mapa = ref.read(controladorMapaProvider);
    final Local? destino = mapa.destino;
    if (destino == null || state.aProcessar) {
      return;
    }
    final double? preco = precoApresentado(
      mapa.precosEstimados,
      state.tipoVeiculo,
    );
    final bool emDinheiro = state.formaPagamento == FormaPagamento.dinheiro;
    if (emDinheiro && !notaChega(state.notaPagamento, preco)) {
      state = state.copiarCom(
        erro: 'Essa nota não chega para o preço. Escolhe uma nota maior.',
      );
      return;
    }
    final PedidoCorrida pedido = PedidoCorrida(
      origem: mapa.posicaoAtual ?? _centroVilankulos,
      origemNome: origemNome,
      destino: destino.coordenada,
      destinoNome: destino.nome,
      tipoVeiculo: state.tipoVeiculo,
      modoPreco: mapa.modoPreco,
      comCarga: state.comCarga,
      temBarco: state.temBarco,
      formaPagamento: state.formaPagamento,
      notaPagamento: emDinheiro ? state.notaPagamento : null,
      notaVoz: state.notaVoz,
    );
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      final PedidoEnviado enviado = await _repositorio.pedir(pedido);
      state = state.copiarCom(
        fase: FaseCorrida.aProcurar,
        enviado: enviado,
        pedido: pedido,
        aProcessar: false,
      );
      _acompanhar(enviado.id);
    } on ExcecaoCorrida catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  void _acompanhar(String corridaId) {
    _pararAcompanhamento();
    _limiteProcura = Timer(_esperaMaxima, _desistirDeProcurar);
    _subSituacao = _repositorio.acompanhar(corridaId).listen(_aoMudar);
  }

  Future<void> _desistirDeProcurar() async {
    final String? id = state.enviado?.id;
    if (state.fase != FaseCorrida.aProcurar || id == null) {
      return;
    }
    try {
      await _repositorio.cancelar(id);
    } on ExcecaoCorrida {
      // Se entretanto alguém aceitou, o acompanhamento trata disso.
      return;
    }
    _voltarAoInicio(
      erro:
          'Nenhum motorista aceitou a tempo. Tenta de novo ou escolhe outro '
          'veículo.',
      limparDestino: false,
    );
  }

  void _aoMudar(SituacaoCorrida situacao) {
    _ultimaSituacao = situacao;
    final bool precisaDeMotorista =
        situacao.estado == EstadoServidorCorrida.aceite ||
        situacao.estado == EstadoServidorCorrida.emCurso ||
        situacao.estado == EstadoServidorCorrida.terminada;
    if (precisaDeMotorista && state.corrida == null) {
      _carregarDetalhes();
      return;
    }
    _aplicar(situacao);
  }

  Future<void> _carregarDetalhes() async {
    final PedidoEnviado? enviado = state.enviado;
    final PedidoCorrida? pedido = state.pedido;
    if (_aCarregarDetalhes || enviado == null || pedido == null) {
      return;
    }
    _aCarregarDetalhes = true;
    try {
      final Corrida corrida = await _repositorio.detalhes(enviado, pedido);
      if (state.enviado?.id != enviado.id) {
        return;
      }
      _limiteProcura?.cancel();
      state = state.copiarCom(corrida: corrida);
      final SituacaoCorrida? ultima = _ultimaSituacao;
      if (ultima != null) {
        _aplicar(ultima);
      }
    } on ExcecaoCorrida {
      // Tenta de novo na próxima consulta.
    } finally {
      _aCarregarDetalhes = false;
    }
  }

  void _aplicar(SituacaoCorrida situacao) {
    final Corrida? corrida = state.corrida;
    final Coordenada? posicao = situacao.posicaoMotoqueiro;
    switch (situacao.estado) {
      case EstadoServidorCorrida.pedida:
        return;
      case EstadoServidorCorrida.aceite:
        if (corrida == null) {
          return;
        }
        state = state.copiarCom(
          fase: FaseCorrida.motoqueiroACaminho,
          aproximacao: posicao == null
              ? null
              : AproximacaoMotoqueiro(
                  metros: posicao.distanciaEmMetrosAte(corrida.pedido.origem),
                  posicao: posicao,
                ),
        );
      case EstadoServidorCorrida.emCurso:
        if (corrida == null) {
          return;
        }
        state = state.copiarCom(
          fase: FaseCorrida.emViagem,
          corrida: corrida.iniciadaEm == null
              ? corrida.copiarCom(
                  iniciadaEm: situacao.iniciadaEm ?? DateTime.now(),
                )
              : null,
          progresso: posicao == null ? null : _progresso(corrida, posicao),
        );
      case EstadoServidorCorrida.terminada:
        if (corrida == null) {
          return;
        }
        _subSituacao?.cancel();
        _subSituacao = null;
        state = state.copiarCom(
          fase: FaseCorrida.avaliacao,
          corrida: corrida.copiarCom(
            preco: situacao.preco,
            concluidaEm: DateTime.now(),
          ),
          aProcessar: false,
        );
      case EstadoServidorCorrida.cancelada:
        if (situacao.canceladaPorMim) {
          return;
        }
        _voltarAoInicio(
          erro: situacao.semMotorista
              ? 'Nenhum motorista aceitou a tempo. Tenta de novo.'
              : 'A viagem foi cancelada pelo motorista. Pede outra.',
          limparDestino: false,
        );
    }
  }

  ProgressoViagem _progresso(Corrida corrida, Coordenada posicao) {
    final double total = max(
      1,
      corrida.pedido.origem.distanciaEmMetrosAte(corrida.pedido.destino),
    );
    final double falta = posicao.distanciaEmMetrosAte(corrida.pedido.destino);
    return ProgressoViagem(
      fracao: (1 - falta / total).clamp(0, 1),
      kmRestantes: falta / 1000,
      posicao: posicao,
    );
  }

  Future<void> cancelar() async {
    final String? id = state.enviado?.id;
    if (id == null || state.aProcessar) {
      return;
    }
    final bool aindaAProcurar = state.fase == FaseCorrida.aProcurar;
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _repositorio.cancelar(id);
      _voltarAoInicio(limparDestino: !aindaAProcurar);
    } on ExcecaoCorrida catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  /// Só na app: o servidor ainda não guarda paragens nem muda o preço.
  void adicionarParagem(Local local) {
    final Corrida? corrida = state.corrida;
    if (corrida == null) {
      return;
    }
    state = state.copiarCom(
      corrida: corrida.copiarCom(
        paragens: <ParagemPercurso>[
          ...corrida.paragens,
          ParagemPercurso(nome: local.nome, coordenada: local.coordenada),
        ],
      ),
    );
  }

  Future<void> avaliar({
    required int nota,
    required Set<String> etiquetas,
    required int gorjeta,
    String? comentario,
  }) async {
    final Corrida? corrida = state.corrida;
    if (corrida == null || state.aProcessar) {
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _repositorio.avaliar(
        AvaliacaoCorrida(
          corridaId: corrida.id,
          nota: nota,
          etiquetas: etiquetas,
          gorjeta: gorjeta,
          comentario: comentario,
        ),
      );
      _voltarAoInicio();
    } on ExcecaoCorrida catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  void saltarAvaliacao() => _voltarAoInicio();

  /// Regista o alerta no servidor com a posição mais recente. Devolve
  /// `false` se não conseguiu (sem rede): o ecrã continua a mostrar os
  /// números de emergência.
  Future<bool> registarSos() async {
    final Coordenada? posicao =
        state.progresso?.posicao ??
        ref.read(controladorMapaProvider).posicaoAtual;
    try {
      await _repositorio.registarSos(state.enviado?.id, posicao);
      return true;
    } on ExcecaoCorrida {
      return false;
    }
  }

  /// Texto para a família acompanhar. Não inclui o código de subida.
  String textoPartilha() {
    final Corrida? corrida = state.corrida;
    if (corrida == null) {
      return '';
    }
    final MotoqueiroAtribuido m = corrida.motoqueiro;
    final String? colete = m.numeroColete;
    return 'Estou a caminho de ${corrida.pedido.destinoNome} com a All with us. '
        'Motorista: ${m.nome}. '
        '${colete == null ? '' : 'Colete nº $colete, '}'
        '${m.descricaoVeiculo}, matrícula ${m.matricula}.';
  }

  void _voltarAoInicio({String? erro, bool limparDestino = true}) {
    _pararAcompanhamento();
    if (limparDestino) {
      ref.read(controladorMapaProvider.notifier).limparDestino();
    }
    state = state.limpo(erro: erro);
  }
}

final NotifierProvider<ControladorCorrida, EstadoCorrida>
controladorCorridaProvider =
    NotifierProvider<ControladorCorrida, EstadoCorrida>(ControladorCorrida.new);

final FutureProvider<List<ViagemPassada>> historicoCorridasProvider =
    FutureProvider<List<ViagemPassada>>((Ref ref) {
      ref.watch(controladorCorridaProvider.select((EstadoCorrida e) => e.fase));
      return ref.read(repositorioCorridaProvider).historico();
    });
