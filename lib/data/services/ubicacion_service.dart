// lib/data/services/ubicacion_service.dart
//
// Ubicación del teléfono para una dirección de entrega (#227): con ella la
// app llena la dirección (geocodificador_service.dart) y el repartidor llega
// a las coordenadas exactas. El permiso se pide en tiempo de ejecución solo
// cuando el cliente toca «Usar mi ubicación actual», y la vista explica antes
// para qué (docs/PERMISOS.md). Sin permiso la dirección se guarda igual,
// escrita a mano. Si el teléfono comparte solo la ubicación aproximada
// (Android 12+, iOS 14+: unos kilómetros de error) tampoco sirve para llegar,
// así que no se guarda como si fuera exacta: se avisa.
//
// Primero el permiso y después la posición: si la ubicación del teléfono está
// apagada, al leerla Android muestra el diálogo de Google para encenderla sin
// salir de la app. Si el cliente lo rechaza, la vista ofrece «Activar
// ubicación».
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

/// Cómo terminó el intento de leer la ubicación.
enum EstadoUbicacion {
  lista,
  servicioApagado,
  sinPermiso,
  sinPermisoParaSiempre,

  /// El cliente concedió solo la ubicación aproximada: no se guarda.
  aproximada,
  fallo,
}

class ResultadoUbicacion {
  const ResultadoUbicacion(this.estado, {this.lat, this.lng, this.tipoError});

  final EstadoUbicacion estado;
  final double? lat;
  final double? lng;

  /// Solo en [EstadoUbicacion.fallo]: el tipo de error, sin datos del
  /// cliente (es lo único que va a Sentry).
  final String? tipoError;
}

abstract interface class Ubicador {
  /// Pide el permiso si hace falta y lee la ubicación actual.
  Future<ResultadoUbicacion> ubicacionActual();

  /// Abre los ajustes de la app (cuando el permiso se negó para siempre).
  Future<bool> abrirAjustes();

  /// Abre los ajustes de ubicación del teléfono (cuando está apagada).
  Future<bool> abrirAjustesDeUbicacion();
}

class UbicadorDelTelefono implements Ubicador {
  const UbicadorDelTelefono();

  /// Tiempo máximo para conseguir la posición.
  static const espera = Duration(seconds: 20);

  @override
  Future<ResultadoUbicacion> ubicacionActual() async {
    try {
      var permiso = await Geolocator.checkPermission();
      if (permiso == LocationPermission.denied) {
        permiso = await Geolocator.requestPermission();
      }
      if (permiso == LocationPermission.deniedForever) {
        return const ResultadoUbicacion(EstadoUbicacion.sinPermisoParaSiempre);
      }
      if (permiso != LocationPermission.whileInUse &&
          permiso != LocationPermission.always) {
        return const ResultadoUbicacion(EstadoUbicacion.sinPermiso);
      }
      // Con «Aproximada» en el diálogo de Android 12+ el permiso también
      // queda concedido, pero la posición trae kilómetros de error.
      if (await Geolocator.getLocationAccuracy() ==
          LocationAccuracyStatus.reduced) {
        return const ResultadoUbicacion(EstadoUbicacion.aproximada);
      }
      final posicion = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: espera,
        ),
      );
      return ResultadoUbicacion(
        EstadoUbicacion.lista,
        lat: posicion.latitude,
        lng: posicion.longitude,
      );
    } on LocationServiceDisabledException {
      // Apagada, o el cliente rechazó el diálogo de Google para encenderla.
      return const ResultadoUbicacion(EstadoUbicacion.servicioApagado);
    } on Object catch (error) {
      return ResultadoUbicacion(
        EstadoUbicacion.fallo,
        tipoError: tipoDeError(error),
      );
    }
  }

  @override
  Future<bool> abrirAjustes() => Geolocator.openAppSettings();

  @override
  Future<bool> abrirAjustesDeUbicacion() => Geolocator.openLocationSettings();
}

/// Un nombre fijo por tipo de error, para Sentry: con la app ofuscada el
/// nombre de la clase no se leería, y el mensaje del error podría traer
/// datos del cliente.
String tipoDeError(Object error) => switch (error) {
      TimeoutException() => 'tiempo_agotado',
      PermissionDeniedException() => 'permiso_negado',
      PermissionDefinitionsNotFoundException() => 'permiso_sin_declarar',
      PermissionRequestInProgressException() => 'permiso_en_curso',
      PlatformException(:final code) => 'plataforma_$code',
      _ => 'otro',
    };
