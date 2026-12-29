import 'package:flutter/services.dart';

/// Abrir o marcador e a folha de partilha do sistema (canal nativo
/// `mz.rota/telefone`, em `android/app/src/passageiro` e `ios/Runner`).
/// Devolvem `false` quando não há suporte (browser, outro flavor) ou falham.
abstract final class AcoesTelefone {
  static const MethodChannel _canal = MethodChannel('mz.rota/telefone');

  static Future<bool> ligar(String numero) =>
      _chamar('ligar', <String, String>{'numero': numero});

  static Future<bool> partilhar(String texto) =>
      _chamar('partilhar', <String, String>{'texto': texto});

  static Future<bool> _chamar(String metodo, Map<String, String> args) async {
    try {
      return await _canal.invokeMethod<bool>(metodo, args) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
