// test/unitarias/comun/fuentes_test.dart — Poppins para el texto, como la
// web (#398): solo 4 pesos declarados como assets (sin google_fonts, sin
// descargas al abrir la app), Playfair SemiBold declarado y las dos licencias
// OFL en la pantalla de licencias.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/licencias.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';

const _pesos = [
  ('Regular', 400),
  ('Medium', 500),
  ('SemiBold', 600),
  ('Bold', 700),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('pubspec.yaml', () {
    final pubspec =
        File('pubspec.yaml').readAsStringSync().replaceAll('\r\n', '\n');

    test('Poppins: los 4 pesos, cada uno con su weight', () {
      for (final (archivo, peso) in _pesos) {
        expect(
          pubspec,
          contains('- asset: assets/fonts/Poppins-$archivo.ttf\n'
              '          weight: $peso\n'),
        );
      }
      expect(RegExp(r'Poppins-\w+\.ttf').allMatches(pubspec), hasLength(4));
    });

    test('Playfair SemiBold con weight 600', () {
      expect(
        pubspec,
        contains('- asset: assets/fonts/PlayfairDisplay-SemiBold.ttf\n'
            '          weight: 600\n'),
      );
    });

    test('sin el paquete google_fonts', () {
      expect(pubspec, isNot(contains('google_fonts')));
    });
  });

  test('cada archivo de Poppins pesa menos de 170 KB', () {
    for (final (archivo, _) in _pesos) {
      expect(File('assets/fonts/Poppins-$archivo.ttf').lengthSync(),
          lessThan(170 * 1024),
          reason: archivo);
    }
  });

  test('el tema escribe en Poppins y titula en Playfair', () {
    final tema = AppTheme.lightTheme;
    for (final estilo in [
      tema.textTheme.bodyMedium,
      tema.textTheme.bodySmall,
      tema.textTheme.titleMedium,
      tema.textTheme.labelLarge,
      tema.textTheme.labelMedium,
    ]) {
      expect(estilo!.fontFamily, 'Poppins');
    }
    expect(tema.textTheme.headlineSmall!.fontFamily, 'Playfair Display');
    expect(
      tema.elevatedButtonTheme.style!.textStyle!.resolve({})!.fontFamily,
      'Poppins',
    );
    expect(
      tema.outlinedButtonTheme.style!.textStyle!.resolve({})!.fontFamily,
      'Poppins',
    );
  });

  test('las licencias OFL de Poppins y de Playfair salen en la pantalla de '
      'licencias', () async {
    registrarLicenciasDeFuentes();
    final entradas = <LicenseEntry>[];
    await LicenseRegistry.licenses
        .handleError((Object _) {})
        .forEach(entradas.add);

    for (final fuente in ['Poppins', 'Playfair Display']) {
      final deLaFuente =
          entradas.where((e) => e.packages.contains(fuente)).toList();
      expect(deLaFuente, hasLength(1), reason: fuente);
      final texto = deLaFuente.single.paragraphs.map((p) => p.text).join(' ');
      expect(texto, contains('SIL Open Font License'), reason: fuente);
    }
  });
}
