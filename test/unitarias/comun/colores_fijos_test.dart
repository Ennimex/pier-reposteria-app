// test/unitarias/comun/colores_fijos_test.dart — los tres rellenos fijos de
// la app que llevan texto blanco (#400): la terracota de error, el rojo de
// las insignias y el azul de «En camino». Se oscurecieron lo justo para que
// el blanco dé 4.5:1; los colores de las paletas de temporada no cambian.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';

void main() {
  const blanco = Color(0xFFFFFFFF);
  final rellenos = {
    'terracota de error': AppColors.error,
    'rojo de las insignias': AppColors.rojoInsignia,
    'azul de «En camino»': AppColors.estadoEnCamino,
  };

  for (final MapEntry(key: nombre, value: relleno) in rellenos.entries) {
    group(nombre, () {
      test('el texto blanco da 4.5:1, y no más oscuro de lo necesario', () {
        final c = contraste(blanco, relleno);
        expect(c, greaterThanOrEqualTo(contrasteMinimoTexto));
        expect(c, lessThan(4.6), reason: 'se oscureció lo justo');
      });

      test('su texto es blanco', () {
        expect(AppColors.textoSobreRelleno(relleno), blanco);
      });
    });
  }

  test('los avisos de error y los botones de peligro llevan texto blanco', () {
    expect(AppColors.textoSobreError, blanco);
    expect(AppColors.estadoFallida, AppColors.error);
  });

  test('ninguna insignia usa el rojo 500 de Material (3.68 con el blanco)', () {
    final conElRojoViejo = <String>[];
    for (final archivo in Directory('lib').listSync(recursive: true)) {
      if (archivo is! File || !archivo.path.endsWith('.dart')) continue;
      final renglones = archivo.readAsLinesSync();
      for (var i = 0; i < renglones.length; i++) {
        if (renglones[i].contains('Colors.red.shade500')) {
          conElRojoViejo.add('${archivo.path}:${i + 1}');
        }
      }
    }
    expect(
      conElRojoViejo,
      isEmpty,
      reason: 'Usa AppColors.rojoInsignia, que da 4.5:1 con el blanco.',
    );
  });
}
