import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:project_x/funcionalidades/gateway_sms/dominio/sms_pendente.dart';
import 'package:project_x/nucleo/supabase/cliente_supabase.dart';

/// Fila das SMS do login (`privado.sms_pendentes`), vista pelo telemóvel
/// gateway. Só funciona com o Supabase ligado: sem servidor não há códigos
/// para enviar.
abstract interface class RepositorioFilaSms {
  bool get sessaoIniciada;
  String? get emailSessao;

  Future<void> entrar({required String email, required String palavraPasse});
  Future<void> sair();

  /// Reserva até 5 mensagens: ficam "a enviar" até [confirmar].
  Future<List<SmsPendente>> reservar();
  Future<void> confirmar(int id, {required bool sucesso, String? falha});
}

class RepositorioFilaSmsSupabase implements RepositorioFilaSms {
  RepositorioFilaSmsSupabase(this._cliente);

  final SupabaseClient _cliente;

  @override
  bool get sessaoIniciada => _cliente.auth.currentSession != null;

  @override
  String? get emailSessao => _cliente.auth.currentUser?.email;

  @override
  Future<void> entrar({
    required String email,
    required String palavraPasse,
  }) async {
    try {
      await _cliente.auth.signInWithPassword(
        email: email,
        password: palavraPasse,
      );
    } on AuthException catch (e) {
      if (e.code == 'invalid_credentials') {
        throw const ExcecaoGateway(
          'Email ou palavra-passe errados. Confirma e tenta de novo.',
        );
      }
      throw ExcecaoGateway(_traduzir(e, 'Não foi possível entrar.'));
    } catch (e) {
      throw ExcecaoGateway(_traduzir(e, 'Não foi possível entrar.'));
    }
  }

  @override
  Future<void> sair() async {
    try {
      await _cliente.auth.signOut();
    } catch (e) {
      throw ExcecaoGateway(_traduzir(e, 'Não foi possível sair da conta.'));
    }
  }

  @override
  Future<List<SmsPendente>> reservar() async {
    try {
      final List<dynamic> linhas = await _cliente.rpc<List<dynamic>>(
        'gateway_reservar_sms',
      );
      return linhas
          .cast<Map<String, dynamic>>()
          .map(
            (Map<String, dynamic> linha) => SmsPendente(
              id: (linha['id'] as num).toInt(),
              telefone: linha['telefone'] as String,
              mensagem: linha['mensagem'] as String,
            ),
          )
          .toList();
    } on PostgrestException catch (e) {
      if (e.message == 'sem_permissao') {
        throw const ExcecaoGateway(
          'Esta conta não está registada como gateway. Regista-a em '
          'privado.gateways_sms no Supabase.',
          semPermissao: true,
        );
      }
      throw ExcecaoGateway(_traduzir(e, 'Não foi possível ler a fila.'));
    } catch (e) {
      throw ExcecaoGateway(_traduzir(e, 'Não foi possível ler a fila.'));
    }
  }

  @override
  Future<void> confirmar(int id, {required bool sucesso, String? falha}) async {
    try {
      await _cliente.rpc<void>(
        'gateway_confirmar_sms',
        params: <String, Object?>{
          'sms_id': id,
          'sucesso': sucesso,
          'erro': falha,
        },
      );
    } catch (e) {
      throw ExcecaoGateway(_traduzir(e, 'Não foi possível confirmar o envio.'));
    }
  }

  String _traduzir(Object erro, String porOmissao) => traduzirErroSupabase(
    erro,
    porOmissao: '$porOmissao Confirma a internet e tenta de novo.',
  );
}

final Provider<RepositorioFilaSms> repositorioFilaSmsProvider =
    Provider<RepositorioFilaSms>(
      (Ref ref) =>
          RepositorioFilaSmsSupabase(ref.watch(clienteSupabaseProvider)),
    );
