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
