// lib/ui/core/ui/fila_de_categorias.dart
//
// Lo que comparten las filas de categorías que se recorren de lado (la del
// Inicio y «Explora por categoría» en Favoritos): cuánto mide cada categoría
// y su nombre en dos renglones. En un teléfono no caben los nombres que
// manda el servidor («Porciones individuales», «Productos de temporada»),
// menos con la letra grande.
import 'package:flutter/widgets.dart';

/// Ancho de cada una de [cuantas] categorías en una fila de [disponible],
/// con [orilla] a cada lado y [separacion] entre ellas (las mismas que usa
/// la fila). Si todas caben con [minimo], se reparten el ancho. Si no, caben
/// las que alcancen enteras y la siguiente se asoma a la mitad en la orilla,
/// para que se note que la fila sigue.
double anchoDeCategoria({
  required double disponible,
  required double minimo,
  required int cuantas,
  required double orilla,
  required double separacion,
}) {
  if (cuantas == 0 || !disponible.isFinite) return minimo;
  final repartido =
      (disponible - 2 * orilla - (cuantas - 1) * separacion) / cuantas;
  if (repartido >= minimo) return repartido;
  for (var enteras = cuantas - 1; enteras >= 1; enteras--) {
    final ancho =
        (disponible - orilla - enteras * separacion) / (enteras + 0.5);
    if (ancho >= minimo) return ancho;
  }
  return minimo;
}

/// Lo menos que mide una categoría: [alCien] con la letra al 100 %, y crece
/// con la letra de los nombres ([tamanoNombre] pt). Con la escala no lineal
/// de Android 14 la letra chica crece más que la grande: se mide con el
/// tamaño de los nombres.
double anchoMinimoDeCategoria(
  TextScaler letra, {
  required double alCien,
  required double tamanoNombre,
}) =>
    alCien * letra.scale(tamanoNombre) / tamanoNombre;

/// El nombre de una categoría, centrado y hasta en dos renglones. Aparta
/// siempre los dos, aunque quepa en uno: así la fila mide lo mismo con las
/// categorías de respaldo (cortas) que con las del servidor, y nada brinca
/// cuando llegan.
class NombreDeCategoria extends StatelessWidget {
  const NombreDeCategoria(this.nombre, {required this.estilo, super.key});

  final String nombre;

  /// El mismo para el nombre y para el renglón vacío que le aparta su
  /// lugar, para que midan igual.
  final TextStyle estilo;

  @override
  Widget build(BuildContext context) {
    // Un salto de línea con el mismo estilo mide dos renglones con cualquier
    // tamaño de letra. No se ve y el lector de pantalla no lo lee. Va atado
    // a maxLines: 2.
    return Stack(
      alignment: AlignmentDirectional.topCenter,
      children: [
        ExcludeSemantics(child: Text('\n', style: estilo)),
        Text(nombre,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: estilo),
      ],
    );
  }
}
