import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/autenticacao/dominio/utilizador.dart';
import 'package:project_x/nucleo/configuracao/configuracao_supabase.dart';
import 'package:project_x/nucleo/supabase/cliente_supabase.dart';

typedef ContaDeTeste = ({String rotulo, String email, String senha});

abstract interface class RepositorioAutenticacao {
  /// Contas que já existem sem serem criadas, só na implementação simulada
  /// (a memória perde-se ao fechar a app). Vazia com o servidor real.
  List<ContaDeTeste> get contasDeTeste;

  Future<Utilizador?> sessaoAtual();

  /// Devolve `null` quando a conta foi criada mas o email ainda tem de ser
  /// confirmado antes de entrar.
  Future<Utilizador?> criarConta({
    required String nome,
    required String email,
    required String senha,
    required Cidade cidade,
  });
  Future<Utilizador> entrar({required String email, required String senha});

  /// Envia um email com o link para criar uma senha nova.
  Future<void> pedirNovaSenha(String email);

  /// Volta a enviar o email de confirmação de uma conta criada que ainda
  /// não foi confirmada.
  Future<void> reenviarConfirmacao(String email);

  /// Avisa quando a pessoa entrou pelo link de "senha nova": a app tem de
  /// lhe pedir a senha nova antes de a deixar continuar.
  Stream<void> get pedidosNovaSenha;

  /// Muda a senha de quem tem sessão (depois do link de recuperação).
  Future<void> definirNovaSenha(String senha);
  Future<Utilizador> guardarNome({
    required Utilizador utilizador,
    required String nome,
  });
  Future<Utilizador> guardarTipo({
    required Utilizador utilizador,
    required TipoUtilizador tipo,
  });
  Future<void> terminarSessao();
}

class RepositorioAutenticacaoSimulado implements RepositorioAutenticacao {
  static const Duration _atraso = Duration(milliseconds: 900);
  static const ContaDeTeste _contaCliente = (
    rotulo: 'Cliente',
    email: 'teste@allwithus.co.mz',
    senha: '12345678',
  );
  static const ContaDeTeste _contaMaster = (
    rotulo: 'Admin master',
    email: 'admin@allwithus.co.mz',
    senha: '12345678',
  );

  Utilizador? _sessao;
  final Map<String, ({String senha, Utilizador utilizador})> _contas =
      <String, ({String senha, Utilizador utilizador})>{
        _contaCliente.email: (
          senha: _contaCliente.senha,
          utilizador: Utilizador(
            id: 'utilizador-${_contaCliente.email}',
            telefone: '',
            email: _contaCliente.email,
            nome: 'Conta de Teste',
            cidade: Cidade.vilankulos,
            tipo: TipoUtilizador.passageiro,
          ),
        ),
        _contaMaster.email: (
          senha: _contaMaster.senha,
          utilizador: Utilizador(
            id: 'utilizador-${_contaMaster.email}',
            telefone: '',
            email: _contaMaster.email,
            nome: 'Admin Master',
            cidade: Cidade.vilankulos,
            tipo: TipoUtilizador.passageiro,
            administracao: PapelAdministracao.master,
          ),
        ),
      };

  @override
  List<ContaDeTeste> get contasDeTeste => const <ContaDeTeste>[
    _contaCliente,
    _contaMaster,
  ];

  @override
  Future<Utilizador?> criarConta({
    required String nome,
    required String email,
    required String senha,
    required Cidade cidade,
  }) async {
    await Future<void>.delayed(_atraso);
    final String chave = email.trim().toLowerCase();
    if (_contas.containsKey(chave)) {
      throw const ExcecaoAutenticacao(
        'Já existe uma conta com este email. Entra com a tua senha.',
      );
    }
    final Utilizador utilizador = Utilizador(
      id: 'utilizador-$chave',
      telefone: '',
      email: chave,
      nome: nome,
      cidade: cidade,
      tipo: TipoUtilizador.passageiro,
    );
    _contas[chave] = (senha: senha, utilizador: utilizador);
    _sessao = utilizador;
    return utilizador;
  }

  @override
  Future<Utilizador?> sessaoAtual() async {
    await Future<void>.delayed(_atraso);
    return _sessao;
  }

  @override
  Future<Utilizador> entrar({
    required String email,
    required String senha,
  }) async {
    await Future<void>.delayed(_atraso);
    final ({String senha, Utilizador utilizador})? conta =
        _contas[email.trim().toLowerCase()];
    if (conta == null || conta.senha != senha) {
      throw const ExcecaoAutenticacao(
        'Email ou senha incorretos. Confirma e tenta de novo.',
      );
    }
    _sessao = conta.utilizador;
    return conta.utilizador;
  }

  @override
  Future<void> pedirNovaSenha(String email) async {
    await Future<void>.delayed(_atraso);
  }

  @override
  Future<void> reenviarConfirmacao(String email) async {
    await Future<void>.delayed(_atraso);
  }

  @override
  Stream<void> get pedidosNovaSenha => const Stream<void>.empty();

  @override
  Future<void> definirNovaSenha(String senha) async {
    await Future<void>.delayed(_atraso);
    final Utilizador? sessao = _sessao;
    final String? email = sessao?.email;
    if (sessao == null || email == null) {
      throw const ExcecaoAutenticacao('A tua sessão terminou. Entra de novo.');
    }
    _contas[email] = (senha: senha, utilizador: sessao);
  }

  @override
  Future<Utilizador> guardarNome({
    required Utilizador utilizador,
    required String nome,
  }) async {
    await Future<void>.delayed(_atraso);
    final Utilizador atualizado = utilizador.copiarCom(nome: nome);
    _sessao = atualizado;
    return atualizado;
  }

  @override
  Future<Utilizador> guardarTipo({
    required Utilizador utilizador,
    required TipoUtilizador tipo,
  }) async {
    await Future<void>.delayed(_atraso);
    final Utilizador atualizado = utilizador.copiarCom(tipo: tipo);
    _sessao = atualizado;
    return atualizado;
  }

  @override
  Future<void> terminarSessao() async {
    await Future<void>.delayed(_atraso);
    _sessao = null;
  }
}

class RepositorioAutenticacaoSupabase implements RepositorioAutenticacao {
  RepositorioAutenticacaoSupabase({required this._cliente});

  static const Map<TipoUtilizador, String> _papelServidor =
      <TipoUtilizador, String>{
        TipoUtilizador.passageiro: 'passageiro',
        TipoUtilizador.motoqueiro: 'motorista',
      };

  final SupabaseClient _cliente;

  static const Duration _limiteEspera = Duration(seconds: 30);

  @override
  List<ContaDeTeste> get contasDeTeste => const <ContaDeTeste>[];

  @override
  Future<Utilizador?> sessaoAtual() {
    return _protegido(() async {
      final User? utilizador = _cliente.auth.currentUser;
      if (utilizador == null) {
        return null;
      }
      return _carregar(utilizador);
    }, porOmissao: 'Não foi possível recuperar a tua sessão. Tenta de novo.');
  }

  @override
  Future<Utilizador?> criarConta({
    required String nome,
    required String email,
    required String senha,
    required Cidade cidade,
  }) {
    return _protegido(() async {
      final AuthResponse resposta = await _cliente.auth.signUp(
        email: email.trim().toLowerCase(),
        password: senha,
        // O servidor copia o nome e a cidade para o perfil ao criar a conta
        // (migração 000013), mesmo que a pessoa só entre dias depois.
        data: <String, Object?>{'nome': nome, 'cidade': cidade.codigo},
        emailRedirectTo: _enderecoRetorno,
      );
      final User? utilizador = resposta.user;
      // Com a confirmação de email ligada, o Supabase não diz que o email
      // já tem conta (para não revelar quem está registado): devolve um
      // utilizador sem identidades e não envia nada.
      if (utilizador != null &&
          resposta.session == null &&
          (utilizador.identities?.isEmpty ?? false)) {
        throw const ExcecaoAutenticacao(
          'Já existe uma conta com este email. Entra, ou toca em "Esqueceste '
          'a senha?" para criar uma senha nova.',
        );
      }
      if (resposta.session == null || utilizador == null) {
        return null;
      }
      await _cliente
          .from('perfis')
          .update(<String, Object?>{
            'nome': nome,
            'papel': _papelServidor[TipoUtilizador.passageiro],
          })
          .eq('id', utilizador.id);
      return _carregar(utilizador);
    }, porOmissao: 'Não foi possível criar a conta. Tenta de novo.');
  }

  @override
  Future<Utilizador> entrar({required String email, required String senha}) {
    return _protegido(() async {
      final AuthResponse resposta;
      try {
        resposta = await _cliente.auth.signInWithPassword(
          email: email.trim().toLowerCase(),
          password: senha,
        );
      } on AuthException catch (erro) {
        if (erro.code == 'email_not_confirmed') {
          throw const ExcecaoEmailPorConfirmar(
            'Ainda não confirmaste o email. Abre o email que te enviámos, ou '
            'toca em "Reenviar email".',
          );
        }
        rethrow;
      }
      final User? utilizador = resposta.user;
      if (utilizador == null) {
        throw const ExcecaoAutenticacao(
          'Não foi possível entrar. Tenta de novo.',
        );
      }
      return _carregar(utilizador);
    }, porOmissao: 'Não foi possível entrar. Tenta de novo.');
  }

  @override
  Future<void> pedirNovaSenha(String email) {
    return _protegido(
      () => _cliente.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
        redirectTo: _enderecoRetorno,
      ),
      porOmissao: 'Não foi possível enviar o email. Tenta de novo.',
    );
  }

  @override
  Future<void> reenviarConfirmacao(String email) {
    return _protegido(
      () => _cliente.auth.resend(
        type: OtpType.signup,
        email: email.trim().toLowerCase(),
        emailRedirectTo: _enderecoRetorno,
      ),
      porOmissao: 'Não foi possível reenviar o email. Tenta de novo.',
    );
  }

  @override
  Stream<void> get pedidosNovaSenha => _cliente.auth.onAuthStateChange
      .where((AuthState e) => e.event == AuthChangeEvent.passwordRecovery)
      .map((AuthState _) {});

  @override
  Future<void> definirNovaSenha(String senha) {
    return _protegido(
      () => _cliente.auth.updateUser(UserAttributes(password: senha)),
      porOmissao: 'Não foi possível guardar a senha nova. Tenta de novo.',
    );
  }

  /// Para onde voltam os links dos emails (confirmar conta, senha nova). No
  /// browser, a própria app, onde quer que esteja publicada (incluindo
  /// `/app/`); no telemóvel ainda não há link próprio, por isso fica o
  /// "Site URL" do projeto.
  static String? get _enderecoRetorno {
    if (!kIsWeb) {
      return null;
    }
    return '${Uri.base.origin}${Uri.base.path}';
  }

  @override
  Future<Utilizador> guardarNome({
    required Utilizador utilizador,
    required String nome,
  }) {
    return _protegido(() async {
      await _cliente
          .from('perfis')
          .update(<String, Object?>{'nome': nome})
          .eq('id', utilizador.id);
      return utilizador.copiarCom(nome: nome);
    }, porOmissao: 'Não foi possível guardar o nome. Tenta de novo.');
  }

  @override
  Future<Utilizador> guardarTipo({
    required Utilizador utilizador,
    required TipoUtilizador tipo,
  }) {
    return _protegido(() async {
      await _cliente
          .from('perfis')
          .update(<String, Object?>{'papel': _papelServidor[tipo]})
          .eq('id', utilizador.id);
      return utilizador.copiarCom(tipo: tipo);
    }, porOmissao: 'Não foi possível guardar a tua escolha. Tenta de novo.');
  }

  @override
  Future<void> terminarSessao() {
    return _protegido(
      () => _cliente.auth.signOut(),
      porOmissao: 'Não foi possível terminar a sessão. Tenta de novo.',
    );
  }

  Future<Utilizador> _carregar(User utilizador) async {
    final Map<String, dynamic>? perfil = await _cliente
        .from('perfis')
        .select('nome, url_foto, papel')
        .eq('id', utilizador.id)
        .maybeSingle();
    return Utilizador(
      id: utilizador.id,
      telefone: telefoneLocal(utilizador.phone),
      tipo: _papelServidor.entries
          .where(
            (MapEntry<TipoUtilizador, String> e) => e.value == perfil?['papel'],
          )
          .firstOrNull
          ?.key,
      // Quem confirmou o email antes de entrar ainda não tem o nome no perfil.
      nome:
          perfil?['nome'] as String? ??
          utilizador.userMetadata?['nome'] as String?,
      urlFoto: perfil?['url_foto'] as String?,
      email: utilizador.email,
      cidade: Cidade.deCodigo(utilizador.userMetadata?['cidade']),
      administracao: await _papelAdministracao(),
    );
  }

  /// Sem a migração 000009 aplicada a função não existe: a pessoa entra na
  /// mesma, só sem painel de administração.
  Future<PapelAdministracao?> _papelAdministracao() async {
    try {
      final Object? papel = await _cliente.rpc<Object?>(
        'meu_papel_administracao',
      );
      return switch (papel) {
        'master' => PapelAdministracao.master,
        'admin' => PapelAdministracao.administrador,
        _ => null,
      };
    } catch (erro) {
      debugPrint('meu_papel_administracao: $erro');
      return null;
    }
  }

  Future<T> _protegido<T>(
    Future<T> Function() acao, {
    required String porOmissao,
  }) async {
    try {
      // Com rede fraca um pedido pode ficar pendurado: ao fim deste tempo a
      // pessoa recebe a mensagem de ligação e pode tentar de novo.
      return await acao().timeout(_limiteEspera);
    } on ExcecaoAutenticacao {
      rethrow;
    } catch (erro) {
      // A mensagem traduzida esconde o erro original; em desenvolvimento,
      // fica no registo para se perceber o que o servidor respondeu.
      debugPrint('RepositorioAutenticacaoSupabase: $erro');
      throw ExcecaoAutenticacao(
        traduzirErroSupabase(erro, porOmissao: porOmissao),
      );
    }
  }
}

final Provider<RepositorioAutenticacao> repositorioAutenticacaoProvider =
    Provider<RepositorioAutenticacao>((Ref ref) {
      if (ConfiguracaoSupabase.configurado) {
        return RepositorioAutenticacaoSupabase(
          cliente: ref.watch(clienteSupabaseProvider),
        );
      }
      return RepositorioAutenticacaoSimulado();
    });
