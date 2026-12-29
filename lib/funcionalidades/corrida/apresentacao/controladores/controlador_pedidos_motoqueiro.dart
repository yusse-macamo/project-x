import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/apresentacao/controladores/controlador_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/utilizador.dart';
import 'package:project_x/funcionalidades/corrida/dados/repositorio_corrida.dart';
import 'package:project_x/funcionalidades/corrida/dominio/corrida.dart';
import 'package:project_x/funcionalidades/localizacao/dados/repositorio_localizacao.dart';
import 'package:project_x/funcionalidades/localizacao/dominio/coordenada.dart';
import 'package:project_x/funcionalidades/localizacao/dominio/excecoes.dart';

enum FaseMotoqueiro { livre, pedidoRecebido, aCaminhoDaRecolha, emViagem }

class EstadoPedidosMotoqueiro {
  const EstadoPedidosMotoqueiro({
    this.fase = FaseMotoqueiro.livre,
    this.disponivel = false,
    this.pedido,
    this.segundosRestantes = 0,
    this.aProcessar = false,
    this.semLigacao = false,
    this.erro,
  });

  final FaseMotoqueiro fase;
  final bool disponivel;
  final PedidoParaMotoqueiro? pedido;
  final int segundosRestantes;
  final bool aProcessar;

  /// A última consulta ao servidor falhou; tenta de novo sozinho.
  final bool semLigacao;
  final String? erro;

  EstadoPedidosMotoqueiro copiarCom({
    FaseMotoqueiro? fase,
    bool? disponivel,
    PedidoParaMotoqueiro? pedido,
    bool limparPedido = false,
    int? segundosRestantes,
    bool? aProcessar,
    bool? semLigacao,
    String? erro,
    bool limparErro = false,
  }) {
    return EstadoPedidosMotoqueiro(
      fase: fase ?? this.fase,
      disponivel: disponivel ?? this.disponivel,
      pedido: limparPedido ? null : (pedido ?? this.pedido),
      segundosRestantes: segundosRestantes ?? this.segundosRestantes,
      aProcessar: aProcessar ?? this.aProcessar,
      semLigacao: semLigacao ?? this.semLigacao,
      erro: limparErro ? null : (erro ?? this.erro),
    );
  }
}

/// Enquanto o motorista está online (ou numa corrida), um ciclo a cada
/// [_intervalo] envia a posição de 2 em 2 voltas e, conforme a fase, procura
/// pedidos novos ou confirma que o passageiro não cancelou.
class ControladorPedidosMotoqueiro extends Notifier<EstadoPedidosMotoqueiro> {
  static const int _segundosParaAceitar = 15;
  static const Duration _intervalo = Duration(seconds: 4);

  Timer? _ciclo;
  Timer? _contagem;
  int _volta = 0;
  bool _aMeioDeUmaVolta = false;
  Coordenada? _ultimaPosicao;

  /// Pedidos já recusados ou deixados expirar: não voltam a aparecer.
  final Set<String> _ignorados = <String>{};

  @override
  EstadoPedidosMotoqueiro build() {
    final (String?, TipoUtilizador?) sessao = ref.watch(
      controladorAutenticacaoProvider.select(
        (EstadoAutenticacao estado) =>
            (estado.utilizador?.id, estado.utilizador?.tipo),
      ),
    );
    ref.onDispose(_pararTudo);
    _ignorados.clear();
    if (sessao.$1 != null && sessao.$2 == TipoUtilizador.motoqueiro) {
      Future<void>.microtask(_retomar);
    }
    return const EstadoPedidosMotoqueiro();
  }

  RepositorioPedidosMotoqueiro get _repositorio =>
      ref.read(repositorioPedidosMotoqueiroProvider);

  String? get codigoDeTeste => _repositorio.codigoDeTeste;
  bool get modoDeTeste => _repositorio.modoDeTeste;

  void _pararTudo() {
    _ciclo?.cancel();
    _ciclo = null;
    _contagem?.cancel();
    _contagem = null;
  }

  void _iniciarCiclo() {
    _ciclo?.cancel();
    _volta = 0;
    _ciclo = Timer.periodic(_intervalo, (_) => _umaVolta());
    unawaited(_umaVolta());
  }

  Future<void> _retomar() async {
    final ({PedidoParaMotoqueiro pedido, EstadoServidorCorrida estado})? ativa =
        await _repositorio.corridaAtiva();
    if (ativa == null || state.fase != FaseMotoqueiro.livre) {
      return;
    }
    state = EstadoPedidosMotoqueiro(
      fase: ativa.estado == EstadoServidorCorrida.emCurso
          ? FaseMotoqueiro.emViagem
          : FaseMotoqueiro.aCaminhoDaRecolha,
      disponivel: true,
      pedido: ativa.pedido,
    );
    _iniciarCiclo();
  }

  Future<void> definirDisponivel(bool disponivel) async {
    if (state.fase != FaseMotoqueiro.livre &&
        state.fase != FaseMotoqueiro.pedidoRecebido) {
      return;
    }
    _pararTudo();
    state = EstadoPedidosMotoqueiro(disponivel: disponivel);
    if (disponivel) {
      final Coordenada? posicao = await _lerPosicao();
      if (posicao == null) {
        state = const EstadoPedidosMotoqueiro(
          erro:
              'Liga a localização para receber pedidos: os passageiros são '
              'escolhidos pela distância a ti.',
        );
        return;
      }
      _iniciarCiclo();
    } else {
      final Coordenada? posicao = _ultimaPosicao;
      if (posicao != null) {
        try {
          await _repositorio.atualizarPosicao(posicao, disponivel: false);
        } on ExcecaoCorrida {
          // O servidor também deixa de mostrar pedidos a quem não manda a
          // posição há 2 minutos.
        }
      }
    }
  }

  Future<Coordenada?> _lerPosicao() async {
    try {
      final Coordenada posicao = await ref
          .read(repositorioLocalizacaoProvider)
          .posicaoAtual();
      _ultimaPosicao = posicao;
      return posicao;
    } on ExcecaoLocalizacao {
      return null;
    }
  }

  Future<void> _umaVolta() async {
    if (_aMeioDeUmaVolta) {
      return;
    }
    _aMeioDeUmaVolta = true;
    try {
      final bool enviarPosicao = _volta % 2 == 0;
      _volta++;
      if (enviarPosicao) {
        final Coordenada? posicao = await _lerPosicao() ?? _ultimaPosicao;
        if (posicao != null) {
          await _repositorio.atualizarPosicao(
            posicao,
            disponivel: state.fase == FaseMotoqueiro.livre,
          );
        }
      }
      switch (state.fase) {
        case FaseMotoqueiro.livre:
          await _procurarPedidos();
        case FaseMotoqueiro.pedidoRecebido:
          break;
        case FaseMotoqueiro.aCaminhoDaRecolha:
        case FaseMotoqueiro.emViagem:
          await _confirmarQueContinua();
      }
      if (state.semLigacao) {
        state = state.copiarCom(semLigacao: false);
      }
    } on ExcecaoCorrida {
      state = state.copiarCom(semLigacao: true);
    } finally {
      _aMeioDeUmaVolta = false;
    }
  }

  Future<void> _procurarPedidos() async {
    final List<PedidoParaMotoqueiro> pedidos = await _repositorio
        .pedidosDisponiveis();
    if (state.fase != FaseMotoqueiro.livre || !state.disponivel) {
      return;
    }
    for (final PedidoParaMotoqueiro pedido in pedidos) {
      if (!_ignorados.contains(pedido.id)) {
        _mostrarPedido(pedido);
        return;
      }
    }
  }

  Future<void> _confirmarQueContinua() async {
    final PedidoParaMotoqueiro? pedido = state.pedido;
    if (pedido == null) {
      return;
    }
    final EstadoServidorCorrida? estado = await _repositorio.estado(pedido.id);
    if (estado == EstadoServidorCorrida.cancelada &&
        state.pedido?.id == pedido.id) {
      _voltarAFicarLivre(erro: 'O passageiro cancelou a viagem.');
    }
  }

  void _mostrarPedido(PedidoParaMotoqueiro pedido) {
    state = EstadoPedidosMotoqueiro(
      fase: FaseMotoqueiro.pedidoRecebido,
      disponivel: true,
      pedido: pedido,
      segundosRestantes: _segundosParaAceitar,
    );
    _contagem?.cancel();
    _contagem = Timer.periodic(const Duration(seconds: 1), (Timer _) {
      final int restantes = state.segundosRestantes - 1;
      if (restantes <= 0) {
        recusar();
        return;
      }
      state = state.copiarCom(segundosRestantes: restantes);
    });
  }

  Future<void> recusar() async {
    _contagem?.cancel();
    final PedidoParaMotoqueiro? pedido = state.pedido;
    if (pedido != null) {
      _ignorados.add(pedido.id);
    }
    _voltarAFicarLivre();
  }

  void _voltarAFicarLivre({String? erro}) {
    _contagem?.cancel();
    state = EstadoPedidosMotoqueiro(disponivel: true, erro: erro);
    if (_ciclo == null) {
      _iniciarCiclo();
    }
  }

  Future<void> aceitar() async {
    final PedidoParaMotoqueiro? pedido = state.pedido;
    if (pedido == null || state.aProcessar) {
      return;
    }
    _contagem?.cancel();
    state = state.copiarCom(aProcessar: true);
    try {
      final PedidoParaMotoqueiro aceite = await _repositorio.aceitar(pedido);
      state = EstadoPedidosMotoqueiro(
        fase: FaseMotoqueiro.aCaminhoDaRecolha,
        disponivel: true,
        pedido: aceite,
      );
    } on ExcecaoCorrida catch (e) {
      _ignorados.add(pedido.id);
      _voltarAFicarLivre(erro: e.mensagem);
    }
  }

  Future<void> iniciar(String codigo) async {
    final PedidoParaMotoqueiro? pedido = state.pedido;
    if (pedido == null || state.aProcessar) {
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _repositorio.iniciar(pedido, codigo);
      state = state.copiarCom(fase: FaseMotoqueiro.emViagem, aProcessar: false);
    } on ExcecaoCorrida catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  Future<void> terminar() async {
    final PedidoParaMotoqueiro? pedido = state.pedido;
    if (pedido == null || state.aProcessar) {
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _repositorio.terminar(pedido);
      _voltarAFicarLivre();
    } on ExcecaoCorrida catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  /// Só antes de o passageiro subir.
  Future<void> cancelar() async {
    final PedidoParaMotoqueiro? pedido = state.pedido;
    if (pedido == null ||
        state.aProcessar ||
        state.fase != FaseMotoqueiro.aCaminhoDaRecolha) {
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _repositorio.cancelar(pedido);
      _ignorados.add(pedido.id);
      _voltarAFicarLivre();
    } on ExcecaoCorrida catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  void limparErro() => state = state.copiarCom(limparErro: true);
}

/// Atualiza sempre que o motorista volta a ficar livre (por exemplo, depois
/// de terminar uma corrida).
final FutureProvider<({int corridas, double ganhos})>
resumoHojeMotoqueiroProvider = FutureProvider<({int corridas, double ganhos})>((
  Ref ref,
) {
  ref.watch(
    controladorPedidosMotoqueiroProvider.select(
      (EstadoPedidosMotoqueiro e) => e.fase == FaseMotoqueiro.livre,
    ),
  );
  return ref.read(repositorioPedidosMotoqueiroProvider).resumoHoje();
});

final NotifierProvider<ControladorPedidosMotoqueiro, EstadoPedidosMotoqueiro>
controladorPedidosMotoqueiroProvider =
    NotifierProvider<ControladorPedidosMotoqueiro, EstadoPedidosMotoqueiro>(
      ControladorPedidosMotoqueiro.new,
    );
