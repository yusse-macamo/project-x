import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    registarAcoesTelefone(engineBridge.pluginRegistry)
  }

  /// Canal `mz.rota/telefone`: abrir o marcador e a folha de partilha. Devolve
  /// `false` quando não consegue, e a app copia o texto em alternativa.
  private func registarAcoesTelefone(_ registo: FlutterPluginRegistry) {
    guard let registador = registo.registrar(forPlugin: "AcoesTelefone") else { return }
    let canal = FlutterMethodChannel(
      name: "mz.rota/telefone", binaryMessenger: registador.messenger())
    canal.setMethodCallHandler { chamada, resultado in
      let argumentos = chamada.arguments as? [String: Any]
      switch chamada.method {
      case "ligar":
        let numero = (argumentos?["numero"] as? String ?? "")
          .filter { $0.isNumber || $0 == "+" }
        guard let url = URL(string: "tel:\(numero)") else {
          resultado(false)
          return
        }
        UIApplication.shared.open(url) { abriu in resultado(abriu) }
      case "partilhar":
        let janela = UIApplication.shared.connectedScenes
          .compactMap { $0 as? UIWindowScene }
          .flatMap { $0.windows }
          .first { $0.isKeyWindow }
        guard let texto = argumentos?["texto"] as? String,
          let raiz = janela?.rootViewController
        else {
          resultado(false)
          return
        }
        let folha = UIActivityViewController(
          activityItems: [texto], applicationActivities: nil)
        folha.popoverPresentationController?.sourceView = raiz.view
        raiz.present(folha, animated: true)
        resultado(true)
      default:
        resultado(FlutterMethodNotImplemented)
      }
    }
  }
}
