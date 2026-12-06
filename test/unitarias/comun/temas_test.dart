// test/unitarias/comun/temas_test.dart — paletas de la app (#397): «Pier
// Clásico» es espejo exacto de la web, y el verde de las superficies con
// texto blanco da 4.5:1 o más con cada tema del catálogo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';

void main() {
  group('contraste (fórmula de WCAG 2.x)', () {
    test('blanco con negro da 21:1 y el blanco consigo mismo, 1:1', () {
      expect(contraste(Colors.white, Colors.black), closeTo(21, 0.01));
      expect(contraste(Colors.white, Colors.white), closeTo(1, 0.001));
    });

    test('da lo mismo en cualquier orden', () {
      const verde = Color(0xFF16A34A);
      expect(contraste(verde, Colors.white), contraste(Colors.white, verde));
    });

    test('los verdes de Primavera y Verano no llegan a 4.5:1 con blanco', () {
      expect(contraste(const Color(0xFF16A34A), Colors.white),
          closeTo(3.30, 0.01));
      expect(contraste(const Color(0xFF0D9488), Colors.white),
          closeTo(3.74, 0.01));
    });
  });

  group('verde de las superficies con texto blanco', () {
    final temas = [temaNormal, ...catalogoTemas];

    for (final tema in temas) {
      test('${tema.nombre}: da 4.5:1 o más con el blanco', () {
        expect(
          contraste(tema.colores.verdeRelleno, Colors.white),
          greaterThanOrEqualTo(contrasteMinimoTexto),
        );
      });
    }

    test('solo Primavera y Verano cambian a su verdeOscuro', () {
      expect(
        [
          for (final t in temas)
            if (t.colores.verdeRelleno != t.colores.verde) t.id,
        ],
        ['primavera', 'verano'],
      );
      expect(temaPorId('primavera')!.colores.verdeRelleno,
          const Color(0xFF15803D));
      expect(
          temaPorId('verano')!.colores.verdeRelleno, const Color(0xFF0F766E));
    });
  });

  group('«Pier Clásico»', () {
    test('tiene los 8 colores de la web (src/temas/catalogo.ts)', () {
      final c = temaNormal.colores;
      expect(c.verde, const Color(0xFF6B7C3E));
      expect(c.verdeOscuro, const Color(0xFF556332));
      expect(c.verdeClaro, const Color(0xFF8A9B5E));
      expect(c.dorado, const Color(0xFFD4A574));
      expect(c.doradoOscuro, const Color(0xFFB8894F));
      expect(c.doradoClaro, const Color(0xFFE8C9A0));
      expect(c.arena, const Color(0xFFF5F1ED));
      expect(c.arenaOscuro, const Color(0xFFE8E0D5));
    });
  });
}
