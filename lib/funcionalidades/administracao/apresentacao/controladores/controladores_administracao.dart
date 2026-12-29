import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/administracao/dados/repositorio_administracao.dart';
import 'package:project_x/funcionalidades/administracao/dominio/administracao.dart';
import 'package:project_x/nucleo/utilitarios/validadores.dart';

class ControladorCadastrosPendentes
    extends AutoDisposeAsyncNotifier<List<CadastroPendente>> {
  @override
  Future<List<CadastroPendente>> build() {
    return ref.watch(repositorioAdministracaoProvider).cadastrosPendentes();
  }

  Future<void> recarregar() async {
    state = const AsyncLoading<List<CadastroPendente>>();
    state = await AsyncValue.guard(
      () => ref.read(repositorioAdministracaoProvider).cadastrosPendentes(),
    );
  }

  /// Devolve a mensagem de erro, ou `null` se correu bem. Rejeitar exige um
  /// motivo, que o motorista vê para saber o que corrigir.
  Future<String?> decidir({
    required String id,
    required bool aprovar,
    String? motivo,
  }) async {
    final String? motivoLimpo = motivo?.trim();
    if (!aprovar && (motivoLimpo == null || motivoLimpo.isEmpty)) {
      return 'Escreve o motivo da rejeição para o motorista saber o que '
          'corrigir.';
    }
    try {
      await ref
          .read(repositorioAdministracaoProvider)
          .decidirCadastro(id: id, aprovar: aprovar, motivo: motivoLimpo);
    } on ExcecaoAdministracao catch (e) {
      return e.mensagem;
    }
    final List<CadastroPendente>? atuais = state.valueOrNull;
    if (atuais != null) {
      state = AsyncData<List<CadastroPendente>>(
        atuais.where((CadastroPendente c) => c.id != id).toList(),
      );
    }
    return null;
  }
}

final AutoDisposeAsyncNotifierProvider<
  ControladorCadastrosPendentes,
  List<CadastroPendente>
>
controladorCadastrosPendentesProvider =
    AutoDisposeAsyncNotifierProvider<
      ControladorCadastrosPendentes,
      List<CadastroPendente>
    >(ControladorCadastrosPendentes.new);

class ControladorAdministradores
    extends AutoDisposeAsyncNotifier<List<Administrador>> {
  @override
  Future<List<Administrador>> build() {
    return ref.watch(repositorioAdministracaoProvider).administradores();
  }

  Future<void> recarregar() async {
    state = const AsyncLoading<List<Administrador>>();
    state = await AsyncValue.guard(
      () => ref.read(repositorioAdministracaoProvider).administradores(),
    );
  }

  Future<String?> nomear(String email) async {
    final String? invalido = Validadores.validarEmail(email);
    if (invalido != null) {
      return invalido;
    }
    try {
      await ref
          .read(repositorioAdministracaoProvider)
          .nomearAdministrador(email);
    } on ExcecaoAdministracao catch (e) {
      return e.mensagem;
    }
    await recarregar();
    return null;
  }

  Future<String?> retirar(Administrador administrador) async {
    if (administrador.master) {
      return 'O master não pode ser retirado.';
    }
    try {
      await ref
          .read(repositorioAdministracaoProvider)
          .retirarAdministrador(administrador.id);
    } on ExcecaoAdministracao catch (e) {
      return e.mensagem;
    }
    await recarregar();
    return null;
  }
}

final AutoDisposeAsyncNotifierProvider<
  ControladorAdministradores,
  List<Administrador>
>
controladorAdministradoresProvider =
    AutoDisposeAsyncNotifierProvider<
      ControladorAdministradores,
      List<Administrador>
    >(ControladorAdministradores.new);
