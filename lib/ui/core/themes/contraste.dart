// lib/ui/core/themes/contraste.dart
//
// Contraste entre dos colores con la fórmula de WCAG 2.x (#397).
import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// Lo mínimo que pide WCAG AA para texto de tamaño normal.
const double contrasteMinimoTexto = 4.5;

/// Contraste de WCAG 2.x entre [a] y [b], de 1 (iguales) a 21 (blanco y
/// negro). No depende del orden.
double contraste(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// [color] oscurecido lo justo (de 2 en 2 % de luminosidad) para dar
/// [minimo] o más con [fondo], como el texto de un chip sobre su tinte.
Color oscurecerHasta(
  Color color,
  Color fondo, {
  double minimo = contrasteMinimoTexto,
}) {
  var hsl = HSLColor.fromColor(color);
  var resultado = color;
  while (contraste(resultado, fondo) < minimo && hsl.lightness > 0) {
    hsl = hsl.withLightness(math.max(0, hsl.lightness - 0.02));
    resultado = hsl.toColor();
  }
  return resultado;
}

/// El texto sobre un relleno de color que no cambia (el dorado de la
/// temporada, la terracota de los avisos de error, #400): blanco si da
/// [minimo] o más; si no, el texto oscuro de la app (#222222) y, si
/// tampoco, negro. Si ninguno llega, el que más se acerque.
Color textoLegibleSobre(Color relleno, {double minimo = contrasteMinimoTexto}) {
  const opciones = [Color(0xFFFFFFFF), Color(0xFF222222), Color(0xFF000000)];
  for (final opcion in opciones) {
    if (contraste(opcion, relleno) >= minimo) return opcion;
  }
  return opciones.reduce(
    (a, b) => contraste(a, relleno) >= contraste(b, relleno) ? a : b,
  );
}

/// El texto tenue (dirección, horario) sobre un relleno que no cambia: el
/// color de [textoLegibleSobre] con [alfa] o, si así no da [minimo], con la
/// opacidad que haga falta, de 5 en 5 % (#400).
Color tenueLegibleSobre(
  Color relleno, {
  double alfa = 0.85,
  double minimo = contrasteMinimoTexto,
}) {
  final base = textoLegibleSobre(relleno, minimo: minimo);
  for (var a = alfa; a < 1; a += 0.05) {
    final tenue = base.withValues(alpha: a);
    if (contraste(Color.alphaBlend(tenue, relleno), relleno) >= minimo) {
      return tenue;
    }
  }
  return base;
}
