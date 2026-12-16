// lib/domain/models/reporte_contenido.dart
//
// Reportar lo que publica otro cliente (#407): una reseña de un producto o
// un comentario de Novedades. El backend (reportesContenidoRoutes.js) acepta
// estos cinco motivos y un detalle opcional de hasta 500 caracteres; el
// personal los atiende en el panel web (Atención a clientes, Reportes).

/// Por qué se reporta. [valor] es lo que espera el backend y [etiqueta], lo
/// que ve el cliente.
enum MotivoReporte {
  ofensivo('ofensivo', 'Contenido ofensivo'),
  spam('spam', 'Spam o publicidad'),
  datosPersonales('datos_personales', 'Datos personales'),
  fueraDeTema('fuera_de_tema', 'Fuera de tema'),
  otro('otro', 'Otro');

  const MotivoReporte(this.valor, this.etiqueta);

  final String valor;
  final String etiqueta;
}

/// Hasta cuántos caracteres acepta el backend en el detalle (los cuenta por
/// caracteres completos, no por unidades UTF-16).
const maxDetalleReporte = 500;

/// El cuerpo de POST .../reportes: el detalle sin espacios de más y, si
/// quedó vacío, sin detalle.
Map<String, dynamic> cuerpoReporte(MotivoReporte motivo, String? detalle) {
  final limpio = detalle?.trim() ?? '';
  return {
    'motivo': motivo.valor,
    if (limpio.isNotEmpty) 'detalle': limpio,
  };
}
