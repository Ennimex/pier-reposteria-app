// test/unitarias/ios/testflight_test.dart — lo que la salida a iPhone por
// TestFlight necesita sostener en el proyecto de iOS, y que no tiene código
// Dart que probar (docs/APP_STORE.md):
//   · el ícono es el de Pier (el mismo diseño de Android y de la ficha de
//     Play), con el de 1024 sin transparencia, y la pantalla de inicio lleva
//     la marca sobre el verde olivo;
//   · Info.plist trae los textos de permiso, ITSAppUsesNonExemptEncryption en
//     false, el cliente web de Google (el mismo de Android) y el esquema de
//     regreso de Stripe; el cliente de iOS de Google tiene un solo lugar;
//   · el proyecto es solo iPhone, con iOS 13.0 en Xcode y en el Podfile, y
//     lleva el manifiesto de privacidad;
//   · ios.yml corre en macos-26 con la misma versión de Flutter que los demás
//     flujos, y solo sube a TestFlight con un tag, la aprobación de
//     «produccion» y la llave de API (nunca contraseñas de Apple).
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/data/services/configuracion_ios.dart';
import 'package:pier_reposteria/data/services/pasarela_stripe.dart';

const _runner = 'ios/Runner';
const _tipoRgb = 2;

/// Se usa también al armar los grupos, fuera de una prueba: por eso avisa con
/// una excepción y no con expect.
String _leer(String ruta) {
  final archivo = File(ruta);
  if (!archivo.existsSync()) throw StateError('falta $ruta');
  return archivo.readAsStringSync().replaceAll('\r\n', '\n');
}

/// El texto sin los comentarios XML: lo que iOS lee de verdad.
String _sinComentarios(String xml) =>
    xml.replaceAll(RegExp('<!--.*?-->', dotAll: true), '');

/// Ancho, alto y tipo de color de un PNG según su encabezado IHDR (bytes
/// 16-23 y 25), como en test/unitarias/android/icono_app_test.dart.
({int ancho, int alto, int tipoColor}) _encabezadoPng(String ruta) {
  final archivo = File(ruta);
  expect(archivo.existsSync(), isTrue, reason: 'falta $ruta');
  final bytes = archivo.readAsBytesSync();
  expect(bytes.length, greaterThan(25), reason: '$ruta está incompleto');
  expect(
    bytes.sublist(0, 8),
    [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
    reason: '$ruta no es un PNG',
  );
  final datos = ByteData.sublistView(bytes);
  return (
    ancho: datos.getUint32(16),
    alto: datos.getUint32(20),
    tipoColor: bytes[25],
  );
}

void main() {
  group('íconos y pantalla de inicio', () {
    test('cada ícono de AppIcon.appiconset existe, mide lo que dice y es RGB',
        () {
      const carpeta = '$_runner/Assets.xcassets/AppIcon.appiconset';
      final contenido = _leer('$carpeta/Contents.json');
      final entradas = RegExp(
        r'"size"\s*:\s*"([\d.]+)x[\d.]+",\s*"idiom"\s*:\s*"[\w-]+",\s*'
        r'"filename"\s*:\s*"([^"]+)",\s*"scale"\s*:\s*"(\d)x"',
      ).allMatches(contenido).toList();

      expect(entradas, isNotEmpty);
      for (final entrada in entradas) {
        final lado =
            (double.parse(entrada.group(1)!) * int.parse(entrada.group(3)!))
                .round();
        final png = _encabezadoPng('$carpeta/${entrada.group(2)}');
        expect(png.ancho, lado, reason: entrada.group(2));
        expect(png.alto, lado, reason: entrada.group(2));
        expect(png.tipoColor, _tipoRgb,
            reason: '${entrada.group(2)} no debe llevar alfa');
      }
      expect(entradas.map((e) => e.group(2)),
          contains('Icon-App-1024x1024@1x.png'));
    });

    test('la pantalla de inicio lleva la marca a 150 pt sobre el verde olivo',
        () {
      const carpeta = '$_runner/Assets.xcassets/LaunchImage.imageset';
      for (final (escala, nombre) in [
        (1, 'LaunchImage.png'),
        (2, 'LaunchImage@2x.png'),
        (3, 'LaunchImage@3x.png'),
      ]) {
        final png = _encabezadoPng('$carpeta/$nombre');
        expect(png.ancho, 150 * escala, reason: nombre);
        expect(png.alto, 124 * escala, reason: nombre);
        expect(png.tipoColor, _tipoRgb, reason: nombre);
      }

      final storyboard = _leer('$_runner/Base.lproj/LaunchScreen.storyboard');
      // #6B7C3E = (107, 124, 62) / 255.
      expect(storyboard, contains('red="0.41960784313725491"'));
      expect(storyboard, contains('green="0.48627450980392156"'));
      expect(storyboard, contains('blue="0.24313725490196078"'));
      expect(storyboard,
          contains('<image name="LaunchImage" width="150" height="124"/>'));
    });
  });

  group('Info.plist', () {
    final plist = _leer('$_runner/Info.plist');
    final activo = _sinComentarios(plist);

    test('explica en español la cámara, la galería y la ubicación en uso', () {
      for (final llave in [
        'NSCameraUsageDescription',
        'NSPhotoLibraryUsageDescription',
        'NSMicrophoneUsageDescription',
        'NSLocationWhenInUseUsageDescription',
      ]) {
        final texto = RegExp('<key>$llave</key>\\s*<string>([^<]+)</string>')
            .firstMatch(activo);
        expect(texto, isNotNull, reason: 'falta $llave');
        expect(texto!.group(1), contains('Pier Repostería'), reason: llave);
      }
      expect(activo, contains('solo cuando tocas «Usar mi ubicación actual»'));
      expect(activo, isNot(contains('NSLocationAlwaysAndWhenInUseUsageDescription')));
      expect(activo, isNot(contains('NSLocationAlwaysUsageDescription')));
    });

    test('solo HTTPS: ITSAppUsesNonExemptEncryption en false', () {
      expect(
        activo,
        contains(RegExp(r'<key>ITSAppUsesNonExemptEncryption</key>\s*<false/>')),
      );
    });

    test('solo iPhone: sin orientaciones de iPad', () {
      expect(activo, isNot(contains('~ipad')));
    });

    test('GIDServerClientID es el cliente web de Android', () {
      final strings = _leer('android/app/src/main/res/values/strings.xml');
      final web = RegExp(
        '<string name="default_web_client_id">([^<]+)</string>',
      ).firstMatch(strings)!.group(1);

      expect(
        activo,
        contains('<key>GIDServerClientID</key>\n\t<string>$web</string>'),
      );
    });

    test('el cliente de iOS de Google tiene un solo lugar, con su esquema', () {
      final id = RegExp(r'<key>GIDClientID</key>\s*<string>([^<]+)</string>')
          .firstMatch(activo);
      if (id == null) {
        // Todavía no existe: las dos marcas de dónde pegarlo, juntas.
        expect(plist, contains('PEGAR 1 de 2'));
        expect(plist, contains('PEGAR 2 de 2'));
        expect(activo, isNot(contains('com.googleusercontent.apps.')));
      } else {
        // Ya está: su esquema invertido, derivado del ID, también activo.
        final cuenta = id.group(1)!.replaceAll('.apps.googleusercontent.com', '');
        expect(
          activo,
          contains('<string>com.googleusercontent.apps.$cuenta</string>'),
        );
      }
    });

    test('el esquema de regreso de Stripe es el de PasarelaStripe', () {
      expect(
        activo,
        contains('<string>${PasarelaStripe.esquemaDeRegresoIos}</string>'),
      );
      expect(activo, contains('<key>CFBundleURLTypes</key>'));
    });
  });

  group('proyecto de Xcode', () {
    final proyecto = _leer('ios/Runner.xcodeproj/project.pbxproj');

    // Seis configuraciones: Debug, Release y Profile, y sus copias -prod.
    test('solo iPhone (TARGETED_DEVICE_FAMILY = 1) en las seis configuraciones',
        () {
      expect('TARGETED_DEVICE_FAMILY = 1;'.allMatches(proyecto), hasLength(6));
      expect(proyecto, isNot(contains('TARGETED_DEVICE_FAMILY = "1,2"')));
    });

    test('iOS 13.0 en Xcode y en el Podfile, lo que piden los plugins', () {
      expect(
        'IPHONEOS_DEPLOYMENT_TARGET = 13.0;'.allMatches(proyecto),
        hasLength(6),
      );
      final podfile = _leer('ios/Podfile');
      expect(podfile, contains("platform :ios, '13.0'"));
      expect(podfile, contains('BYPASS_PERMISSION_LOCATION_ALWAYS=1'));
      expect(podfile, contains('flutter_install_all_ios_pods'));
    });

    test('el manifiesto de privacidad existe, va en Resources y no rastrea',
        () {
      final manifiesto = _leer('$_runner/PrivacyInfo.xcprivacy');
      expect(
        manifiesto,
        contains(RegExp(r'<key>NSPrivacyTracking</key>\s*<false/>')),
      );
      for (final dato in [
        'Name',
        'EmailAddress',
        'PhoneNumber',
        'PhysicalAddress',
        'PreciseLocation',
        'PurchaseHistory',
        'PhotosorVideos',
        'CrashData',
      ]) {
        expect(manifiesto, contains('NSPrivacyCollectedDataType$dato</string>'),
            reason: dato);
      }
      expect(proyecto, contains('PrivacyInfo.xcprivacy in Resources'));
      expect(proyecto, contains('path = PrivacyInfo.xcprivacy;'));
    });

    test('el esquema prod (default-flavor del pubspec) y sus configuraciones',
        () {
      expect(_leer('pubspec.yaml'), contains('default-flavor: prod'));
      final esquema = _leer(
        'ios/Runner.xcodeproj/xcshareddata/xcschemes/prod.xcscheme',
      );
      final podfile = _leer('ios/Podfile');
      for (final nombre in ['Debug', 'Release', 'Profile']) {
        expect(esquema, contains('buildConfiguration = "$nombre-prod"'));
        expect(proyecto, contains('name = "$nombre-prod";'), reason: nombre);
        expect(podfile, contains("'$nombre-prod' => "), reason: nombre);
      }
      expect(esquema, isNot(contains('buildConfiguration = "Release"')));
    });

    test('AppDelegate expone GIDClientID por el canal de ConfiguracionIos', () {
      final delegado = _leer('$_runner/AppDelegate.swift');
      expect(delegado, contains('"${ConfiguracionIosNativa.canal.name}"'));
      expect(delegado, contains('"googleClientId"'));
      expect(delegado, contains('forInfoDictionaryKey: "GIDClientID"'));
    });
  });

  group('ios.yml', () {
    final flujo = _leer('.github/workflows/ios.yml');
    final inicioDispositivo = flujo.indexOf('\n  dispositivo:');
    final inicioTestflight = flujo.indexOf('\n  testflight:');
    final simulador =
        flujo.substring(flujo.indexOf('\n  simulador:'), inicioDispositivo);
    final compilar = flujo.substring(inicioDispositivo, inicioTestflight);
    final testflight = flujo.substring(inicioTestflight);

    test('corre a mano y con los tags v*, en macos-26', () {
      expect(flujo, contains("tags: ['v*']"));
      expect(flujo, contains('workflow_dispatch:'));
      expect('runs-on: macos-26'.allMatches(flujo), hasLength(3));
    });

    test('simulador: solo a mano; instala, abre, recorre y graba', () {
      expect(simulador, contains("if: github.event_name == 'workflow_dispatch'"));
      expect(simulador, contains('xcrun simctl boot'));
      expect(simulador, contains('recordVideo'));
      expect(simulador, contains('--driver=test_driver/capturas_driver.dart'));
      expect(simulador, contains('--target=integration_test/capturas_ios_test.dart'));
      expect(simulador, contains('name: capturas-simulador-iphone'));
      expect(simulador, contains('xcrun simctl shutdown'));
      expect(File('test_driver/capturas_driver.dart').existsSync(), isTrue);
      expect(File('integration_test/capturas_ios_test.dart').existsSync(), isTrue);
    });

    test('los tres trabajos usan CocoaPods, no Swift Package Manager', () {
      expect(
        'flutter config --no-enable-swift-package-manager'.allMatches(flujo),
        hasLength(3),
      );
    });

    test('usa la misma versión de Flutter que los demás flujos', () {
      final version = RegExp(r"FLUTTER_VERSION: '([\d.]+)'");
      expect(
        version.firstMatch(flujo)!.group(1),
        version.firstMatch(_leer('.github/workflows/release.yml'))!.group(1),
      );
    });

    test('dispositivo: release sin firmar, .ipa sin firma y si hay secretos',
        () {
      expect(compilar, contains('flutter build ios --release --no-codesign'));
      expect(compilar, contains('pier-reposteria-sin-firma.ipa'));
      expect(compilar, contains('name: ipa-sin-firmar'));
      expect(compilar, contains('hay_secretos'));
      expect(RegExp('^    if:', multiLine: true).hasMatch(compilar), isFalse);
    });

    test('testflight: solo con tag, tras compilar, con aprobación y secretos',
        () {
      expect(testflight, contains('needs: dispositivo'));
      expect(testflight, contains("github.ref_type == 'tag'"));
      expect(testflight,
          contains("needs.dispositivo.outputs.hay_secretos == 'true'"));
      expect(testflight, contains('name: produccion'));
      expect(testflight, contains('dart run tool/resumen_pruebas.dart version'));
    });

    test('testflight firma y sube con la llave de API, sin contraseñas', () {
      expect(testflight, contains('app-store-connect fetch-signing-files'));
      expect(testflight, contains('--type IOS_APP_STORE'));
      expect(testflight, contains('xcode-project use-profiles'));
      expect(testflight, contains('--build-number='));
      expect(testflight, contains('app-store-connect publish'));
      for (final secreto in [
        'APP_STORE_CONNECT_ISSUER_ID',
        'APP_STORE_CONNECT_KEY_IDENTIFIER',
        'APP_STORE_CONNECT_PRIVATE_KEY',
        'CERTIFICATE_PRIVATE_KEY',
      ]) {
        expect(testflight, contains('secrets.$secreto'), reason: secreto);
      }
      expect(flujo, isNot(contains('APP_SPECIFIC_PASSWORD')));
      expect(flujo, isNot(contains('--password')));
      expect(flujo, isNot(contains('--apple-id')));
    });
  });

  test('docs/APP_STORE.md explica los secretos y los pasos', () {
    final guia = _leer('docs/APP_STORE.md');
    for (final secreto in [
      'APP_STORE_CONNECT_ISSUER_ID',
      'APP_STORE_CONNECT_KEY_IDENTIFIER',
      'APP_STORE_CONNECT_PRIVATE_KEY',
      'CERTIFICATE_PRIVATE_KEY',
    ]) {
      expect(guia, contains(secreto), reason: secreto);
    }
    expect(guia, contains('mx.com.pierreposteria'));
    expect(guia, contains('GIDClientID'));
    expect(guia, contains('Sign in with Apple'));
  });
}
