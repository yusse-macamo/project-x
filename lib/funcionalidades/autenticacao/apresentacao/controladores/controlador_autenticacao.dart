import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/autenticacao/dados/repositorio_autenticacao.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/utilizador.dart';

enum FaseAutenticacao {
  inicial,

  /// Ecrã de boas-vindas, com "Entrar" e "Criar conta".
  semSessao,
  criarConta,
  entrar,
  escolherTipo,
  perfilIncompleto,

  /// Entrou pelo link do email de "senha nova": escolhe a senha antes de
  /// continuar.
  novaSenha,
  autenticado,
}

class EstadoAutenticacao {
  const EstadoAutenticacao({
    this.fase = FaseAutenticacao.inicial,
    this.telefone,
    this.utilizador,
    this.aProcessar = false,
    this.erro,
    this.emailPorConfirmar,
  });

  final FaseAutenticacao fase;
  final String? telefone;
  final Utilizador? utilizador;
  final bool aProcessar;
  final String? erro;

  /// Conta criada à espera de confirmação: o ecrã de entrada avisa e
  /// preenche o email.
  final String? emailPorConfirmar;

  EstadoAutenticacao copiarCom({
    FaseAutenticacao? fase,
    String? telefone,
    Utilizador? utilizador,
    bool? aProcessar,
    String? erro,
    bool limparErro = false,
    String? emailPorConfirmar,
    bool limparEmailPorConfirmar = false,
  }) {
    return EstadoAutenticacao(
      fase: fase ?? this.fase,
      telefone: telefone ?? this.telefone,
      utilizador: utilizador ?? this.utilizador,
      aProcessar: aProcessar ?? this.aProcessar,
      erro: limparErro ? null : (erro ?? this.erro),
      emailPorConfirmar: limparEmailPorConfirmar
          ? null
          : (emailPorConfirmar ?? this.emailPorConfirmar),
    );
  }
}

class ControladorAutenticacao extends Notifier<EstadoAutenticacao> {
  /// Fica `true` desde o link de recuperação até a senha nova ser gravada,
  /// para a verificação de sessão do arranque não passar à frente.
  bool _aRecuperarSenha = false;

  @override
  EstadoAutenticacao build() {
    final StreamSubscription<void> subscricao = ref
        .read(repositorioAutenticacaoProvider)
        .pedidosNovaSenha
        .listen((_) => _entrouPeloLinkNovaSenha());
    ref.onDispose(subscricao.cancel);
    return const EstadoAutenticacao();
  }

  void _entrouPeloLinkNovaSenha() {
    _aRecuperarSenha = true;
    state = state.copiarCom(fase: FaseAutenticacao.novaSenha, limparErro: true);
  }

  Future<void> definirNovaSenha(String senha) async {
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _repositorio.definirNovaSenha(senha);
      _aRecuperarSenha = false;
      final Utilizador? utilizador =
          state.utilizador ?? await _repositorio.sessaoAtual();
      if (utilizador == null) {
        state = const EstadoAutenticacao(fase: FaseAutenticacao.entrar);
        return;
      }
      state = state.copiarCom(
        fase: _faseDe(utilizador),
        utilizador: utilizador,
        aProcessar: false,
      );
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  /// Desistir da senha nova termina a sessão aberta pelo link.
  Future<void> cancelarNovaSenha() async {
    _aRecuperarSenha = false;
    await terminarSessao();
  }

  RepositorioAutenticacao get _repositorio =>
      ref.read(repositorioAutenticacaoProvider);

  List<ContaDeTeste> get contasDeTeste => _repositorio.contasDeTeste;

  /// Já não há escolha de tipo à entrada: sem tipo, a pessoa é cliente.
  static FaseAutenticacao _faseDe(Utilizador utilizador) {
    return utilizador.perfilCompleto
        ? FaseAutenticacao.autenticado
        : FaseAutenticacao.perfilIncompleto;
  }

  /// Abre de novo "Como queres usar a Vila Rota?" sem apagar a escolha atual: a
  /// pessoa pode trocar de tipo de motorista ou desistir e voltar onde
  /// estava ([cancelarEscolhaTipo]).
  void voltarAEscolherTipo() {
    if (state.utilizador == null) {
      return;
    }
    state = state.copiarCom(
      fase: FaseAutenticacao.escolherTipo,
      limparErro: true,
    );
  }

  /// Só faz sentido para quem já tinha escolhido; devolve `false` se não há
  /// escolha anterior para onde voltar.
  bool cancelarEscolhaTipo() {
    final Utilizador? utilizador = state.utilizador;
    if (utilizador?.tipo == null) {
      return false;
    }
    state = state.copiarCom(fase: _faseDe(utilizador!));
    return true;
  }

  /// Serve para a primeira escolha e para mudar mais tarde pelo menu.
  Future<void> escolherTipo(TipoUtilizador tipo) async {
    final Utilizador? utilizador = state.utilizador;
    if (utilizador == null) {
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      final Utilizador atualizado = await _repositorio.guardarTipo(
        utilizador: utilizador,
        tipo: tipo,
      );
      state = state.copiarCom(
        fase: _faseDe(atualizado),
        utilizador: atualizado,
        aProcessar: false,
      );
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  Future<void> verificarSessao() async {
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      final Utilizador? utilizador = await _repositorio.sessaoAtual();
      if (utilizador == null) {
        state = state.copiarCom(
          fase: FaseAutenticacao.semSessao,
          aProcessar: false,
        );
        return;
      }
      state = state.copiarCom(
        fase: _aRecuperarSenha
            ? FaseAutenticacao.novaSenha
            : _faseDe(utilizador),
        utilizador: utilizador,
        telefone: utilizador.telefone,
        aProcessar: false,
      );
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  Future<void> entrar({required String email, required String senha}) async {
    if (state.aProcessar) {
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      final Utilizador utilizador = await _repositorio.entrar(
        email: email.trim(),
        senha: senha,
      );
      state = state.copiarCom(
        fase: _faseDe(utilizador),
        utilizador: utilizador,
        telefone: utilizador.telefone,
        aProcessar: false,
        limparEmailPorConfirmar: true,
      );
    } on ExcecaoEmailPorConfirmar catch (e) {
      state = state.copiarCom(
        aProcessar: false,
        erro: e.mensagem,
        emailPorConfirmar: email.trim().toLowerCase(),
      );
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  /// Devolve `true` se o email de confirmação voltou a sair. Em caso de
  /// falha, a mensagem fica em [EstadoAutenticacao.erro].
  Future<bool> reenviarConfirmacao() async {
    final String? email = state.emailPorConfirmar;
    if (email == null) {
      return false;
    }
    state = state.copiarCom(limparErro: true);
    try {
      await _repositorio.reenviarConfirmacao(email);
      return true;
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(erro: e.mensagem);
      return false;
    }
  }

  /// Devolve `true` se o email de recuperação saiu. Em caso de falha, a
  /// mensagem fica em [EstadoAutenticacao.erro].
  Future<bool> pedirNovaSenha(String email) async {
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _repositorio.pedirNovaSenha(email.trim());
      state = state.copiarCom(aProcessar: false);
      return true;
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
      return false;
    }
  }

  Future<void> guardarNome(String nome) async {
    final Utilizador? utilizador = state.utilizador;
    if (utilizador == null) {
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      final Utilizador atualizado = await _repositorio.guardarNome(
        utilizador: utilizador,
        nome: nome,
      );
      state = state.copiarCom(
        fase: _faseDe(atualizado),
        utilizador: atualizado,
        aProcessar: false,
      );
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  Future<void> terminarSessao() async {
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      await _repositorio.terminarSessao();
      state = const EstadoAutenticacao(fase: FaseAutenticacao.semSessao);
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  void irParaCriarConta() {
    state = state.copiarCom(
      fase: FaseAutenticacao.criarConta,
      limparErro: true,
      limparEmailPorConfirmar: true,
    );
  }

  Future<void> criarConta({
    required String nome,
    required String email,
    required String senha,
    required Cidade cidade,
  }) async {
    if (state.aProcessar) {
      return;
    }
    state = state.copiarCom(aProcessar: true, limparErro: true);
    try {
      final Utilizador? utilizador = await _repositorio.criarConta(
        nome: nome.trim().replaceAll(RegExp(r'\s+'), ' '),
        email: email.trim(),
        senha: senha,
        cidade: cidade,
      );
      if (utilizador == null) {
        state = state.copiarCom(
          fase: FaseAutenticacao.entrar,
          aProcessar: false,
          emailPorConfirmar: email.trim().toLowerCase(),
        );
        return;
      }
      state = state.copiarCom(
        fase: _faseDe(utilizador),
        utilizador: utilizador,
        aProcessar: false,
      );
    } on ExcecaoAutenticacao catch (e) {
      state = state.copiarCom(aProcessar: false, erro: e.mensagem);
    }
  }

  void irParaEntrar() {
    state = state.copiarCom(fase: FaseAutenticacao.entrar, limparErro: true);
  }

  void voltarAsBoasVindas() {
    state = state.copiarCom(fase: FaseAutenticacao.semSessao, limparErro: true);
  }

  void limparErro() {
    state = state.copiarCom(limparErro: true);
  }
}

final NotifierProvider<ControladorAutenticacao, EstadoAutenticacao>
controladorAutenticacaoProvider =
    NotifierProvider<ControladorAutenticacao, EstadoAutenticacao>(
      ControladorAutenticacao.new,
    );
