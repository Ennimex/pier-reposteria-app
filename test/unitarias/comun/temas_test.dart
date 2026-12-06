// test/unitarias/comun/temas_test.dart — paletas de la app (#397): «Pier
// Clásico» es espejo exacto de la web.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';

void main() {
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
