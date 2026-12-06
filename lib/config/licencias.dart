// lib/config/licencias.dart
//
// Las licencias OFL de las fuentes incluidas (#398), para que salgan en la
// pantalla de licencias junto a las de los paquetes.
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Fuente y su archivo en assets/licencias/.
const List<(String, String)> licenciasDeFuentes = [
  ('Poppins', 'OFL-Poppins.txt'),
  ('Playfair Display', 'OFL-PlayfairDisplay.txt'),
];

/// Agrega al LicenseRegistry la licencia de cada fuente; se lee del
/// bundle hasta que alguien abre la pantalla de licencias.
void registrarLicenciasDeFuentes() {
  LicenseRegistry.addLicense(() async* {
    for (final (fuente, archivo) in licenciasDeFuentes) {
      yield LicenseEntryWithLineBreaks(
        [fuente],
        await rootBundle.loadString('assets/licencias/$archivo'),
      );
    }
  });
}
