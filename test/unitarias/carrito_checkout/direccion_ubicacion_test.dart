// test/unitarias/carrito_checkout/direccion_ubicacion_test.dart — #227:
// «Usar mi ubicación actual» en el formulario de dirección. Un Ubicador falso
// hace de teléfono, un Geocodificador falso de su geocodificador y un
// MonitorDeUbicacion falso guarda lo que iría a Sentry. Con la dirección
// leída la hoja muestra la tarjeta «¿Entregamos aquí?»; la colonia se
// reconoce como en el backend y nunca se cambia la que el cliente eligió; la
// dirección se guarda con lat y lng solo si se consiguieron.
import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/monitoreo.dart';
import 'package:pier_reposteria/data/repositories/configuracion_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/direcciones_repository_remote.dart';
import 'package:pier_reposteria/data/services/geocodificador_service.dart';
import 'package:pier_reposteria/data/services/ubicacion_service.dart';
import 'package:pier_reposteria/ui/checkout/view_model/direccion_form_view_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';

class _UbicadorFalso implements Ubicador {
  _UbicadorFalso(this.resultado);

  ResultadoUbicacion resultado;
  int lecturas = 0;
  int ajustes = 0;
  int ajustesDeUbicacion = 0;

  @override
  Future<ResultadoUbicacion> ubicacionActual() async {
    lecturas++;
    return resultado;
  }

  @override
  Future<bool> abrirAjustes() async {
    ajustes++;
    return true;
  }

  @override
  Future<bool> abrirAjustesDeUbicacion() async {
    ajustesDeUbicacion++;
    return true;
  }
}

class _GeocodificadorFalso implements Geocodificador {
  _GeocodificadorFalso(this.resultado);

  ResultadoGeocodificacion resultado;

  /// Si no es null, la respuesta espera a que la prueba la complete.
  Completer<ResultadoGeocodificacion>? pendiente;
  final consultas = <(double, double)>[];

  @override
  Future<ResultadoGeocodificacion> direccionEn(double lat, double lng) async {
    consultas.add((lat, lng));
    final espera = pendiente;
    return espera == null ? resultado : espera.future;
  }
}

class _MonitorFalso implements MonitorDeUbicacion {
  final fallos = <(String, String)>[];

  @override
  void fallo(String etapa, String tipo) => fallos.add((etapa, tipo));
}

const _aqui =
    ResultadoUbicacion(EstadoUbicacion.lista, lat: 21.14, lng: -98.42);

/// Lo que leyó el teléfono; por omisión, en la ciudad con envío.
ResultadoGeocodificacion _leida({
  String? calle,
  String? numero,
  String? colonia,
  String? ciudad = 'Huejutla de Reyes',
  String? municipio,
}) =>
    ResultadoGeocodificacion(
      EstadoGeocodificacion.lista,
      direccion: DireccionDetectada(
        calle: calle,
        numero: numero,
        colonia: colonia,
        ciudad: ciudad,
        municipio: municipio,
      ),
    );

/// La dirección general que Dirección captura en el panel (contacto).
const _contactoHuejutla = {
  'direccion': {
    'calle': 'Calle Allende, Col. Tahuizan',
    'ciudad': 'Huejutla de Reyes, Hidalgo',
  },
};

FakeApiClient _api() => FakeApiClient()
  ..responder(ApiConstants.zonasColonias, {
    'success': true,
    'colonias': [
      {'colonia': 'Centro', 'tarifa': '40.00'},
      {'colonia': 'Aviación Civil', 'tarifa': '0.00'},
      {'colonia': '1ro. de Mayo', 'tarifa': '30.00'},
    ],
  })
  ..responder(ApiConstants.direcciones, {
    'success': true,
    'direccion': {'id': 5, 'alias': 'Casa', 'colonia': 'Centro'},
  });

typedef _Armado = ({
  DireccionFormViewModel form,
  FakeApiClient api,
  _UbicadorFalso ubicador,
  _GeocodificadorFalso geo,
  _MonitorFalso monitor,
});

/// El ViewModel con falsos: nunca el geocodificador ni el monitor reales.
_Armado _armar({
  ResultadoUbicacion ubicacion = _aqui,
  ResultadoGeocodificacion? geocodificacion,
  Map<String, dynamic>? contacto,
}) {
  final api = _api();
  // Sin [contacto], la configuración no responde (como sin red).
  if (contacto != null) {
    api.responder(ApiConstants.configuracionSeccion('contacto'),
        {'success': true, 'config': contacto});
  }
  final ubicador = _UbicadorFalso(ubicacion);
  final geo = _GeocodificadorFalso(geocodificacion ??
      _leida(calle: 'Hidalgo', numero: '12', colonia: 'Centro'));
  final monitor = _MonitorFalso();
  final form = DireccionFormViewModel(
    repo: DireccionesRepositoryRemote(api: api),
    configuracion: ConfiguracionRepositoryRemote(api: api),
    ubicador: ubicador,
    geocodificador: geo,
    monitor: monitor,
  );
  return (form: form, api: api, ubicador: ubicador, geo: geo, monitor: monitor);
}

/// Guarda a mano en «Centro» y devuelve el cuerpo que se mandó.
Future<Map<String, dynamic>?> _guardarAMano(_Armado p) async {
  await p.form.cargarColonias();
  p.form.elegirColonia('Centro');
  await p.form.guardar(
      alias: 'Casa', calle: 'Hidalgo 1', referencias: '', telefono: '');
  return p.api.ultima(ApiConstants.direcciones)?.body;
}

void main() {
  // Sin copia guardada del contacto, salvo la prueba que la pone.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('la tarjeta «¿Entregamos aquí?»', () {
    test('con la ubicación y la dirección leídas queda lista para guardar',
        () async {
      final p = _armar();
      await p.form.cargarColonias();

      await p.form.usarMiUbicacion();

      expect(p.form.conUbicacion, isTrue);
      expect(p.form.muestraTarjeta, isTrue);
      expect(p.form.vista, VistaDireccion.tarjeta);
      expect(p.form.calleDetectada, 'Hidalgo 12');
      expect(p.form.colonia, 'Centro');
      expect(p.form.pideColonia, isFalse);
      expect(p.form.sinEnvio, isFalse);
      expect(p.form.tarifa, 40);
      expect(p.form.avisoUbicacion, contains('Ubicación agregada'));
      expect(p.geo.consultas, [(21.14, -98.42)]);

      final (guardada, error) = await p.form.guardar(
        alias: 'Casa',
        calle: p.form.calleDetectada!,
        referencias: '',
        telefono: '',
        exigeNumero: true,
      );
      final cuerpo = p.api.ultima(ApiConstants.direcciones)?.body;

      expect(error, isNull);
      expect(guardada, isNotNull);
      expect(cuerpo?['alias'], 'Casa');
      expect(cuerpo?['calle_numero'], 'Hidalgo 12');
      expect(cuerpo?['colonia'], 'Centro');
      expect(cuerpo?['lat'], 21.14);
      expect(cuerpo?['lng'], -98.42);
      expect(p.monitor.fallos, isEmpty);
    });

    test('si la lista de colonias no se había cargado, la carga para '
        'reconocer la colonia', () async {
      final p = _armar();

      await p.form.usarMiUbicacion();

      expect(p.api.llamo(ApiConstants.zonasColonias), isTrue);
      expect(p.form.colonia, 'Centro');
      expect(p.form.pideColonia, isFalse);
    });

    test('reconoce la colonia aunque el teléfono la escriba distinto',
        () async {
      final p = _armar(
          geocodificacion: _leida(
              calle: 'Hidalgo', numero: '12', colonia: '  AVIACION   civil '));
      await p.form.cargarColonias();

      await p.form.usarMiUbicacion();

      expect(p.form.colonia, 'Aviación Civil');
      expect(p.form.pideColonia, isFalse);
      expect(p.form.tarifa, 0);
    });

    test('si la colonia no está en la lista la pide, y «no está» quiere decir '
        'sin envío', () async {
      final p = _armar(
          geocodificacion:
              _leida(calle: 'Hidalgo', numero: '12', colonia: 'Los Pinos'));
      await p.form.cargarColonias();

      await p.form.usarMiUbicacion();

      expect(p.form.muestraTarjeta, isTrue);
      expect(p.form.pideColonia, isTrue);
      expect(p.form.colonia, isNull);
      expect(p.form.coloniaLeida, 'Los Pinos');

      p.form.elegirColonia(DireccionFormViewModel.coloniaFueraDeLista);
      final (guardada, error) = await p.form.guardar(
        alias: 'Casa',
        calle: 'Hidalgo 12',
        referencias: '',
        telefono: '',
        exigeNumero: true,
      );

      expect(p.form.sinEnvio, isTrue);
      expect(p.form.colonia, isNull);
      expect(guardada, isNull);
      expect(error, 'Completa alias, calle y número, y colonia');
      expect(p.api.llamo(ApiConstants.direcciones), isFalse);

      p.form.elegirColonia('1ro. de Mayo');

      expect(p.form.sinEnvio, isFalse);
      expect(p.form.colonia, '1ro. de Mayo');
      expect(p.form.pideColonia, isTrue, reason: 'la lista sigue a la vista');
      expect(p.form.tarifa, 30);
    });

    test('sin colonia leída también la pide', () async {
      final p = _armar(geocodificacion: _leida(calle: 'Hidalgo', numero: '12'));
      await p.form.cargarColonias();

      await p.form.usarMiUbicacion();

      expect(p.form.muestraTarjeta, isTrue);
      expect(p.form.pideColonia, isTrue);
      expect(p.form.coloniaLeida, isNull);
    });

    test('una colonia que el cliente ya eligió no se cambia', () async {
      final p = _armar();
      await p.form.cargarColonias();
      p.form.elegirColonia('1ro. de Mayo');

      await p.form.usarMiUbicacion();

      expect(p.form.colonia, '1ro. de Mayo');
      expect(p.form.pideColonia, isFalse);
    });

    test('sin número la calle queda sin dígito y no se guarda sin él',
        () async {
      final p = _armar(
          geocodificacion: _leida(calle: 'Hidalgo', colonia: 'Centro'));
      await p.form.cargarColonias();

      await p.form.usarMiUbicacion();

      expect(p.form.calleDetectada, 'Hidalgo');
      expect(DireccionFormViewModel.tieneNumero(p.form.calleDetectada!),
          isFalse);

      final (sinNumero, error) = await p.form.guardar(
        alias: 'Casa',
        calle: 'Hidalgo',
        referencias: '',
        telefono: '',
        exigeNumero: true,
      );

      expect(sinNumero, isNull);
      expect(error, DireccionFormViewModel.faltaNumero);
      expect(p.api.llamo(ApiConstants.direcciones), isFalse);

      final (conNumero, _) = await p.form.guardar(
        alias: 'Casa',
        calle: 'Hidalgo 12',
        referencias: '',
        telefono: '',
        exigeNumero: true,
      );

      expect(conNumero, isNotNull);
      expect(
          p.api.ultima(ApiConstants.direcciones)?.body?['calle_numero'],
          'Hidalgo 12');
    });

    test('tieneNumero busca al menos un dígito, como el backend', () {
      expect(DireccionFormViewModel.tieneNumero('Hidalgo 12'), isTrue);
      expect(DireccionFormViewModel.tieneNumero('Calle 5 de Mayo'), isTrue);
      expect(DireccionFormViewModel.tieneNumero('Hidalgo'), isFalse);
      expect(DireccionFormViewModel.tieneNumero('Hidalgo S/N'), isFalse);
    });

    test('sin exigir número, el formulario a mano manda la calle como está',
        () async {
      final p = _armar();
      await p.form.cargarColonias();
      p.form.elegirColonia('Centro');

      final (guardada, error) = await p.form.guardar(
          alias: 'Casa', calle: 'Hidalgo', referencias: '', telefono: '');

      expect(error, isNull);
      expect(guardada, isNotNull);
      expect(p.api.llamo(ApiConstants.direcciones), isTrue);
    });

    test('corregir pasa al formulario y conserva la ubicación y la colonia',
        () async {
      final p = _armar(
          geocodificacion:
              _leida(calle: 'Hidalgo', numero: '12', colonia: 'Los Pinos'));
      await p.form.cargarColonias();
      await p.form.usarMiUbicacion();
      p.form
        ..elegirColonia(DireccionFormViewModel.coloniaFueraDeLista)
        ..corregir();

      expect(p.form.muestraTarjeta, isFalse);
      expect(p.form.vista, VistaDireccion.formulario);
      expect(p.form.conUbicacion, isTrue);
      expect(p.form.sinEnvio, isFalse);
    });
  });

  // Con la ubicación, una colonia de otra ciudad con el mismo nombre (el
  // «Centro» de Pachuca) contaba como colonia con envío. La ciudad con envío
  // es la de la dirección general del panel (contacto.direccion.ciudad).
  group('la ciudad con envío', () {
    ResultadoGeocodificacion enPachuca({String? municipio}) => _leida(
        calle: 'Hidalgo',
        numero: '12',
        colonia: 'Centro',
        ciudad: 'Pachuca de Soto',
        municipio: municipio);

    test('en la ciudad con envío reconoce la colonia y dice la ciudad',
        () async {
      final p = _armar(
          contacto: _contactoHuejutla,
          geocodificacion: _leida(calle: 'Hidalgo', numero: '12', colonia: 'Centro'));

      await p.form.usarMiUbicacion();

      expect(p.form.ciudadLeida, 'Huejutla de Reyes');
      expect(p.form.ciudadDeEnvio, 'Huejutla de Reyes');
      expect(p.form.fueraDeCiudad, isFalse);
      expect(p.form.colonia, 'Centro');
      expect(p.form.sinEnvio, isFalse);
      expect(p.form.tarifa, 40);
    });

    test('el «Centro» de otra ciudad no tiene envío, como una colonia fuera '
        'de la lista', () async {
      final p = _armar(contacto: _contactoHuejutla, geocodificacion: enPachuca());

      await p.form.usarMiUbicacion();

      expect(p.form.muestraTarjeta, isTrue);
      expect(p.form.ciudadLeida, 'Pachuca de Soto');
      expect(p.form.fueraDeCiudad, isTrue);
      expect(p.form.sinEnvio, isTrue);
      expect(p.form.colonia, isNull, reason: 'no es el «Centro» de la lista');
      expect(p.form.pideColonia, isFalse);
      expect(p.form.tarifa, isNull);
      expect(p.form.conUbicacion, isTrue);

      final (guardada, _) = await p.form.guardar(
          alias: 'Casa',
          calle: 'Hidalgo 12',
          referencias: '',
          telefono: '',
          exigeNumero: true);
      expect(guardada, isNull);
      expect(p.api.llamo(ApiConstants.direcciones), isFalse);
    });

    test('una colonia que el cliente ya eligió no hace de otra ciudad una con '
        'envío', () async {
      final p = _armar(contacto: _contactoHuejutla, geocodificacion: enPachuca());
      await p.form.cargarColonias();
      p.form.elegirColonia('Aviación Civil');

      await p.form.usarMiUbicacion();

      expect(p.form.fueraDeCiudad, isTrue);
      expect(p.form.sinEnvio, isTrue);
      expect(p.form.colonia, 'Aviación Civil', reason: 'no se le cambia');
    });

    test('la ciudad sale del panel: si Dirección captura otra, esa tiene envío',
        () async {
      final p = _armar(contacto: {
        'direccion': {
          'calle': 'Av. Revolución 100',
          'ciudad': 'Pachuca de Soto, Hidalgo',
        },
      }, geocodificacion: enPachuca());

      await p.form.usarMiUbicacion();

      expect(p.form.ciudadDeEnvio, 'Pachuca de Soto');
      expect(p.form.fueraDeCiudad, isFalse);
      expect(p.form.colonia, 'Centro');
      expect(p.form.sinEnvio, isFalse);
    });

    test('basta el municipio: una localidad de Huejutla tiene envío', () async {
      final p = _armar(
          contacto: _contactoHuejutla,
          geocodificacion: _leida(
              calle: 'Hidalgo',
              numero: '12',
              colonia: 'Centro',
              ciudad: 'Chililico',
              municipio: 'HUEJUTLA DE REYES'));

      await p.form.usarMiUbicacion();

      expect(p.form.ciudadLeida, 'Chililico');
      expect(p.form.fueraDeCiudad, isFalse);
      expect(p.form.colonia, 'Centro');
    });

    test('sin el panel ni una copia guardada, usa la ciudad de BusinessInfo',
        () async {
      final p = _armar(geocodificacion: enPachuca());

      await p.form.usarMiUbicacion();

      expect(p.form.ciudadDeEnvio, 'Huejutla de Reyes');
      expect(p.form.fueraDeCiudad, isTrue);
    });

    test('sin red usa la ciudad del último contacto guardado', () async {
      SharedPreferences.setMockInitialValues({
        'pierreposteria_contacto_v1': jsonEncode({
          'direccion': {'ciudad': 'Pachuca de Soto, Hidalgo'},
        }),
      });
      final p = _armar(geocodificacion: enPachuca());

      await p.form.usarMiUbicacion();

      expect(p.form.ciudadDeEnvio, 'Pachuca de Soto');
      expect(p.form.fueraDeCiudad, isFalse);
    });

    test('sin ciudad leída no da por buena la colonia: la pide', () async {
      final p = _armar(
          contacto: _contactoHuejutla,
          geocodificacion: _leida(
              calle: 'Hidalgo', numero: '12', colonia: 'Centro', ciudad: null));

      await p.form.usarMiUbicacion();

      expect(p.form.ciudadLeida, isNull);
      expect(p.form.fueraDeCiudad, isFalse);
      expect(p.form.colonia, isNull);
      expect(p.form.pideColonia, isTrue);
      expect(p.form.sinEnvio, isFalse);
    });

    test('«Corregir» desde otra ciudad vuelve al formulario sin el aviso',
        () async {
      final p = _armar(contacto: _contactoHuejutla, geocodificacion: enPachuca());
      await p.form.usarMiUbicacion();

      p.form.corregir();

      expect(p.form.vista, VistaDireccion.formulario);
      expect(p.form.fueraDeCiudad, isFalse);
      expect(p.form.sinEnvio, isFalse);
      expect(p.form.conUbicacion, isTrue);
    });

    test('mismaCiudad compara como las colonias y acepta el nombre corto', () {
      expect(mismaCiudad('Huejutla de Reyes', 'Huejutla de Reyes, Hidalgo'),
          isTrue);
      expect(mismaCiudad('HUEJUTLA', 'Huejutla de Reyes, Hgo.'), isTrue);
      expect(mismaCiudad('Pachuca de Soto', 'Huejutla de Reyes, Hidalgo'),
          isFalse);
      expect(mismaCiudad('Huejutlan', 'Huejutla de Reyes'), isFalse,
          reason: 'no es la misma palabra');
      expect(mismaCiudad('Reyes', 'Huejutla de Reyes'), isFalse);
      expect(nombreDeCiudad(' Huejutla de Reyes , Hidalgo'),
          'Huejutla de Reyes');
    });
  });

  group('si el teléfono no lee la dirección', () {
    test('queda el formulario normal y se guarda con lat y lng', () async {
      final desenlaces = [
        const ResultadoGeocodificacion(EstadoGeocodificacion.sinGeocodificador),
        const ResultadoGeocodificacion(EstadoGeocodificacion.sinResultado),
        const ResultadoGeocodificacion(EstadoGeocodificacion.fallo,
            tipoError: 'tiempo_agotado'),
      ];
      for (final leida in desenlaces) {
        final p = _armar(geocodificacion: leida);
        await p.form.cargarColonias();

        await p.form.usarMiUbicacion();
        final cuerpo = await _guardarAMano(p);

        final razon = '${leida.estado}';
        expect(p.form.muestraTarjeta, isFalse, reason: razon);
        expect(p.form.vista, VistaDireccion.formulario, reason: razon);
        expect(p.form.conUbicacion, isTrue, reason: razon);
        expect(p.form.estadoDireccion, leida.estado, reason: razon);
        expect(p.form.avisoUbicacion, contains('no pudimos leer la dirección'),
            reason: razon);
        expect(cuerpo?['lat'], 21.14, reason: razon);
        expect(cuerpo?['lng'], -98.42, reason: razon);
      }
    });

    test('si lee solo la colonia, no hay tarjeta pero la colonia queda elegida',
        () async {
      final p = _armar(geocodificacion: _leida(colonia: 'centro'));
      await p.form.cargarColonias();

      await p.form.usarMiUbicacion();

      expect(p.form.muestraTarjeta, isFalse);
      expect(p.form.calleDetectada, isNull);
      expect(p.form.colonia, 'Centro');
      expect(p.form.conUbicacion, isTrue);
    });
  });

  group('normalizarColonia', () {
    test('compara como el backend: minúsculas, sin acentos, un espacio', () {
      expect(normalizarColonia('  Aviación   Civil '), 'aviacion civil');
      expect(normalizarColonia('ÁÉÍÓÚ'), 'aeiou');
      expect(normalizarColonia('Peña'), 'pena');
      expect(normalizarColonia('Güemes'), 'guemes');
      expect(normalizarColonia('1ro. de Mayo'), '1ro. de mayo');
      expect(normalizarColonia('Centro\t\nNorte'), 'centro norte');
    });

    test('coloniaDeLaLista devuelve el nombre de la lista', () async {
      final p = _armar();
      await p.form.cargarColonias();

      expect(p.form.coloniaDeLaLista('AVIACIÓN CIVIL')?.colonia,
          'Aviación Civil');
      expect(p.form.coloniaDeLaLista('Los Pinos'), isNull);
      expect(p.form.coloniaDeLaLista(null), isNull);
    });
  });

  group('lo que va a Sentry', () {
    test('un fallo de la ubicación lleva la etapa y el tipo, y no busca la '
        'dirección', () async {
      final p = _armar(
          ubicacion: const ResultadoUbicacion(EstadoUbicacion.fallo,
              tipoError: 'tiempo_agotado'));

      await p.form.usarMiUbicacion();

      expect(p.monitor.fallos, [('ubicacion', 'tiempo_agotado')]);
      expect(p.geo.consultas, isEmpty);
    });

    test('un fallo sin tipo se registra como «otro»', () async {
      final p =
          _armar(ubicacion: const ResultadoUbicacion(EstadoUbicacion.fallo));

      await p.form.usarMiUbicacion();

      expect(p.monitor.fallos, [('ubicacion', 'otro')]);
    });

    test('un fallo del geocodificador se registra en la etapa «direccion»',
        () async {
      final p = _armar(
          geocodificacion: const ResultadoGeocodificacion(
              EstadoGeocodificacion.fallo,
              tipoError: 'plataforma_IO'));

      await p.form.usarMiUbicacion();

      expect(p.monitor.fallos, [('direccion', 'plataforma_IO')]);
    });

    test('los demás desenlaces no registran nada', () async {
      final ubicaciones = [
        _aqui,
        const ResultadoUbicacion(EstadoUbicacion.servicioApagado),
        const ResultadoUbicacion(EstadoUbicacion.sinPermiso),
        const ResultadoUbicacion(EstadoUbicacion.sinPermisoParaSiempre),
        const ResultadoUbicacion(EstadoUbicacion.aproximada),
      ];
      for (final ubicacion in ubicaciones) {
        final p = _armar(ubicacion: ubicacion);
        await p.form.usarMiUbicacion();
        expect(p.monitor.fallos, isEmpty, reason: '${ubicacion.estado}');
      }
      for (final leida in [
        const ResultadoGeocodificacion(EstadoGeocodificacion.sinGeocodificador),
        const ResultadoGeocodificacion(EstadoGeocodificacion.sinResultado),
      ]) {
        final p = _armar(geocodificacion: leida);
        await p.form.usarMiUbicacion();
        expect(p.monitor.fallos, isEmpty, reason: '${leida.estado}');
      }
    });
  });

  test('con la ubicación apagada ofrece activarla y abre sus ajustes',
      () async {
    final p = _armar(
        ubicacion: const ResultadoUbicacion(EstadoUbicacion.servicioApagado));

    await p.form.usarMiUbicacion();
    await p.form.abrirAjustesDeUbicacion();

    expect(p.form.ofreceActivarUbicacion, isTrue);
    expect(p.form.ofreceAjustes, isFalse);
    expect(p.form.conUbicacion, isFalse);
    expect(p.geo.consultas, isEmpty);
    expect(p.ubicador.ajustesDeUbicacion, 1);
    expect(p.ubicador.ajustes, 0);
  });

  test('rellenar no pisa lo que el cliente escribió', () {
    expect(DireccionFormViewModel.rellenar('Juárez 4', 'Hidalgo 12'),
        'Juárez 4');
    expect(DireccionFormViewModel.rellenar('', 'Hidalgo 12'), 'Hidalgo 12');
    expect(DireccionFormViewModel.rellenar('   ', 'Hidalgo 12'), 'Hidalgo 12');
    expect(DireccionFormViewModel.rellenar('Juárez 4', null), 'Juárez 4');
    expect(DireccionFormViewModel.rellenar('', null), '');
  });

  test('sin usar la ubicación se guarda igual, sin coordenadas', () async {
    final p = _armar();

    final cuerpo = await _guardarAMano(p);

    expect(p.form.avisoUbicacion, isNull);
    expect(cuerpo!.containsKey('lat'), isFalse);
    expect(cuerpo.containsKey('lng'), isFalse);
    expect(p.geo.consultas, isEmpty);
  });

  test('cada desenlace sin ubicación tiene su aviso y no manda coordenadas',
      () async {
    final avisos = {
      EstadoUbicacion.servicioApagado: 'Activa la ubicación',
      EstadoUbicacion.sinPermiso: 'Sin permiso de ubicación',
      EstadoUbicacion.sinPermisoParaSiempre: 'Puedes darlo en Ajustes',
      EstadoUbicacion.aproximada: 'solo la ubicación aproximada',
      EstadoUbicacion.fallo: 'No pudimos leer tu ubicación',
    };
    for (final MapEntry(key: estado, value: aviso) in avisos.entries) {
      final p = _armar(ubicacion: ResultadoUbicacion(estado));

      await p.form.usarMiUbicacion();
      final cuerpo = await _guardarAMano(p);

      expect(p.form.estadoUbicacion, estado);
      expect(p.form.avisoUbicacion, contains(aviso), reason: '$estado');
      expect(p.form.muestraTarjeta, isFalse, reason: '$estado');
      expect(cuerpo!.containsKey('lat'), isFalse, reason: '$estado');
      expect(p.geo.consultas, isEmpty, reason: '$estado');
      expect(
        p.form.ofreceAjustes,
        estado == EstadoUbicacion.sinPermisoParaSiempre ||
            estado == EstadoUbicacion.aproximada,
        reason: '$estado',
      );
      expect(
        p.form.ofreceActivarUbicacion,
        estado == EstadoUbicacion.servicioApagado,
        reason: '$estado',
      );
    }
  });

  test('mientras lee no vuelve a pedirla, y abre los Ajustes', () async {
    final p = _armar(
        ubicacion:
            const ResultadoUbicacion(EstadoUbicacion.sinPermisoParaSiempre));

    final primera = p.form.usarMiUbicacion();
    expect(p.form.ubicando, isTrue);
    await p.form.usarMiUbicacion();
    await primera;
    await p.form.abrirAjustes();

    expect(p.ubicador.lecturas, 1);
    expect(p.form.ubicando, isFalse);
    expect(p.ubicador.ajustes, 1);
  });

  test('si el formulario se cierra mientras lee, no avisa', () async {
    final p = _armar();
    var avisos = 0;
    p.form.addListener(() => avisos++);

    final lectura = p.form.usarMiUbicacion();
    p.form.dispose();
    await lectura;

    expect(avisos, 1, reason: 'solo el aviso de que empezó a leer');
    expect(p.geo.consultas, isEmpty);
  });

  test('si se cierra mientras busca la dirección, tampoco avisa', () async {
    final p = _armar();
    final pendiente = Completer<ResultadoGeocodificacion>();
    p.geo.pendiente = pendiente;
    var avisos = 0;
    p.form.addListener(() => avisos++);

    final lectura = p.form.usarMiUbicacion();
    while (p.geo.consultas.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    p.form.dispose();
    pendiente.complete(_leida(calle: 'Hidalgo', numero: '12'));
    await lectura;

    expect(avisos, 1, reason: 'solo el aviso de que empezó a leer');
    expect(p.form.muestraTarjeta, isFalse);
  });
}
