// lib/ui/feed/view_model/reporte_comentario.dart
//
// En qué comentarios de Novedades se ofrece «Reportar» (#328, desde #407
// dentro de la app): solo en los de otros clientes. Lo usan la tarjeta de la
// publicación (FeedViewModel) y la hoja de comentarios
// (ComentariosViewModel). La publicación y la respuesta de Pier son de la
// marca, no de un cliente: esas no se reportan. «Bloquear a este usuario»
// todavía no va aquí: los comentarios no dicen quién los escribió (#408).
import 'package:pier_reposteria/domain/models/publicacion.dart';

class ReporteComentario {
  ReporteComentario._();

  /// ¿Es de otro cliente? El servidor dice en cada comentario si es del
  /// cliente con sesión (es_tuyo) y si lo puede borrar: el que se puede
  /// borrar es suyo y no se reporta, y si no dijo de quién es, tampoco
  /// (podría ser el propio). Sin sesión no hay comentarios que ver: el
  /// backend niega Novedades a quien no inició sesión.
  static bool esDeOtroCliente(ComentarioPublicacion comentario) =>
      !comentario.esOficial &&
      comentario.esTuyo == false &&
      !comentario.puedeBorrar;
}
