import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:project_x/funcionalidades/administracao/dominio/administracao.dart';
import 'package:project_x/nucleo/configuracao/configuracao_supabase.dart';
import 'package:project_x/nucleo/supabase/cliente_supabase.dart';

/// Ações do painel. Cada uma é verificada no servidor: a app só esconde o que
/// a pessoa não pode fazer, não é ela que impede.
abstract interface class RepositorioAdministracao {
  Future<List<CadastroPendente>> cadastrosPendentes();
  Future<void> decidirCadastro({
    required String id,
    required bool aprovar,
    String? motivo,
  });
  Future<List<Administrador>> administradores();
  Future<void> nomearAdministrador(String email);
  Future<void> retirarAdministrador(String id);
}

class RepositorioAdministracaoSimulado implements RepositorioAdministracao {
  static const Duration _atraso = Duration(milliseconds: 600);

  /// Só esta conta "existe" para ser nomeada, como no servidor, onde a
  /// pessoa tem de ter criado conta antes.
  static const String _contaExistente = 'teste@allwithus.co.mz';

  final List<CadastroPendente> _pendentes = <CadastroPendente>[
    CadastroPendente(
      id: 'motorista-1',
      nome: 'Abílio Nhantumbo',
      tipoVeiculo: 'mota',
      email: 'abilio@exemplo.com',
      telefone: '841234567',
      matricula: 'AJK 482 MP',
      cor: 'Vermelha',
      submetidoEm: DateTime(2026, 12, 26, 9, 40),
      fotos: const <String, String?>{
        'foto_motorista': null,
        'veiculo_frente': null,
        'veiculo_traseira': null,
      },
    ),
    CadastroPendente(
      id: 'motorista-2',
      nome: 'Celeste Mabunda',
      tipoVeiculo: 'carro',
      email: 'celeste@exemplo.com',
      telefone: '875550123',
      matricula: 'ADF 210 IB',
      marca: 'Toyota',
      modelo: 'Corolla',
      cor: 'Branca',
      submetidoEm: DateTime(2026, 12, 27, 8, 5),
      fotos: const <String, String?>{
        'foto_motorista': null,
        'veiculo_frente': null,
        'veiculo_traseira': null,
        'carta_conducao': null,
      },
    ),
  ];

  final List<Administrador> _administradores = <Administrador>[
    const Administrador(
      id: 'utilizador-admin@allwithus.co.mz',
      master: true,
      nome: 'Admin Master',
      email: 'admin@allwithus.co.mz',
    ),
  ];

  @override
  Future<List<CadastroPendente>> cadastrosPendentes() async {
    await Future<void>.delayed(_atraso);
    return List<CadastroPendente>.unmodifiable(_pendentes);
  }

  @override
  Future<void> decidirCadastro({
    required String id,
    required bool aprovar,
    String? motivo,
  }) async {
    await Future<void>.delayed(_atraso);
    _pendentes.removeWhere((CadastroPendente c) => c.id == id);
  }

  @override
  Future<List<Administrador>> administradores() async {
    await Future<void>.delayed(_atraso);
    return List<Administrador>.unmodifiable(_administradores);
  }

  @override
  Future<void> nomearAdministrador(String email) async {
    await Future<void>.delayed(_atraso);
    final String chave = email.trim().toLowerCase();
    if (_administradores.any((Administrador a) => a.email == chave)) {
      return;
    }
    if (chave != _contaExistente) {
      throw const ExcecaoAdministracao(
        'Não existe nenhuma conta com esse email. A pessoa tem de criar conta '
        'primeiro.',
      );
    }
    _administradores.add(
      Administrador(
        id: 'utilizador-$chave',
        master: false,
        nome: 'Conta de Teste',
        email: chave,
      ),
    );
  }

  @override
  Future<void> retirarAdministrador(String id) async {
    await Future<void>.delayed(_atraso);
    _administradores.removeWhere((Administrador a) => a.id == id && !a.master);
  }
}

class RepositorioAdministracaoSupabase implements RepositorioAdministracao {
  RepositorioAdministracaoSupabase({required this._cliente});

  static const Duration _validadeFotos = Duration(hours: 1);

  final SupabaseClient _cliente;

  @override
  Future<List<CadastroPendente>> cadastrosPendentes() {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'cadastros_pendentes',
      );
      final List<CadastroPendente> resultado = <CadastroPendente>[];
      for (final dynamic linha in linhas) {
        final Map<String, dynamic> dados = linha as Map<String, dynamic>;
        final Map<String, dynamic> documentos =
            (dados['documentos'] as Map<String, dynamic>?) ??
            <String, dynamic>{};
        resultado.add(
          CadastroPendente(
            id: dados['id'] as String,
            nome: (dados['nome_completo'] as String?) ?? 'Sem nome',
            tipoVeiculo: dados['tipo_veiculo'] as String,
            email: dados['email'] as String?,
            telefone: telefoneLocal(dados['telefone'] as String?),
            matricula: dados['matricula'] as String?,
            marca: dados['marca'] as String?,
            modelo: dados['modelo'] as String?,
            cor: dados['cor'] as String?,
            submetidoEm: DateTime.tryParse(
              (dados['submetido_em'] as String?) ?? '',
            )?.toLocal(),
            fotos: await _urlsDasFotos(documentos),
          ),
        );
      }
      return resultado;
    }, porOmissao: 'Não foi possível carregar os cadastros. Tenta de novo.');
  }

  Future<Map<String, String?>> _urlsDasFotos(
    Map<String, dynamic> documentos,
  ) async {
    if (documentos.isEmpty) {
      return <String, String?>{};
    }
    final Map<String, String> caminhoParaTipo = <String, String>{
      for (final MapEntry<String, dynamic> d in documentos.entries)
        d.value as String: d.key,
    };
    final List<SignedUrlResult> resultados = await _cliente.storage
        .from('documentos')
        .createSignedUrlsResult(
          caminhoParaTipo.keys.toList(),
          _validadeFotos.inSeconds,
        );
    // Um ficheiro em falta no Storage fica sem URL (o ecrã mostra o aviso).
    final Map<String, String?> fotos = <String, String?>{
      for (final String tipo in documentos.keys) tipo: null,
    };
    for (final SignedUrlResult resultado in resultados) {
      final String? tipo = caminhoParaTipo[resultado.path];
      if (tipo != null && resultado is SignedUrlSuccess) {
        fotos[tipo] = resultado.signedUrl;
      }
    }
    return fotos;
  }

  @override
  Future<void> decidirCadastro({
    required String id,
    required bool aprovar,
    String? motivo,
  }) {
    return _protegido(
      () => _cliente.rpc<void>(
        'decidir_cadastro',
        params: <String, Object?>{
          'motorista': id,
          'aprovar': aprovar,
          'motivo': motivo,
        },
      ),
      porOmissao: 'Não foi possível guardar a decisão. Tenta de novo.',
    );
  }

  @override
  Future<List<Administrador>> administradores() {
    return _protegido(() async {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'listar_administradores',
      );
      return <Administrador>[
        for (final dynamic linha in linhas)
          Administrador(
            id: (linha as Map<String, dynamic>)['utilizador_id'] as String,
            master: linha['master'] as bool,
            nome: linha['nome'] as String?,
            email: linha['email'] as String?,
          ),
      ];
    }, porOmissao: 'Não foi possível carregar os administradores.');
  }

  @override
  Future<void> nomearAdministrador(String email) {
    return _protegido(
      () => _cliente.rpc<Object?>(
        'nomear_administrador',
        params: <String, Object?>{'email_alvo': email.trim()},
      ),
      porOmissao: 'Não foi possível nomear o administrador. Tenta de novo.',
    );
  }

  @override
  Future<void> retirarAdministrador(String id) {
    return _protegido(
      () => _cliente.rpc<void>(
        'retirar_administrador',
        params: <String, Object?>{'alvo': id},
      ),
      porOmissao: 'Não foi possível retirar o administrador. Tenta de novo.',
    );
  }

  Future<T> _protegido<T>(
    Future<T> Function() acao, {
    required String porOmissao,
  }) async {
    try {
      return await acao();
    } catch (erro) {
      throw ExcecaoAdministracao(
        traduzirErroSupabase(erro, porOmissao: porOmissao),
      );
    }
  }
}

final Provider<RepositorioAdministracao> repositorioAdministracaoProvider =
    Provider<RepositorioAdministracao>((Ref ref) {
      if (ConfiguracaoSupabase.configurado) {
        return RepositorioAdministracaoSupabase(
          cliente: ref.watch(clienteSupabaseProvider),
        );
      }
      return RepositorioAdministracaoSimulado();
    });
