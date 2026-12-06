// test/regresion/version_image_picker_test.dart — #390: en Android 16
// (API 36) la foto elegida de la galería no le llegaba a la app con
// image_picker_android 0.8.13+19: con useAndroidPhotoPicker en false (el
// valor por omisión, que la app no cambia) la galería no devolvía la ruta.
// Lo corrigió la 0.8.13+22; esta prueba falla si pubspec.lock vuelve a una
// versión anterior. Afecta la foto de perfil, las evidencias de reembolso y
// de entrega y la foto de una comanda nueva.
@Tags(['regresion'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// La versión de [paquete] que fija pubspec.lock.
String _versionEnLock(String paquete) {
  final renglones = File('pubspec.lock').readAsLinesSync();
  final inicio = renglones.indexOf('  $paquete:');
  if (inicio < 0) fail('pubspec.lock no tiene $paquete');
  for (final renglon in renglones.skip(inicio + 1)) {
    if (!renglon.startsWith('    ')) break;
    final version = RegExp(r'^    version: "([^"]+)"$').firstMatch(renglon);
    if (version != null) return version.group(1)!;
  }
  fail('pubspec.lock no trae la versión de $paquete');
}

/// mayor, menor, parche y el número tras «+» (0 si no lo tiene).
List<int> _partes(String version) {
  final m = RegExp(r'^(\d+)\.(\d+)\.(\d+)(?:\+(\d+))?$').firstMatch(version);
  if (m == null) fail('versión con un formato que la prueba no conoce: $version');
  return [for (var i = 1; i <= 4; i++) int.parse(m.group(i) ?? '0')];
}

/// true si [version] es [minima] o más nueva.
bool _igualOMasNueva(String version, String minima) {
  final (v, m) = (_partes(version), _partes(minima));
  for (var i = 0; i < 4; i++) {
    if (v[i] != m[i]) return v[i] > m[i];
  }
  return true;
}

void main() {
  test('#390: image_picker_android es la 0.8.13+22 o más nueva (en Android '
      '16 la foto elegida de la galería no llegaba a la app)', () {
    final version = _versionEnLock('image_picker_android');
    expect(
      _igualOMasNueva(version, '0.8.13+22'),
      isTrue,
      reason: 'pubspec.lock resuelve image_picker_android $version',
    );
  });
}
