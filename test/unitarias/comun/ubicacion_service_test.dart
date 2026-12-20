// test/unitarias/comun/ubicacion_service_test.dart — #227: la ubicación del
// teléfono para una dirección de entrega. Un GeolocatorPlatform falso hace
// de Android: permiso, posición y ajustes. Primero se pide el permiso y
// después la posición; si la ubicación está apagada, Android ofrece
// encenderla al leerla y, si el cliente dice que no, geolocator lanza
// LocationServiceDisabledException.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:pier_reposteria/data/services/ubicacion_service.dart';

class _AndroidFalso extends GeolocatorPlatform {
  bool servicioEncendido = true;
  LocationPermission permiso = LocationPermission.whileInUse;
  LocationPermission respuesta = LocationPermission.whileInUse;
  LocationAccuracyStatus precision = LocationAccuracyStatus.precise;
  Exception? errorAlLeer;
  int lecturas = 0;
  int solicitudes = 0;
  int consultasDelServicio = 0;
  int ajustesAbiertos = 0;
  int ajustesDeUbicacionAbiertos = 0;

  @override
  Future<bool> isLocationServiceEnabled() async {
    consultasDelServicio++;
    return servicioEncendido;
  }

  @override
  Future<LocationPermission> checkPermission() async => permiso;

  @override
  Future<LocationPermission> requestPermission() async {
    solicitudes++;
    return respuesta;
  }

  @override
  Future<LocationAccuracyStatus> getLocationAccuracy() async => precision;

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    lecturas++;
    // Apagada y el cliente rechazó el diálogo de Google para encenderla.
    if (!servicioEncendido) throw const LocationServiceDisabledException();
    final error = errorAlLeer;
    if (error != null) throw error;
    return Position(
      latitude: 21.1407,
      longitude: -98.4196,
      timestamp: DateTime.utc(2026, 10, 28),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }

  @override
  Future<bool> openAppSettings() async {
    ajustesAbiertos++;
    return true;
  }

  @override
  Future<bool> openLocationSettings() async {
    ajustesDeUbicacionAbiertos++;
    return true;
  }
}

void main() {
  late _AndroidFalso android;
  const ubicador = UbicadorDelTelefono();

  setUp(() => GeolocatorPlatform.instance = android = _AndroidFalso());

  test('con permiso devuelve la posición sin volver a pedirlo', () async {
    final resultado = await ubicador.ubicacionActual();

    expect(resultado.estado, EstadoUbicacion.lista);
    expect(resultado.lat, 21.1407);
    expect(resultado.lng, -98.4196);
    expect(resultado.tipoError, isNull);
    expect(android.solicitudes, 0);
  });

  test('sin permiso todavía, lo pide y con el sí lee la posición', () async {
    android.permiso = LocationPermission.denied;

    final resultado = await ubicador.ubicacionActual();

    expect(android.solicitudes, 1);
    expect(resultado.estado, EstadoUbicacion.lista);
  });

  test('si el cliente lo niega, no lee la posición', () async {
    android
      ..permiso = LocationPermission.denied
      ..respuesta = LocationPermission.denied;

    final resultado = await ubicador.ubicacionActual();

    expect(resultado.estado, EstadoUbicacion.sinPermiso);
    expect(resultado.lat, isNull);
    expect(android.lecturas, 0);
  });

  test('negado para siempre: lo dice y se pueden abrir los Ajustes', () async {
    android.permiso = LocationPermission.deniedForever;

    final resultado = await ubicador.ubicacionActual();
    await ubicador.abrirAjustes();

    expect(resultado.estado, EstadoUbicacion.sinPermisoParaSiempre);
    expect(android.solicitudes, 0);
    expect(android.ajustesAbiertos, 1);
    expect(android.ajustesDeUbicacionAbiertos, 0);
  });

  // Android 12+: en el diálogo el cliente puede elegir «Aproximada»; el
  // permiso queda concedido pero la posición trae kilómetros de error.
  test('con solo la ubicación aproximada avisa y no lee la posición',
      () async {
    android.precision = LocationAccuracyStatus.reduced;

    final resultado = await ubicador.ubicacionActual();

    expect(resultado.estado, EstadoUbicacion.aproximada);
    expect(resultado.lat, isNull);
    expect(android.lecturas, 0);
  });

  test('con la ubicación del teléfono apagada pide primero el permiso y '
      'luego intenta leerla, para que Android ofrezca encenderla', () async {
    android
      ..servicioEncendido = false
      ..permiso = LocationPermission.denied;

    final resultado = await ubicador.ubicacionActual();

    expect(android.solicitudes, 1, reason: 'el permiso va primero');
    expect(android.lecturas, 1, reason: 'al leer sale el diálogo de Google');
    expect(android.consultasDelServicio, 0,
        reason: 'ya no se consulta antes si está encendida');
    expect(resultado.estado, EstadoUbicacion.servicioApagado);
    expect(resultado.lat, isNull);
    expect(resultado.tipoError, isNull);
  });

  test('con la ubicación apagada y el permiso negado no intenta leerla',
      () async {
    android
      ..servicioEncendido = false
      ..permiso = LocationPermission.denied
      ..respuesta = LocationPermission.denied;

    final resultado = await ubicador.ubicacionActual();

    expect(resultado.estado, EstadoUbicacion.sinPermiso);
    expect(android.lecturas, 0);
  });

  test('abre los ajustes de ubicación del teléfono, no los de la app',
      () async {
    final abiertos = await ubicador.abrirAjustesDeUbicacion();

    expect(abiertos, isTrue);
    expect(android.ajustesDeUbicacionAbiertos, 1);
    expect(android.ajustesAbiertos, 0);
  });

  test('si no se puede leer la posición (tiempo agotado) es un fallo',
      () async {
    android.errorAlLeer = TimeoutException('tiempo agotado');

    final resultado = await ubicador.ubicacionActual();

    expect(resultado.estado, EstadoUbicacion.fallo);
    expect(resultado.tipoError, 'tiempo_agotado');
    expect(resultado.lat, isNull);
  });

  test('un error de la plataforma lleva solo su código, nunca el mensaje',
      () async {
    android.errorAlLeer =
        PlatformException(code: 'X', message: '21.1407, -98.4196');

    final resultado = await ubicador.ubicacionActual();

    expect(resultado.estado, EstadoUbicacion.fallo);
    expect(resultado.tipoError, 'plataforma_X');
  });

  test('cualquier otro error es «otro»', () async {
    android.errorAlLeer = Exception('algo raro con 21.14');

    final resultado = await ubicador.ubicacionActual();

    expect(resultado.estado, EstadoUbicacion.fallo);
    expect(resultado.tipoError, 'otro');
  });

  test('tipoDeError da un nombre fijo a los errores de permiso', () {
    expect(tipoDeError(const PermissionDeniedException('x')), 'permiso_negado');
    expect(tipoDeError(const PermissionDefinitionsNotFoundException('x')),
        'permiso_sin_declarar');
    expect(tipoDeError(const PermissionRequestInProgressException('x')),
        'permiso_en_curso');
    expect(tipoDeError(StateError('x')), 'otro');
  });
}
