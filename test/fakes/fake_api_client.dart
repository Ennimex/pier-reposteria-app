// test/fakes/fake_api_client.dart
//
// ApiClient de pruebas: no toca la red. Responde con lo que se le configure
// por endpoint y registra cada llamada para poder afirmar qué pidió el
// código probado. Solo existe en test/; la app instalada usa ApiService.
//
//   final api = FakeApiClient(respuestas: {
//     '/resenas/mis-resenas': {'success': true, 'resenas': [...]},
//   });
//   api.fallar('/carrito', 'Token expirado');
//   api.demorar('/auth/login', const Duration(seconds: 1)); // estado de carga
//   ...
//   expect(api.llamo('/resenas/mis-resenas', metodo: 'GET-Auth'), true);
import 'dart:async';

import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/services/api_client.dart';

/// Una llamada registrada por el falso.
class LlamadaApi {
  final String metodo; // GET, GET-Auth, POST, POST-Auth, PUT-Auth, DELETE-Auth, UPLOAD
  final String endpoint;
  final Map<String, dynamic>? body;
  const LlamadaApi(this.metodo, this.endpoint, [this.body]);

  @override
  String toString() => '$metodo $endpoint${body == null ? '' : ' $body'}';
}

/// Respuesta calculada a partir de la llamada (para simular eco del body,
/// contadores, etc.).
typedef RespuestaDinamica = Map<String, dynamic> Function(LlamadaApi llamada);

class FakeApiClient implements ApiClient {
  final Map<String, dynamic> _respuestas;

  /// Retraso por endpoint, para probar estados de carga.
  final Map<String, Duration> _demoras = {};

  /// Todas las llamadas recibidas, en orden.
  final List<LlamadaApi> llamadas = [];

  final StreamController<void> _sesionExpirada =
      StreamController<void>.broadcast();

  @override
  Stream<void> get sesionExpirada => _sesionExpirada.stream;

  /// Simula que el servidor rechazó el token (401, #218), como lo avisa
  /// ApiService.
  void expirarSesion() => _sesionExpirada.add(null);

  /// Lo que la app pide al montarse y casi ninguna prueba configura: la
  /// llave pública de Stripe (ComprasProvider, 2.6.2) viene real, así las
  /// compras quedan abiertas salvo que la prueba responda otra cosa.
  static const Map<String, dynamic> porOmision = {
    ApiConstants.stripeConfig: {
      'success': true,
      'publishableKey': 'pk_live_prueba',
    },
  };

  FakeApiClient({Map<String, dynamic>? respuestas})
      : _respuestas = {...porOmision, ...?respuestas};

  /// Configura una respuesta fija para un endpoint.
  void responder(String endpoint, Map<String, dynamic> respuesta) =>
      _respuestas[endpoint] = respuesta;

  /// Atajo: simula que el backend rechazó la llamada con ese mensaje.
  void fallar(String endpoint, String mensaje) =>
      _respuestas[endpoint] = {'success': false, 'message': mensaje};

  /// La respuesta de este endpoint tarda [duracion] en llegar. En pruebas de
  /// widget el tiempo es simulado: se avanza con `tester.pump(duracion)`.
  void demorar(String endpoint, Duration duracion) =>
      _demoras[endpoint] = duracion;

  /// ¿Se llamó este endpoint? Opcionalmente con un método concreto.
  bool llamo(String endpoint, {String? metodo}) => llamadas.any((l) =>
      l.endpoint == endpoint && (metodo == null || l.metodo == metodo));

  /// Última llamada a un endpoint (para inspeccionar el body enviado).
  LlamadaApi? ultima(String endpoint) {
    for (final l in llamadas.reversed) {
      if (l.endpoint == endpoint) return l;
    }
    return null;
  }

  Future<Map<String, dynamic>> _resolver(String metodo, String endpoint,
      [Map<String, dynamic>? body]) async {
    final llamada = LlamadaApi(metodo, endpoint, body);
    llamadas.add(llamada);
    final demora = _demoras[endpoint];
    if (demora != null) await Future<void>.delayed(demora);
    // Coincidencia exacta; si no, sin query string (cotizar?colonia=X).
    final clave = _respuestas.containsKey(endpoint)
        ? endpoint
        : endpoint.split('?').first;
    final r = _respuestas[clave];
    if (r == null) {
      return {
        'success': false,
        'message': 'Sin respuesta configurada: $endpoint',
      };
    }
    if (r is RespuestaDinamica) return Map<String, dynamic>.from(r(llamada));
    if (r is Map) return Map<String, dynamic>.from(r);
    throw StateError('Respuesta inválida para $endpoint: ${r.runtimeType}');
  }

  @override
  Future<Map<String, dynamic>> get(String endpoint) =>
      _resolver('GET', endpoint);

  @override
  Future<Map<String, dynamic>> getAuth(String endpoint) =>
      _resolver('GET-Auth', endpoint);

  @override
  Future<Map<String, dynamic>> post(
          String endpoint, Map<String, dynamic> body) =>
      _resolver('POST', endpoint, body);

  @override
  Future<Map<String, dynamic>> postAuth(
          String endpoint, Map<String, dynamic> body) =>
      _resolver('POST-Auth', endpoint, body);

  @override
  Future<Map<String, dynamic>> putAuth(
          String endpoint, Map<String, dynamic> body) =>
      _resolver('PUT-Auth', endpoint, body);

  @override
  Future<Map<String, dynamic>> deleteAuth(String endpoint) =>
      _resolver('DELETE-Auth', endpoint);

  @override
  Future<Map<String, dynamic>> uploadImageAuth(
          String endpoint, String filePath, Map<String, String> fields) =>
      _resolver('UPLOAD', endpoint, {'filePath': filePath, ...fields});
}
