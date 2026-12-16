// lib/ui/core/view_model/reportar_view_model.dart
//
// Estado de la hoja «Reportar» (#407), la misma para las reseñas y para los
// comentarios de Novedades: el motivo elegido, el detalle opcional y el
// envío. A dónde va el reporte lo decide quien abre la hoja (EnvioReporte);
// aquí se valida lo que exige el backend (un motivo y hasta 500 caracteres
// de detalle) y se traduce su respuesta: enviado, ya reportado o el aviso
// de error para mostrarlo en la hoja.
import 'package:flutter/foundation.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/domain/models/reporte_contenido.dart';

/// Manda el reporte con su motivo y el detalle (null si no escribió nada).
typedef EnvioReporte =
    Future<void> Function(MotivoReporte motivo, String? detalle);

/// Cómo terminó un reporte que no falló.
enum ResultadoReporte { enviado, yaReportado }

class ReportarViewModel extends ChangeNotifier {
  ReportarViewModel({required EnvioReporte enviar}) : _enviar = enviar;

  /// El aviso al enviarlo.
  static const gracias = 'Gracias, el equipo lo revisará.';

  /// El aviso si ya lo había reportado (409 del backend).
  static const yaReportado =
      'Ya lo habías reportado. El equipo lo está revisando.';

  /// Sin sesión no se puede reportar: el backend solo acepta clientes.
  static const tituloSesion = 'Inicia sesión';
  static const pideSesion =
      'Para reportar necesitas iniciar sesión con tu cuenta.';
  static const iniciarSesion = 'Iniciar sesión';

  /// Si el envío falla por algo que no es una respuesta del backend.
  static const errorGenerico =
      'No se pudo enviar el reporte. Intenta de nuevo.';

  /// Si el detalle pasa del límite del backend.
  static const detalleLargo =
      'El detalle puede tener hasta $maxDetalleReporte caracteres.';

  final EnvioReporte _enviar;

  MotivoReporte? _motivo;
  String _detalle = '';
  bool _enviando = false;
  String? _error;
  bool _cerrado = false;

  MotivoReporte? get motivo => _motivo;
  bool get enviando => _enviando;

  /// El aviso del último intento fallido; null si no hay.
  String? get error => _error;

  /// Caracteres del detalle como los cuenta el backend (completos).
  int get largoDetalle => _detalle.trim().runes.length;

  /// Se puede enviar con un motivo elegido y sin otro envío en camino.
  bool get puedeEnviar => _motivo != null && !_enviando;

  void elegir(MotivoReporte? motivo) {
    _motivo = motivo;
    _error = null;
    notifyListeners();
  }

  void escribir(String detalle) {
    _detalle = detalle;
    if (_error != null) {
      _error = null;
      notifyListeners();
    }
  }

  /// Envía el reporte. Devuelve cómo terminó, o null si no se mandó o
  /// falló (entonces el aviso queda en [error]).
  Future<ResultadoReporte?> enviar() async {
    final motivo = _motivo;
    if (motivo == null || _enviando) return null;
    if (largoDetalle > maxDetalleReporte) {
      _error = detalleLargo;
      notifyListeners();
      return null;
    }
    _enviando = true;
    _error = null;
    notifyListeners();
    final detalle = _detalle.trim();
    ResultadoReporte? resultado;
    try {
      await _enviar(motivo, detalle.isEmpty ? null : detalle);
      resultado = ResultadoReporte.enviado;
    } on YaReportadoException {
      resultado = ResultadoReporte.yaReportado;
    } on ApiException catch (e) {
      _error = e.message;
    } on Object {
      _error = errorGenerico;
    }
    _enviando = false;
    if (!_cerrado) notifyListeners();
    return resultado;
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }
}
