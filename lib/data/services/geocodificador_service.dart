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

/// Lo que el teléfono leyó; cualquier parte puede faltar.
class DireccionDetectada {
  const DireccionDetectada({this.calle, this.numero, this.colonia});

  final String? calle;
  final String? numero;
  final String? colonia;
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
        return const ResultadoGeocodificacion(
            EstadoGeocodificacion.sinGeocodificador);
      }
      final lugares =
          await geocoding.placemarkFromCoordinates(lat, lng).timeout(espera);
      final direccion = direccionDe(lugares);
      return direccion == null
          ? const ResultadoGeocodificacion(EstadoGeocodificacion.sinResultado)
          : ResultadoGeocodificacion(EstadoGeocodificacion.lista,
              direccion: direccion);
    } on Object catch (error) {
      return ResultadoGeocodificacion(
        EstadoGeocodificacion.fallo,
        tipoError: tipoDeError(error),
      );
    }
  }
}

/// El primer lugar con calle, con su número y colonia. Si ninguno trae calle
/// pero alguno trae colonia, solo la colonia. «Unnamed Road» y parecidos
/// cuentan como sin calle.
@visibleForTesting
DireccionDetectada? direccionDe(List<Placemark> lugares) {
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
    );
  }
  return coloniaSuelta == null
      ? null
      : DireccionDetectada(colonia: coloniaSuelta);
}

final _sinNombre = RegExp('unnamed|sin nombre', caseSensitive: false);

String? _limpio(String? texto) {
  final t = texto?.trim() ?? '';
  return t.isEmpty ? null : t;
}
