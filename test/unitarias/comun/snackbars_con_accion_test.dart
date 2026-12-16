// test/unitarias/comun/snackbars_con_accion_test.dart — desde Flutter 3.38
// un SnackBar con acción no se cierra solo (`persist` vale true si trae
// botón). «Inicia sesión para reportar.» se quedó pegado en pantalla aun con
// la sesión ya iniciada (#407) y se cambió por un diálogo. Esta prueba exige
// que cada archivo de lib/ que arma un SnackBarAction decida `persist` a
// propósito: si debe cerrarse solo, `persist: false`; si debe quedarse, que
// lo diga.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cada SnackBar con acción decide si se cierra solo (persist)', () {
    final sinDecidir = <String>[];
    final conAccion = <String>[];
    for (final archivo in Directory('lib').listSync(recursive: true)) {
      if (archivo is! File || !archivo.path.endsWith('.dart')) continue;
      final codigo = archivo.readAsStringSync();
      if (!codigo.contains('SnackBarAction(')) continue;
      conAccion.add(archivo.path);
      if (!codigo.contains('persist:')) sinDecidir.add(archivo.path);
    }

    expect(
      sinDecidir,
      isEmpty,
      reason:
          'Estos archivos arman un SnackBarAction sin decidir persist: desde '
          'Flutter 3.38 se quedarían en pantalla hasta que los cierren. '
          'Pon persist: false (y una duración) o usa un diálogo.',
    );
    // El del repartidor («Reintentar») sigue ahí: si se va, revisar esta
    // prueba para que no pase sin revisar nada.
    expect(conAccion, isNotEmpty);
  });
}
