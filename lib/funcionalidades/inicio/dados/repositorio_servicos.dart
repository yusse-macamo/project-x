import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:project_x/funcionalidades/autenticacao/dominio/cidade.dart';
import 'package:project_x/funcionalidades/inicio/dominio/excecao_servicos.dart';
import 'package:project_x/funcionalidades/inicio/dominio/servico.dart';
import 'package:project_x/nucleo/configuracao/configuracao_supabase.dart';
import 'package:project_x/nucleo/supabase/cliente_supabase.dart';

abstract interface class RepositorioServicos {
  Future<List<ServicoNaCidade>> listar();

  /// Só administradores; o servidor recusa os outros.
  Future<void> alterar(ServicoNaCidade servico);
}

class RepositorioServicosSimulado implements RepositorioServicos {
  static const Duration _atraso = Duration(milliseconds: 500);

  List<ServicoNaCidade> _catalogo = List<ServicoNaCidade>.of(
    ServicoNaCidade.predefinidos,
  );

  @override
  Future<List<ServicoNaCidade>> listar() async {
    await Future<void>.delayed(_atraso);
    return List<ServicoNaCidade>.unmodifiable(_catalogo);
  }

  @override
  Future<void> alterar(ServicoNaCidade servico) async {
    await Future<void>.delayed(_atraso);
    _catalogo = <ServicoNaCidade>[
      for (final ServicoNaCidade atual in _catalogo)
        if (atual.cidade == servico.cidade && atual.servico == servico.servico)
          servico
        else
          atual,
    ];
  }
}

class RepositorioServicosSupabase implements RepositorioServicos {
  RepositorioServicosSupabase({required this._cliente});

  final SupabaseClient _cliente;

  @override
  Future<List<ServicoNaCidade>> listar() async {
    try {
      final List<Map<String, dynamic>> linhas = await _cliente
          .from('servicos_cidade')
          .select('cidade, servico, visivel, disponivel, ordem');
      return <ServicoNaCidade>[
        for (final Map<String, dynamic> linha in linhas)
          if (Cidade.deCodigo(linha['cidade']) case final Cidade cidade)
            if (Servico.deCodigo(linha['servico']) case final Servico servico)
              ServicoNaCidade(
                cidade: cidade,
                servico: servico,
                visivel: linha['visivel'] as bool,
                disponivel: linha['disponivel'] as bool,
                ordem: (linha['ordem'] as num).toInt(),
              ),
      ];
    } on PostgrestException catch (erro) {
      // Sem a migração 000009 a tabela não existe: a app continua com os
      // serviços de origem, em vez de ficar sem grelha.
      if (erro.code == 'PGRST205' || erro.code == '42P01') {
        debugPrint('servicos_cidade em falta: $erro');
        return ServicoNaCidade.predefinidos;
      }
      throw ExcecaoServicos(
        traduzirErroSupabase(
          erro,
          porOmissao: 'Não foi possível carregar os serviços. Tenta de novo.',
        ),
      );
    } catch (erro) {
      throw ExcecaoServicos(
        traduzirErroSupabase(
          erro,
          porOmissao: 'Não foi possível carregar os serviços. Tenta de novo.',
        ),
      );
    }
  }

  @override
  Future<void> alterar(ServicoNaCidade servico) async {
    try {
      final List<Map<String, dynamic>> alteradas = await _cliente
          .from('servicos_cidade')
          .update(<String, Object?>{
            'visivel': servico.visivel,
            'disponivel': servico.disponivel,
          })
          .eq('cidade', servico.cidade.codigo)
          .eq('servico', servico.servico.codigo)
          .select('servico');
      // A regra do servidor não dá erro a quem não é admin: só não altera.
      if (alteradas.isEmpty) {
        throw const ExcecaoServicos('Não tens permissão para fazer isto.');
      }
    } on ExcecaoServicos {
      rethrow;
    } catch (erro) {
      throw ExcecaoServicos(
        traduzirErroSupabase(
          erro,
          porOmissao: 'Não foi possível guardar a alteração. Tenta de novo.',
        ),
      );
    }
  }
}

final Provider<RepositorioServicos> repositorioServicosProvider =
    Provider<RepositorioServicos>((Ref ref) {
      if (ConfiguracaoSupabase.configurado) {
        return RepositorioServicosSupabase(
          cliente: ref.watch(clienteSupabaseProvider),
        );
      }
      return RepositorioServicosSimulado();
    });

/// Catálogo partilhado pela grelha do Início e pelo painel de administração:
/// uma alteração do admin aparece logo na grelha.
class ControladorCatalogoServicos extends AsyncNotifier<List<ServicoNaCidade>> {
  @override
  Future<List<ServicoNaCidade>> build() {
    return ref.watch(repositorioServicosProvider).listar();
  }

  Future<void> recarregar() async {
    state = const AsyncLoading<List<ServicoNaCidade>>();
    state = await AsyncValue.guard(
      () => ref.read(repositorioServicosProvider).listar(),
    );
  }

  /// Mostra a alteração logo e desfaz se o servidor recusar. Devolve a
  /// mensagem de erro, ou `null` se correu bem.
  Future<String?> alterar(ServicoNaCidade novo) async {
    final List<ServicoNaCidade>? anterior = state.valueOrNull;
    if (anterior == null) {
      return null;
    }
    state = AsyncData<List<ServicoNaCidade>>(<ServicoNaCidade>[
      for (final ServicoNaCidade s in anterior)
        if (s.cidade == novo.cidade && s.servico == novo.servico) novo else s,
    ]);
    try {
      await ref.read(repositorioServicosProvider).alterar(novo);
      return null;
    } on ExcecaoServicos catch (e) {
      state = AsyncData<List<ServicoNaCidade>>(anterior);
      return e.mensagem;
    }
  }
}

final AsyncNotifierProvider<ControladorCatalogoServicos, List<ServicoNaCidade>>
catalogoServicosProvider =
    AsyncNotifierProvider<ControladorCatalogoServicos, List<ServicoNaCidade>>(
      ControladorCatalogoServicos.new,
    );
