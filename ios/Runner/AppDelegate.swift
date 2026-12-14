import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Canal «mx.com.pierreposteria/ios» (lib/data/services/configuracion_ios.dart):
    // la app pregunta si Info.plist ya trae el cliente OAuth de Google para
    // iOS (GIDClientID) antes de abrir «Continuar con Google», porque sin él
    // el SDK de Google cierra la app (docs/APP_STORE.md).
    if let controlador = window?.rootViewController as? FlutterViewController {
      let canal = FlutterMethodChannel(
        name: "mx.com.pierreposteria/ios",
        binaryMessenger: controlador.binaryMessenger
      )
      canal.setMethodCallHandler { (llamada: FlutterMethodCall, respuesta: @escaping FlutterResult) in
        switch llamada.method {
        case "googleClientId":
          respuesta(Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String)
        default:
          respuesta(FlutterMethodNotImplemented)
        }
      }
    }
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
