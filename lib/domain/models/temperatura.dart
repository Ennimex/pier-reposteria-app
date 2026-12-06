// lib/domain/models/temperatura.dart
//
// Bebidas que se sirven frías o calientes (#395), como en el backend
// (utils/temperaturaProducto.js, migración 013) y en la web
// (src/utils/temperatura.ts): la temperatura que elige el cliente, el precio
// de lista según tamaño y temperatura, y cómo se nombra en cada renglón.

/// La temperatura de una bebida. Su `name` es el valor de la API
/// ('caliente' o 'fria').
enum Temperatura { caliente, fria }

/// 'caliente' o 'fria' de la API; cualquier otra cosa ('sin_elegir', null)
/// da null.
Temperatura? temperaturaDeApi(Object? valor) => switch (valor) {
      'caliente' => Temperatura.caliente,
      'fria' => Temperatura.fria,
      _ => null,
    };

/// Una opción de la hoja «¿Caliente o fría?»: la temperatura y su precio.
class OpcionTemperatura {
  const OpcionTemperatura(this.temperatura, this.precio);

  final Temperatura temperatura;
  final double precio;
}

/// Precio de lista, antes de promociones, según tamaño y temperatura, igual
/// que precioDeLista del backend: la fría cuesta su precio frío si el
/// producto lo tiene; si no, lo mismo que la caliente. [esGrande] solo
/// cuenta si hay precio [grande].
double precioDeLista({
  required double chico,
  required bool esGrande,
  required bool opcionTemperatura,
  double? grande,
  double? frioChico,
  double? frioGrande,
  Temperatura? temperatura,
}) {
  final precioGrande = esGrande ? grande : null;
  if (temperatura == Temperatura.fria &&
      opcionTemperatura &&
      frioChico != null) {
    if (precioGrande == null) return frioChico;
    if (frioGrande != null) return frioGrande;
  }
  return precioGrande ?? chico;
}

/// Texto de la temperatura de un renglón: «Caliente» o «Fría». Si
/// [sinElegir] (el producto la pedía y no llegó), un aviso que cambia para
/// el personal, que es quien pregunta. Null si el renglón no la lleva.
String? etiquetaTemperatura(
  Temperatura? temperatura, {
  required bool sinElegir,
  bool paraPersonal = false,
}) {
  if (temperatura != null) {
    return temperatura == Temperatura.caliente ? 'Caliente' : 'Fría';
  }
  if (!sinElegir) return null;
  return paraPersonal
      ? 'Fría o caliente: pregunta al cliente'
      : 'Fría o caliente: sin elegir';
}
