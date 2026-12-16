// lib/data/repositories/respuesta_api.dart
//
// Revisión común de las respuestas de los módulos que releen al usuario en
// cada petición (comandas, publicaciones y la baja de la cuenta, middleware
// usuarioVigente del backend): si la cuenta ya no está vigente responden
// `codigo: 'SESION_INVALIDA'`.
import 'package:pier_reposteria/data/api_exception.dart';

/// [respuesta] si trae success: true; si no, SesionInvalidaException (cuenta
/// desactivada o cambiada) o ApiException con su mensaje (o [porDefecto]) y
/// el `codigo` del backend, si trae uno.
Map<String, dynamic> exigirExito(
  Map<String, dynamic> respuesta,
  String porDefecto,
) {
  if (respuesta['success'] == true) return respuesta;
  final mensaje = respuesta['message']?.toString() ?? porDefecto;
  final codigo = respuesta['codigo']?.toString();
  if (codigo == 'SESION_INVALIDA') throw SesionInvalidaException(mensaje);
  throw ApiException(mensaje, codigo: codigo);
}

/// La respuesta de POST .../reportes (#407): nada si se envió;
/// YaReportadoException si ya lo había reportado (409 `YA_REPORTADO`); si
/// no, lo mismo que [exigirExito] (403 el propio, 404 ya no publicado, 429
/// demasiados seguidos, sin conexión).
void exigirReporte(Map<String, dynamic> respuesta) {
  if (respuesta['success'] != true && respuesta['codigo'] == 'YA_REPORTADO') {
    throw YaReportadoException(
      respuesta['message']?.toString() ?? 'Ya lo habías reportado',
    );
  }
  exigirExito(respuesta, 'No se pudo enviar el reporte');
}
