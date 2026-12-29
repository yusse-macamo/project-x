import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/gateway_sms/dados/enviador_sms.dart';
import 'package:project_x/funcionalidades/gateway_sms/dados/repositorio_fila_sms.dart';
import 'package:project_x/funcionalidades/gateway_sms/dominio/sms_pendente.dart';

enum FaseGateway { aVerificar, semSessao, pronto }

class EstadoGateway {
  const EstadoGateway({
    this.fase = FaseGateway.aVerificar,
    this.email,
    this.temPermissao = true,
    this.bateriaSemRestricoes = true,
    this.sims = const <CartaoSim>[],
    this.simEscolhido,
    this.ligado = false,
    this.aProcessar = false,
    this.semLigacao = false,
    this.erro,
    this.enviadas = 0,
    this.falhadas = 0,
    this.ultimaVerificacao,
    this.registos = const <RegistoEnvio>[],
  });

  final FaseGateway fase;
  final String? email;
  final bool temPermissao;
  final bool bateriaSemRestricoes;
  final List<CartaoSim> sims;

  /// `null` = o SIM predefinido do telemóvel para SMS.
  final int? simEscolhido;
  final bool ligado;
  final bool aProcessar;
  final bool semLigacao;
  final String? erro;
  final int enviadas;
  final int falhadas;
  final DateTime? ultimaVerificacao;

  /// Os mais recentes primeiro.
  final List<RegistoEnvio> registos;

  EstadoGateway copiarCom({
    FaseGateway? fase,
    String? email,
    bool? temPermissao,
    bool? bateriaSemRestricoes,
    List<CartaoSim>? sims,
    int? simEscolhido,
    bool simPredefinido = false,
    bool? ligado,
    bool? aProcessar,
    bool? semLigacao,
    String? erro,
    bool limparErro = false,
    int? enviadas,
    int? falhadas,
    DateTime? ultimaVerificacao,
    List<RegistoEnvio>? registos,
  }) {
    return EstadoGateway(
      fase: fase ?? this.fase,
      email: email ?? this.email,
      temPermissao: temPermissao ?? this.temPermissao,
      bateriaSemRestricoes: bateriaSemRestricoes ?? this.bateriaSemRestricoes,
      sims: sims ?? this.sims,
      simEscolhido: simPredefinido ? null : (simEscolhido ?? this.simEscolhido),
      ligado: ligado ?? this.ligado,
      aProcessar: aProcessar ?? this.aProcessar,
      semLigacao: semLigacao ?? this.semLigacao,
      erro: limparErro ? null : (erro ?? this.erro),
      enviadas: enviadas ?? this.enviadas,
      falhadas: falhadas ?? this.falhadas,
      ultimaVerificacao: ultimaVerificacao ?? this.ultimaVerificacao,
      registos: registos ?? this.registos,
    );
  }
}

class ControladorGateway extends Notifier<EstadoGateway> {
  static const Duration _intervalo = Duration(seconds: 3);
  static const int _maxRegistos = 30;

  Timer? _temporizador;
  bool _aMeioDeUmCiclo = false;

  @override
  EstadoGateway build() {
    ref.onDispose(() => _temporizador?.cancel());
    return const EstadoGateway();
  }

  RepositorioFilaSms get _fila => ref.read(repositorioFilaSmsProvider);
  EnviadorSms get _enviador => ref.read(enviadorSmsProvider);

  /// Também corre quando o Android volta a arrancar o serviço depois de
  /// matar o processo: nesse caso o gateway religa-se sozinho.
  Future<void> verificar() async {
    final bool servicoAtivo = await _enviador.servicoAtivo();
    if (!_fila.sessaoIniciada) {
      if (servicoAtivo) {
        await _enviador.pararServico();
      }
      state = state.copiarCom(fase: FaseGateway.semSessao);
      return;
    }
    state = state.copiarCom(fase: FaseGateway.pronto, email: _fila.emailSessao);
    await atualizarPermissoes();
    if (servicoAtivo) {
      await ligar();
    }
  }

  Future<void> entrar({
    required String email,
    required String palavraPasse,
  }) async {
    final String emailLimpo = email.trim();
    if (!emailLimpo.contains('@') || palavraPasse.isEmpty) {
      state = state.copiarCom(
        erro: 'Escreve o email e a palavra-passe da conta do gateway.',
      );
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _fila.entrar(email: emailLimpo, palavraPasse: palavraPasse);
      state = state.copiarCom(
        fase: FaseGateway.pronto,
        email: _fila.emailSessao,
        aProcessar: false,
      );
      await atualizarPermissoes();
    } on ExcecaoGateway catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  Future<void> sair() async {
    await desligar();
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _fila.sair();
      state = const EstadoGateway(fase: FaseGateway.semSessao);
    } on ExcecaoGateway catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  Future<void> atualizarPermissoes() async {
    final bool permissao = await _enviador.temPermissao();
    final bool bateria = await _enviador.bateriaSemRestricoes();
    final List<CartaoSim> sims = permissao
        ? await _enviador.listarSims()
        : const <CartaoSim>[];
    final int? escolhido = await _enviador.simEscolhido();
    state = state.copiarCom(
      temPermissao: permissao,
      bateriaSemRestricoes: bateria,
      sims: sims,
      simEscolhido: escolhido,
      simPredefinido: escolhido == null,
    );
  }

  Future<void> pedirPermissao() async {
    await _enviador.pedirPermissao();
    await atualizarPermissoes();
  }

  /// `null` volta ao SIM predefinido do telemóvel.
  Future<void> escolherSim(int? id) async {
    await _enviador.escolherSim(id);
    state = state.copiarCom(simEscolhido: id, simPredefinido: id == null);
  }

  /// O resultado chega quando a app volta das definições do sistema
  /// ([atualizarPermissoes]).
  Future<void> pedirBateriaSemRestricoes() =>
      _enviador.pedirBateriaSemRestricoes();

  Future<void> ligar() async {
    if (state.ligado) {
      return;
    }
    state = state.copiarCom(limparErro: true);
    if (!state.temPermissao) {
      await pedirPermissao();
    }
    if (!state.temPermissao) {
      state = state.copiarCom(
        erro:
            'Faltam permissões. Toca em "Dar permissão" e escolhe '
            '"Permitir" em todas.',
      );
      return;
    }
    state = state.copiarCom(ligado: true, semLigacao: false);
    await _enviador.iniciarServico();
    _temporizador?.cancel();
    _temporizador = Timer.periodic(_intervalo, (_) => _ciclo());
    unawaited(_ciclo());
  }

  Future<void> desligar() async {
    _temporizador?.cancel();
    _temporizador = null;
    await _enviador.pararServico();
    state = state.copiarCom(ligado: false, semLigacao: false);
  }

  void limparErro() {
    state = state.copiarCom(limparErro: true);
  }

  Future<void> _ciclo() async {
    if (_aMeioDeUmCiclo || !state.ligado) {
      return;
    }
    _aMeioDeUmCiclo = true;
    try {
      final List<SmsPendente> pendentes = await _fila.reservar();
      state = state.copiarCom(
        semLigacao: false,
        ultimaVerificacao: DateTime.now(),
      );
      // Termina o lote mesmo que desliguem a meio: estas mensagens já estão
      // reservadas e só voltariam à fila daqui a 2 minutos.
      for (final SmsPendente sms in pendentes) {
        await _enviarUma(sms);
      }
    } on ExcecaoGateway catch (e) {
      if (e.semPermissao) {
        await desligar();
        state = state.copiarCom(erro: e.mensagem);
      } else {
        state = state.copiarCom(semLigacao: true);
      }
    } finally {
      _aMeioDeUmCiclo = false;
    }
  }

  Future<void> _enviarUma(SmsPendente sms) async {
    ExcecaoEnvioSms? falha;
    try {
      await _enviador.enviar(telefone: sms.telefone, mensagem: sms.mensagem);
    } on ExcecaoEnvioSms catch (e) {
      falha = e;
    }

    _registar(
      RegistoEnvio(
        hora: DateTime.now(),
        telefone: sms.telefone,
        sucesso: falha == null,
        falha: falha?.descricao,
      ),
    );

    if (falha?.codigo == 'sem_permissao') {
      state = state.copiarCom(temPermissao: false);
      await desligar();
    }

    // Se a confirmação falhar (sem internet), a reserva expira e a mensagem
    // volta à fila: o cliente pode receber a SMS duas vezes, nunca nenhuma.
    try {
      await _fila.confirmar(
        sms.id,
        sucesso: falha == null,
        falha: falha?.codigo,
      );
    } on ExcecaoGateway {
      state = state.copiarCom(semLigacao: true);
    }
  }

  void _registar(RegistoEnvio registo) {
    final List<RegistoEnvio> registos = <RegistoEnvio>[
      registo,
      ...state.registos,
    ];
    state = state.copiarCom(
      enviadas: state.enviadas + (registo.sucesso ? 1 : 0),
      falhadas: state.falhadas + (registo.sucesso ? 0 : 1),
      registos: registos.length > _maxRegistos
          ? registos.sublist(0, _maxRegistos)
          : registos,
    );
  }
}

final NotifierProvider<ControladorGateway, EstadoGateway>
controladorGatewayProvider =
    NotifierProvider<ControladorGateway, EstadoGateway>(ControladorGateway.new);
