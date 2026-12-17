// test/unitarias/comun/texto_sobre_error_test.dart — los avisos de error y
// los botones de peligro van sobre la terracota de AppColors.error, que no
// cambia. El blanco da 3.95:1 sobre ella: su texto lleva
// AppColors.textoSobreError (#400). Esta prueba revisa lib/ completo: cada
// `backgroundColor: AppColors.error` de un aviso o de un botón con texto
// tiene que llevar ese color en su texto. Un IconButton (solo ícono) no
// cuenta: a un ícono WCAG le pide 3:1 y el blanco lo cumple.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';

void main() {
  test('el texto sobre la terracota de error da 4.5:1', () {
    expect(
      contraste(AppColors.textoSobreError, AppColors.error),
      greaterThanOrEqualTo(contrasteMinimoTexto),
    );
  });

  test('cada aviso o botón sobre AppColors.error lleva textoSobreError', () {
    final sinArreglar = <String>[];
    for (final archivo in Directory('lib').listSync(recursive: true)) {
      if (archivo is! File || !archivo.path.endsWith('.dart')) continue;
      final renglones = archivo.readAsLinesSync();
      for (var i = 0; i < renglones.length; i++) {
        if (!renglones[i].contains('backgroundColor: AppColors.error')) {
          continue;
        }
        // El texto del aviso va en el renglón de su content, justo arriba;
        // el del botón, en el mismo styleFrom
        final cerca = renglones
            .sublist(i < 3 ? 0 : i - 3, i + 1 < renglones.length ? i + 2 : i + 1)
            .join('\n');
        if (cerca.contains('textoSobreError') ||
            cerca.contains('textoSobreRelleno(') ||
            renglones[i].contains('IconButton.styleFrom')) {
          continue;
        }
        sinArreglar.add('${archivo.path}:${i + 1}');
      }
    }

    expect(
      sinArreglar,
      isEmpty,
      reason:
          'Texto blanco sobre AppColors.error (3.95:1): ponle '
          'AppColors.textoSobreError.',
    );
  });
}
