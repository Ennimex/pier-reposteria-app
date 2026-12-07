// lib/ui/core/ui/icono_categoria.dart
//
// El ícono de una categoría según su nombre: lo usan la fila del Inicio, los
// chips del catálogo y las sugerencias de Favoritos. Los nombres los manda el
// servidor y pueden cambiar, así que se reconocen por sus palabras, sin
// importar mayúsculas ni acentos; lo que no se reconoce lleva el genérico.
import 'package:flutter/widgets.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/domain/models/consulta_catalogo.dart';

/// El de las categorías que no se reconocen.
const IconData iconoGenericoDeCategoria = LucideIcons.chefHat;

/// Cómo empieza una palabra del nombre y el ícono que le toca. Están las
/// categorías que manda hoy el servidor (Repostería, Porciones individuales,
/// Galletas y panadería, Cafetería y Productos de temporada) y las de
/// respaldo de la app.
const List<(String, IconData)> _porPalabra = [
  ('reposter', LucideIcons.cake),
  ('pastel', LucideIcons.cake),
  ('porcion', LucideIcons.cakeSlice),
  ('rebanada', LucideIcons.cakeSlice),
  ('galleta', LucideIcons.cookie),
  ('pan', LucideIcons.croissant),
  ('cafe', LucideIcons.coffee),
  ('bebida', LucideIcons.cupSoda),
  ('temporada', LucideIcons.calendarHeart),
  ('rosca', LucideIcons.donut),
  ('pay', LucideIcons.chartPie),
  ('postre', LucideIcons.cookie),
];

/// El ícono de la categoría [nombre]: el de su primera palabra que se
/// reconozca («Galletas y panadería» lleva el de galletas) o, si ninguna, el
/// genérico. «Todos» es el chip del catálogo que quita el filtro: lleva el
/// suyo solo cuando es el nombre completo («Todos Santos» no lo es).
IconData iconoDeCategoria(String nombre) {
  if (nombre == ConsultaCatalogo.todas) return LucideIcons.layoutGrid;
  for (final palabra in _palabras(nombre)) {
    for (final (inicio, icono) in _porPalabra) {
      if (palabra.startsWith(inicio)) return icono;
    }
  }
  return iconoGenericoDeCategoria;
}

/// Las palabras de [texto] en minúsculas y sin acentos.
Iterable<String> _palabras(String texto) {
  const conAcento = 'áéíóúüñ';
  const sinAcento = 'aeiouun';
  final letras = StringBuffer();
  for (final letra in texto.toLowerCase().split('')) {
    final i = conAcento.indexOf(letra);
    letras.write(i < 0 ? letra : sinAcento[i]);
  }
  return letras
      .toString()
      .split(RegExp('[^a-z0-9]+'))
      .where((palabra) => palabra.isNotEmpty);
}
