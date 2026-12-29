import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:project_x/funcionalidades/gateway_sms/dominio/sms_pendente.dart';

/// Envio de SMS pelo SIM do telemóvel. A implementação real só existe no
/// flavor `gateway` (android/app/src/gateway), o único com `SEND_SMS`.
abstract interface class EnviadorSms {
  /// Enviar SMS, ler os cartões SIM e (Android 13+) mostrar notificações.
  Future<bool> temPermissao();
  Future<bool> pedirPermissao();

  Future<List<CartaoSim>> listarSims();

  /// `null` = o SIM predefinido do telemóvel para SMS.
  Future<int?> simEscolhido();
  Future<void> escolherSim(int? id);

  /// Só termina depois de o Android confirmar o envio. Falha com
  /// [ExcecaoEnvioSms].
  Future<void> enviar({required String telefone, required String mensagem});

  /// Serviço em primeiro plano que mantém o gateway a correr com a app
  /// fechada.
  Future<void> iniciarServico();
  Future<void> pararServico();
  Future<bool> servicoAtivo();

  Future<bool> bateriaSemRestricoes();
  Future<void> pedirBateriaSemRestricoes();
}

class EnviadorSmsAndroid implements EnviadorSms {
  static const MethodChannel _canal = MethodChannel('mz.rota/gateway_sms');

  @override
  Future<bool> temPermissao() async =>
      await _canal.invokeMethod<bool>('temPermissao') ?? false;

  @override
  Future<bool> pedirPermissao() async =>
      await _canal.invokeMethod<bool>('pedirPermissao') ?? false;

  @override
  Future<List<CartaoSim>> listarSims() async {
    final List<Object?> lista =
        await _canal.invokeListMethod<Object?>('listarSims') ?? <Object?>[];
    return lista
        .cast<Map<Object?, Object?>>()
        .map(
          (Map<Object?, Object?> sim) => CartaoSim(
            id: sim['id']! as int,
            ranhura: sim['ranhura']! as int,
            operadora: sim['operadora'] as String?,
            numero: sim['numero'] as String?,
          ),
        )
        .toList()
      ..sort((CartaoSim a, CartaoSim b) => a.ranhura.compareTo(b.ranhura));
  }

  @override
  Future<int?> simEscolhido() => _canal.invokeMethod<int>('simEscolhido');

  @override
  Future<void> escolherSim(int? id) =>
      _canal.invokeMethod<void>('escolherSim', <String, int?>{'id': id});

  @override
  Future<void> enviar({
    required String telefone,
    required String mensagem,
  }) async {
    try {
      await _canal.invokeMethod<void>('enviar', <String, String>{
        'telefone': telefone,
        'mensagem': mensagem,
      });
    } on PlatformException catch (e) {
      throw ExcecaoEnvioSms(e.code);
    } on MissingPluginException {
      throw const ExcecaoEnvioSms('sem_permissao');
    }
  }

  @override
  Future<void> iniciarServico() => _canal.invokeMethod<void>('iniciarServico');

  @override
  Future<void> pararServico() => _canal.invokeMethod<void>('pararServico');

  @override
  Future<bool> servicoAtivo() async =>
      await _canal.invokeMethod<bool>('servicoAtivo') ?? false;

  @override
  Future<bool> bateriaSemRestricoes() async =>
      await _canal.invokeMethod<bool>('bateriaSemRestricoes') ?? false;

  @override
  Future<void> pedirBateriaSemRestricoes() =>
      _canal.invokeMethod<void>('pedirBateriaSemRestricoes');
}

final Provider<EnviadorSms> enviadorSmsProvider = Provider<EnviadorSms>(
  (Ref ref) => EnviadorSmsAndroid(),
);
