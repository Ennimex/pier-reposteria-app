// lib/data/services/geocodificador_service.dart
//
// La dirección que el teléfono ve en unas coordenadas, para llenar la
// dirección de entrega con «Usar mi ubicación actual» (#227): el
// geocodificador del sistema (Google en Android, Apple en iOS) con el paquete
// geocoding. Es gratis y sin llave, pero necesita internet; si no hay
// geocodificador o no responde, la vista deja el formulario normal y la
// dirección se guarda igual con sus coordenadas.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:geocoding/geocoding.dart';
import 'package:pier_reposteria/data/services/ubicacion_service.dart'
    show tipoDeError;
import 'package:pier_reposteria/utils/logger.dart';

/// Lo que el teléfono leyó; cualquier parte puede faltar.
class DireccionDetectada {
  const DireccionDetectada({
    this.calle,
    this.numero,
    this.colonia,
    this.ciudad,
    this.municipio,
  });

  final String? calle;
  final String? numero;
  final String? colonia;

  /// La localidad («Pachuca de Soto», o una comunidad del municipio).
  final String? ciudad;

  /// El municipio, si el teléfono lo da. Una colonia de otra ciudad puede
  /// llamarse igual que una con envío: la ciudad decide.
  final String? municipio;
}

/// Cómo terminó la búsqueda de la dirección.
enum EstadoGeocodificacion {
  lista,

  /// El teléfono no tiene geocodificador (Android sin servicios de Google).
  sinGeocodificador,

  /// Respondió, pero sin una dirección que sirva.
  sinResultado,

  /// Sin internet, tiempo agotado u otro error.
  fallo,
}

class ResultadoGeocodificacion {
  const ResultadoGeocodificacion(this.estado, {this.direccion, this.tipoError});

  final EstadoGeocodificacion estado;
  final DireccionDetectada? direccion;

  /// Solo en [EstadoGeocodificacion.fallo]; lo único que va a Sentry.
  final String? tipoError;
}

// Clase (no función) para poder sustituirla en pruebas.
// ignore: one_member_abstracts
abstract interface class Geocodificador {
  /// La dirección en [lat], [lng] según el teléfono.
  Future<ResultadoGeocodificacion> direccionEn(double lat, double lng);
}

class GeocodificadorDelTelefono implements Geocodificador {
  const GeocodificadorDelTelefono();

  /// Tiempo máximo para la respuesta del geocodificador.
  static const espera = Duration(seconds: 10);

  @override
  Future<ResultadoGeocodificacion> direccionEn(double lat, double lng) async {
    try {
      // Se crea aquí y no al construir: sin el plugin (pruebas) falla y cae
      // en el catch como cualquier otro error.
      final geocoding = Geocoding(locale: const Locale('es', 'MX'));
      if (!await geocoding.isPresent()) {
        PierLog.debug('Geocodificador: el teléfono no tiene');
        return const ResultadoGeocodificacion(
            EstadoGeocodificacion.sinGeocodificador);
      }
      final lugares =
          await geocoding.placemarkFromCoordinates(lat, lng).timeout(espera);
      // Solo en depuración y sin valores: qué partes trajo cada lugar.
      PierLog.debug('Geocodificador: ${lugares.length} lugar(es): '
          '${lugares.map(partesDe).join(' | ')}');
      final direccion = direccionDe(lugares);
      return direccion == null
          ? const ResultadoGeocodificacion(EstadoGeocodificacion.sinResultado)
          : ResultadoGeocodificacion(EstadoGeocodificacion.lista,
              direccion: direccion);
    } on Object catch (error) {
      PierLog.debug('Geocodificador: falló (${tipoDeError(error)})');
      return ResultadoGeocodificacion(
        EstadoGeocodificacion.fallo,
        tipoError: tipoDeError(error),
      );
    }
  }
}

/// Qué campos trae un lugar, sin sus valores (para el log de depuración).
@visibleForTesting
String partesDe(Placemark lugar) {
  final partes = [
    if (_limpio(lugar.thoroughfare) != null) 'calle',
    if (_limpio(lugar.subThoroughfare) != null) 'número',
    if (_limpio(lugar.subLocality) != null) 'colonia',
    if (_limpio(lugar.locality) != null) 'ciudad',
    if (_limpio(lugar.subAdministrativeArea) != null) 'municipio',
    if (_limpio(lugar.street) != null) 'renglón',
    if (_limpio(lugar.name) != null) 'nombre',
  ];
  return partes.isEmpty ? 'nada' : partes.join(', ');
}

/// El primer lugar con calle, con su número y colonia, y la ciudad y el
/// municipio de todos los lugares ([_ciudadDe]). Si ninguno trae calle pero
/// alguno trae colonia, solo la colonia (con su ciudad). «Unnamed Road»,
/// «Calle sin nombre» y «Calle Ninguno» (así marca Google en México una
/// calle sin nombre) cuentan como sin calle.
@visibleForTesting
DireccionDetectada? direccionDe(List<Placemark> lugares) {
  final ciudad = _ciudadDe(lugares);
  final municipio =
      lugares.map((l) => _limpio(l.subAdministrativeArea)).nonNulls.firstOrNull;
  String? coloniaSuelta;
  for (final lugar in lugares) {
    final colonia = _limpio(lugar.subLocality);
    coloniaSuelta ??= colonia;
    final calle = _limpio(lugar.thoroughfare);
    if (calle == null || _sinNombre.hasMatch(calle)) continue;
    return DireccionDetectada(
      calle: calle,
      numero: _limpio(lugar.subThoroughfare),
      // Si este lugar no trae colonia, la de uno anterior.
      colonia: colonia ?? coloniaSuelta,
      ciudad: ciudad,
      municipio: municipio,
    );
  }
  return coloniaSuelta == null
      ? null
      : DireccionDetectada(
          colonia: coloniaSuelta, ciudad: ciudad, municipio: municipio);
}

/// La localidad que más se repite entre [lugares] (con un empate, la del
/// primero). Todos son del mismo punto, pero Google a veces pone la colonia
/// como localidad en uno («Plaza Independencia 304, Centro, 42000 Centro»,
/// en Pachuca): una localidad igual a la colonia de su lugar no cuenta.
String? _ciudadDe(List<Placemark> lugares) {
  final veces = <String, int>{};
  for (final lugar in lugares) {
    final ciudad = _limpio(lugar.locality);
    if (ciudad == null) continue;
    final colonia = _limpio(lugar.subLocality);
    if (colonia != null && colonia.toLowerCase() == ciudad.toLowerCase()) {
      continue;
    }
    veces[ciudad] = (veces[ciudad] ?? 0) + 1;
  }
  String? ciudad;
  veces.forEach((candidata, n) {
    if (ciudad == null || n > veces[ciudad]!) ciudad = candidata;
  });
  return ciudad;
}

final _sinNombre =
    RegExp(r'unnamed|sin nombre|\bningun[oa]\b', caseSensitive: false);

String? _limpio(String? texto) {
  final t = texto?.trim() ?? '';
  return t.isEmpty ? null : t;
}
