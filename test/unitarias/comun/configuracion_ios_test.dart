// test/unitarias/comun/configuracion_ios_test.dart — ConfiguracionIosNativa
// lee por el canal «mx.com.pierreposteria/ios» si Info.plist ya trae el
// cliente OAuth de Google (GIDClientID); fuera de iOS no pregunta nada
// (docs/APP_STORE.md).
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/data/services/configuracion_ios.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final mensajero =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final llamadas = <MethodCall>[];

  /// Lo que responde el AppDelegate; null = sin GIDClientID.
  void nativo(Object? respuesta) {
    mensajero.setMockMethodCallHandler(ConfiguracionIosNativa.canal,
        (llamada) async {
      llamadas.add(llamada);
      if (respuesta is PlatformException) throw respuesta;
      return respuesta;
    });
  }

  setUp(llamadas.clear);

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    mensajero.setMockMethodCallHandler(ConfiguracionIosNativa.canal, null);
  });

  test('el canal y el método son los de ios/Runner/AppDelegate.swift', () {
    expect(ConfiguracionIosNativa.canal.name, 'mx.com.pierreposteria/ios');
  });

  test('en Android está listo sin preguntarle al canal', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    nativo('no-debe-llegar');

    expect(await const ConfiguracionIosNativa().googleListo(), isTrue);
    expect(llamadas, isEmpty);
  });

  test('en iOS pregunta googleClientId y con un ID está listo', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    nativo('123-abc.apps.googleusercontent.com');

    expect(await const ConfiguracionIosNativa().googleListo(), isTrue);
    expect(llamadas.single.method, 'googleClientId');
  });

  test('en iOS sin GIDClientID (null o vacío) no está listo', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    nativo(null);
    expect(await const ConfiguracionIosNativa().googleListo(), isFalse);
    nativo('   ');
    expect(await const ConfiguracionIosNativa().googleListo(), isFalse);
  });

  test('en iOS, si el canal falla o no existe, no está listo', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;

    nativo(PlatformException(code: 'falla'));
    expect(await const ConfiguracionIosNativa().googleListo(), isFalse);

    // Sin manejador, Flutter lanza MissingPluginException.
    mensajero.setMockMethodCallHandler(ConfiguracionIosNativa.canal, null);
    expect(await const ConfiguracionIosNativa().googleListo(), isFalse);
  });
}
