// lib/data/services/configuracion_ios.dart
//
// Lo que la app necesita saber del Info.plist de iOS antes de usar un plugin.
// Hoy, una sola cosa: si ya está el cliente OAuth de Google para iOS
// (GIDClientID), porque sin él el SDK de Google cierra la app al tocar
// «Continuar con Google» (docs/APP_STORE.md). Lo responde el canal
// «mx.com.pierreposteria/ios» de ios/Runner/AppDelegate.swift. En Android y en
// web no hay nada que leer: siempre está listo.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Contrato; en pruebas, el doble de test/fakes/fake_configuracion_ios.dart.
// ignore: one_member_abstracts
abstract class ConfiguracionIos {
  /// true si en esta plataforma se puede abrir el inicio con Google.
  Future<bool> googleListo();
}

/// Lee el Info.plist por el canal nativo; fuera de iOS no pregunta nada.
class ConfiguracionIosNativa implements ConfiguracionIos {
  const ConfiguracionIosNativa();

  static const canal = MethodChannel('mx.com.pierreposteria/ios');

  @override
  Future<bool> googleListo() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) return true;
    try {
      final id = await canal.invokeMethod<String>('googleClientId');
      return id != null && id.trim().isNotEmpty;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
