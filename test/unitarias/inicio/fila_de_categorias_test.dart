// test/unitarias/inicio/fila_de_categorias_test.dart — cuánto mide cada
// categoría en las filas que se recorren de lado (Inicio y Favoritos): si
// caben todas, se reparten el ancho; si no, caben las que alcancen enteras y
// la siguiente se asoma a la mitad en la orilla. El mínimo crece con la letra
// de los nombres.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/ui/core/ui/fila_de_categorias.dart';

/// Lo que se ve de la categoría [indice] en una fila de [disponible] que
/// empieza en [orilla], sin recorrerla.
double _visible(double disponible, double ancho, int indice,
    {double orilla = 16, double separacion = 12}) {
  final inicio = orilla + indice * (ancho + separacion);
  return (disponible - inicio).clamp(0, ancho);
}

/// Con la orilla y la separación de la fila del Inicio (16 y 12).
double _delInicio(double disponible, double minimo, int cuantas) =>
    anchoDeCategoria(
      disponible: disponible,
      minimo: minimo,
      cuantas: cuantas,
      orilla: 16,
      separacion: 12,
    );

void main() {
  group('anchoDeCategoria', () {
    test('si caben todas, se reparten el ancho entre las orillas', () {
      final ancho = _delInicio(411, 76, 2);
      expect(ancho, 183.5);
      expect(16 + 2 * ancho + 12 + 16, 411);
    });

    test('si no caben, la de la orilla se asoma a la mitad', () {
      // 5 categorías a 360 dp: 3 enteras y la cuarta a la mitad.
      final ancho = _delInicio(360, 76, 5);
      expect(ancho, closeTo(88, 1e-9));
      expect(_visible(360, ancho, 2), ancho);
      expect(_visible(360, ancho, 3), closeTo(ancho / 2, 1e-9));
      expect(_visible(360, ancho, 4), 0);
    });

    test('nunca mide menos que el mínimo', () {
      for (final disponible in [320.0, 360.0, 411.0, 600.0]) {
        for (final minimo in [76.0, 98.8, 152.0]) {
          expect(_delInicio(disponible, minimo, 5),
              greaterThanOrEqualTo(minimo),
              reason: '$disponible dp, mínimo $minimo');
        }
      }
    });

    test('respeta la orilla y la separación que se le pasan', () {
      // La de Favoritos: 4 categorías con 20 a cada lado.
      final ancho = anchoDeCategoria(
          disponible: 360, minimo: 84, cuantas: 4, orilla: 20, separacion: 12);
      expect(_visible(360, ancho, 3, orilla: 20), closeTo(ancho / 2, 1e-9));
      final juntas = anchoDeCategoria(
          disponible: 360, minimo: 60, cuantas: 4, orilla: 20, separacion: 4);
      expect(20 + 4 * juntas + 3 * 4 + 20, closeTo(360, 1e-9));
      // Con otra separación, la de la orilla también se asoma a la mitad.
      final otra = anchoDeCategoria(
          disponible: 360, minimo: 84, cuantas: 4, orilla: 20, separacion: 8);
      expect(_visible(360, otra, 3, orilla: 20, separacion: 8),
          closeTo(otra / 2, 1e-9));
    });

    test('sin categorías, sin ancho o sin espacio ni para una, el mínimo', () {
      expect(_delInicio(360, 76, 0), 76);
      expect(_delInicio(double.infinity, 76, 5), 76);
      expect(_delInicio(100, 152, 5), 152);
    });
  });

  group('anchoMinimoDeCategoria', () {
    test('crece con la letra de los nombres', () {
      expect(
          anchoMinimoDeCategoria(TextScaler.noScaling,
              alCien: 76, tamanoNombre: 10),
          76);
      expect(
          anchoMinimoDeCategoria(const TextScaler.linear(2),
              alCien: 76, tamanoNombre: 10),
          152);
    });

    test('con la escala no lineal se mide con el tamaño de los nombres', () {
      // Cada tamaño crece distinto y ninguno como el factor nominal: solo da
      // estos valores si mide con el tamaño que se le pasa.
      const letra = _NoLineal();
      expect(
          anchoMinimoDeCategoria(letra, alCien: 84, tamanoNombre: 11), 168);
      expect(anchoMinimoDeCategoria(letra, alCien: 76, tamanoNombre: 10),
          closeTo(159.6, 1e-9));
    });
  });
}

/// Escala no lineal de prueba: 10 pt crece ×2.1, 11 pt ×2 y 14 pt ×1.79, y
/// el factor nominal es 1.5. La de Android 14 no sirve aquí: hasta 12 pt
/// crece igual que el factor nominal.
class _NoLineal extends TextScaler {
  const _NoLineal();

  @override
  double scale(double fontSize) => fontSize + 11;

  @override
  double get textScaleFactor => 1.5;
}
