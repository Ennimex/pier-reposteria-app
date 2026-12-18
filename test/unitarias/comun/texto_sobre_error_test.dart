// test/unitarias/comun/texto_sobre_error_test.dart — los avisos de error y
// los botones de peligro van sobre la terracota de AppColors.error, que se
// oscureció lo justo para que el blanco dé 4.5:1; su texto lleva
// AppColors.textoSobreError (#400), así sigue legible si la terracota
// vuelve a cambiar. Esta prueba revisa lib/ completo: cada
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
          'Texto fijo sobre AppColors.error: ponle '
          'AppColors.textoSobreError.',
    );
  });

  // Los avisos que reciben su relleno (un parámetro `color`, o verde si
  // salió bien y terracota si no) dejaban el texto blanco del tema: sobre la
  // terracota de antes daba 3.95 y sobre el dorado oscuro, menos de 3. Solo
  // el verde de relleno y la terracota de error están hechos para el blanco.
  test('cada aviso con relleno propio pide el texto de ese relleno', () {
    final sinArreglar = <String>[];
    final aviso = RegExp(r'(?<!show)SnackBar\(');
    final relleno = RegExp(r'backgroundColor:\s*([^,\n]+)');
    for (final archivo in Directory('lib').listSync(recursive: true)) {
      if (archivo is! File || !archivo.path.endsWith('.dart')) continue;
      final codigo = archivo.readAsStringSync();
      for (final m in aviso.allMatches(codigo)) {
        // Solo lo que va dentro de los paréntesis de este SnackBar(...)
        var abiertos = 1;
        var fin = m.end;
        while (fin < codigo.length && abiertos > 0) {
          if (codigo[fin] == '(') abiertos++;
          if (codigo[fin] == ')') abiertos--;
          fin++;
        }
        final cuerpo = codigo.substring(m.end, fin);
        final fondo = relleno.firstMatch(cuerpo)?.group(1)?.trim();
        if (fondo == null || fondo == 'AppColors.pierVerdeRelleno') continue;
        if (cuerpo.contains('textoSobre')) continue;
        final renglon = '\n'.allMatches(codigo.substring(0, m.start)).length + 1;
        sinArreglar.add('${archivo.path}:$renglon ($fondo)');
      }
    }

    expect(
      sinArreglar,
      isEmpty,
      reason:
          'Aviso con relleno propio y texto blanco del tema: ponle '
          'AppColors.textoSobreRelleno(<su relleno>) al texto.',
    );
  });
}
