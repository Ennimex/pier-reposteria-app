// lib/ui/reviews/view_model/reporte_resena.dart
//
// En qué reseñas se ofrecen «Reportar» (#328, desde #407 dentro de la app)
// y «Bloquear a este usuario» (#407): solo en las de otros clientes. Lo usan
// el detalle del producto y «Opiniones»; cómo se reporta está en
// hoja_reporte.dart.

class ReporteResena {
  ReporteResena._();

  /// ¿Es de otro cliente? Sin sesión, todas lo son. Con sesión, solo las
  /// que llegaron con su autor y no son del cliente: si no se sabe quién la
  /// escribió, no se ofrece reportarla (podría ser la propia).
  static bool esDeOtroCliente({
    required String autorId,
    required bool conSesion,
    String? usuarioSesion,
  }) {
    if (!conSesion) return true;
    final yo = usuarioSesion?.trim() ?? '';
    return autorId.isNotEmpty && yo.isNotEmpty && autorId != yo;
  }

  /// ¿Se ofrece «Bloquear a este usuario»? Solo con sesión (la lista es de
  /// la cuenta) y en las de otros clientes que dicen quién las escribió.
  static bool sePuedeBloquear({
    required String autorId,
    required bool conSesion,
    String? usuarioSesion,
  }) =>
      conSesion &&
      esDeOtroCliente(
        autorId: autorId,
        conSesion: conSesion,
        usuarioSesion: usuarioSesion,
      );
}
