// lib/ui/core/ui/cargando_alta.dart
//
// Lo que muestra un botón de agregar al carrito mientras el alta va en
// camino al servidor (#395): no acepta otro toque, porque dos POST se
// sumarían en el backend.
import 'package:flutter/material.dart';

/// Indicador de carga del tamaño de un ícono.
class CargandoAlta extends StatelessWidget {
  const CargandoAlta({this.tamano = 18, this.color = Colors.white, super.key});

  final double tamano;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: tamano,
        height: tamano,
        child: CircularProgressIndicator(strokeWidth: 2, color: color),
      );
}
