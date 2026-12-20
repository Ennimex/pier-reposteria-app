// test/widget/checkout/direccion_ubicacion_test.dart — #227: «Usar mi
// ubicación actual» en la hoja de dirección. Antes de pedir la ubicación la
// hoja explica para qué; con la dirección que lee el teléfono propone la
// tarjeta «¿Entregamos aquí?» y pide solo lo que falta, sin borrar lo que el
// cliente ya escribió. Ubicador, geocodificador y monitor son falsos; la
// hoja se abre como en la app, en una hoja modal.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/monitoreo.dart';
import 'package:pier_reposteria/data/repositories/configuracion_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/direcciones_repository_remote.dart';
import 'package:pier_reposteria/data/services/geocodificador_service.dart';
import 'package:pier_reposteria/data/services/ubicacion_service.dart';
import 'package:pier_reposteria/domain/models/direccion_model.dart';
import 'package:pier_reposteria/ui/checkout/view_model/direccion_form_view_model.dart';
import 'package:pier_reposteria/ui/checkout/widgets/direccion_form_sheet.dart';
import 'package:pier_reposteria/ui/core/ui/explicacion_permiso.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

class _UbicadorFalso implements Ubicador {
  _UbicadorFalso(this.resultado);

  final ResultadoUbicacion resultado;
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

  final ResultadoGeocodificacion resultado;
  int lecturas = 0;

  @override
  Future<ResultadoGeocodificacion> direccionEn(double lat, double lng) async {
    lecturas++;
    return resultado;
  }
}

class _MonitorFalso implements MonitorDeUbicacion {
  final fallos = <(String, String)>[];

  @override
  void fallo(String etapa, String tipo) => fallos.add((etapa, tipo));
}

const _aqui =
    ResultadoUbicacion(EstadoUbicacion.lista, lat: 21.14, lng: -98.42);

ResultadoGeocodificacion _leida({
  String? calle = 'Hidalgo',
  String? numero = '12',
  String? colonia = 'Centro',
  String? ciudad = 'Huejutla de Reyes',
}) =>
    ResultadoGeocodificacion(
      EstadoGeocodificacion.lista,
      direccion: DireccionDetectada(
          calle: calle, numero: numero, colonia: colonia, ciudad: ciudad),
    );

FakeApiClient _api() => FakeApiClient()
  // La dirección general del panel: la ciudad con envío.
  ..responder(ApiConstants.configuracionSeccion('contacto'), {
    'success': true,
    'config': {
      'direccion': {
        'calle': 'Calle Allende, Col. Tahuizan',
        'ciudad': 'Huejutla de Reyes, Hidalgo',
      },
    },
  })
  ..responder(ApiConstants.zonasColonias, {
    'success': true,
    'colonias': [
      {'colonia': 'Centro', 'tarifa': '40.00'},
      {'colonia': 'Aviación Civil', 'tarifa': '0.00'},
    ],
  })
  ..responder(ApiConstants.direcciones, {
    'success': true,
    'direccion': {'id': 7, 'alias': 'Casa', 'colonia': 'Centro'},
  });

/// Lo que se ve desde fuera de la hoja.
class _Hoja {
  _Hoja(this.ubicador, this.geocodificador);

  final FakeApiClient api = _api();
  final _UbicadorFalso ubicador;
  final _GeocodificadorFalso geocodificador;
  final monitor = _MonitorFalso();
  DireccionCliente? guardada;
  bool cerrada = false;
  int recoger = 0;

  Map<String, dynamic>? get cuerpo => api.ultima(ApiConstants.direcciones)?.body;
}

Future<_Hoja> _abrir(
  WidgetTester tester, {
  ResultadoUbicacion ubicacion = _aqui,
  ResultadoGeocodificacion? leida,
}) async {
  // El tamaño del Samsung de pruebas (360 × 760 dp aprox.).
  tester.view.physicalSize = const Size(1080, 2280);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final hoja = _Hoja(
    _UbicadorFalso(ubicacion),
    _GeocodificadorFalso(leida ?? _leida()),
  );
  await tester.pumpApp(
    Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () async {
              hoja.guardada = await showModalBottomSheet<DireccionCliente>(
                context: context,
                isScrollControlled: true,
                builder: (_) => DireccionFormSheet(
                  viewModel: DireccionFormViewModel(
                    repo: DireccionesRepositoryRemote(api: hoja.api),
                    configuracion: ConfiguracionRepositoryRemote(api: hoja.api),
                    ubicador: hoja.ubicador,
                    geocodificador: hoja.geocodificador,
                    monitor: hoja.monitor,
                  ),
                  alPreferirRecoger: () => hoja.recoger++,
                ),
              );
              hoja.cerrada = true;
            },
            child: const Text('Abrir'),
          ),
        ),
      ),
    ),
    api: hoja.api,
  );
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return hoja;
}

Future<void> _tocar(WidgetTester tester, Finder objetivo) async {
  await tester.ensureVisible(objetivo);
  await tester.pumpAndSettle();
  await tester.tap(objetivo);
  await tester.pumpAndSettle();
}

Future<void> _escribir(WidgetTester tester, String pista, String texto) async {
  final campo = find.widgetWithText(TextField, pista);
  await tester.ensureVisible(campo);
  await tester.enterText(campo, texto);
  await tester.pumpAndSettle();
}

/// «Usar mi ubicación actual» y «Continuar» en la explicación.
Future<void> _usarUbicacion(WidgetTester tester) async {
  await _tocar(tester, find.text('Usar mi ubicación actual'));
  await _tocar(tester, find.text('Continuar'));
}

/// Elige [opcion] en la lista de colonias (la del menú, no la del botón).
Future<void> _elegirColonia(WidgetTester tester, String opcion) async {
  await _tocar(tester, find.byType(DropdownButton<String>));
  await tester.tap(find.text(opcion).last);
  await tester.pumpAndSettle();
}

List<String> _textos(WidgetTester tester) => tester
    .widgetList<TextField>(find.byType(TextField))
    .map((campo) => campo.controller?.text ?? '')
    .toList();

bool _elegido(WidgetTester tester, String alias) =>
    tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, alias)).selected;

void main() {
  testWidgets('explica para qué y, con todo leído, se guarda con un toque',
      (tester) async {
    final hoja = await _abrir(tester);

    await _tocar(tester, find.text('Usar mi ubicación actual'));
    expect(find.text(ExplicacionDePermiso.ubicacion.titulo), findsOneWidget);
    expect(find.text(ExplicacionDePermiso.ubicacion.mensaje), findsOneWidget);
    expect(hoja.ubicador.lecturas, 0, reason: 'todavía no se pide el permiso');
    await _tocar(tester, find.text('Continuar'));

    expect(find.text('¿Entregamos aquí?'), findsOneWidget);
    expect(find.text('Hidalgo 12'), findsOneWidget);
    expect(find.text('Centro'), findsOneWidget);
    expect(find.text(r'Envío: $40 MXN'), findsOneWidget);
    expect(_elegido(tester, 'Casa'), isTrue);

    await _tocar(tester, find.text('Guardar dirección'));

    expect(hoja.cuerpo?['alias'], 'Casa');
    expect(hoja.cuerpo?['calle_numero'], 'Hidalgo 12');
    expect(hoja.cuerpo?['colonia'], 'Centro');
    expect(hoja.cuerpo?['lat'], 21.14);
    expect(hoja.cuerpo?['lng'], -98.42);
    expect(hoja.guardada, isNotNull);
    expect(hoja.monitor.fallos, isEmpty);
  });

  testWidgets('sin número la tarjeta lo pide y lo junta con la calle',
      (tester) async {
    final hoja = await _abrir(tester, leida: _leida(numero: null));
    await _usarUbicacion(tester);

    expect(find.text('Hidalgo'), findsOneWidget);
    expect(find.textContaining('Falta el número'), findsOneWidget);
    await _tocar(tester, find.text('Guardar dirección'));
    expect(find.text(DireccionFormViewModel.faltaNumero), findsOneWidget);
    expect(hoja.cuerpo, isNull, reason: 'sin número no se manda nada');

    await _escribir(tester, 'Número (exterior e interior)', '12 int 3');
    await _tocar(tester, find.text('Guardar dirección'));

    expect(hoja.cuerpo?['calle_numero'], 'Hidalgo 12 int 3');
    expect(hoja.guardada, isNotNull);
  });

  testWidgets('si la colonia no coincide, la pide; elegida se guarda',
      (tester) async {
    final hoja = await _abrir(tester, leida: _leida(colonia: 'Pemex'));
    await _usarUbicacion(tester);

    expect(find.textContaining('No encontramos «Pemex»'), findsOneWidget);
    await _elegirColonia(tester, r'Aviación Civil  ·  $0.00 envío');
    expect(find.text(r'Envío: $0 MXN'), findsOneWidget);
    await _tocar(tester, find.text('Guardar dirección'));

    expect(hoja.cuerpo?['colonia'], 'Aviación Civil');
    expect(hoja.cuerpo?['lat'], 21.14);
  });

  testWidgets('sin envío a su colonia lo dice y ofrece recoger en sucursal',
      (tester) async {
    final hoja = await _abrir(tester, leida: _leida(colonia: 'Pemex'));
    await _usarUbicacion(tester);

    await _elegirColonia(tester, 'Mi colonia no está en la lista');

    expect(find.textContaining('No tenemos envío a domicilio'), findsOneWidget);
    expect(find.text('Guardar dirección'), findsNothing);
    await _tocar(tester, find.text('Recoger en sucursal'));

    expect(hoja.recoger, 1);
    expect(hoja.cerrada, isTrue);
    expect(hoja.guardada, isNull);
    expect(hoja.cuerpo, isNull);
  });

  testWidgets('la tarjeta muestra la ciudad que leyó el teléfono',
      (tester) async {
    await _abrir(tester);
    await _usarUbicacion(tester);

    expect(find.text('Centro'), findsOneWidget);
    expect(find.text('Huejutla de Reyes'), findsOneWidget);
    expect(find.text(r'Envío: $40 MXN'), findsOneWidget);
    expect(find.text('Guardar dirección'), findsOneWidget);
  });

  // El «Centro» de Pachuca se llama como una colonia con envío de Huejutla.
  testWidgets('en otra ciudad, aunque la colonia se llame igual, dice que no '
      'hay envío y ofrece recoger en sucursal', (tester) async {
    final hoja =
        await _abrir(tester, leida: _leida(ciudad: 'Pachuca de Soto'));
    await _usarUbicacion(tester);

    expect(find.text('¿Entregamos aquí?'), findsOneWidget);
    expect(find.text('Hidalgo 12'), findsOneWidget);
    expect(find.text('Centro'), findsOneWidget);
    expect(find.text('Pachuca de Soto'), findsOneWidget);
    expect(
        find.text('Solo entregamos a domicilio en Huejutla de Reyes. '
            'Puedes recoger tu pedido en sucursal.'),
        findsOneWidget);
    expect(find.textContaining('Envío:'), findsNothing);
    expect(find.byType(DropdownButton<String>), findsNothing);
    expect(find.text('Guardar dirección'), findsNothing);

    await _tocar(tester, find.text('Recoger en sucursal'));

    expect(hoja.recoger, 1);
    expect(hoja.cerrada, isTrue);
    expect(hoja.guardada, isNull);
    expect(hoja.cuerpo, isNull);
  });

  testWidgets('sin la ciudad leída, la tarjeta pide confirmar la colonia',
      (tester) async {
    final hoja = await _abrir(tester, leida: _leida(ciudad: null));
    await _usarUbicacion(tester);

    expect(find.text('Confirma tu colonia en la lista de envío.'),
        findsOneWidget);
    await _elegirColonia(tester, r'Centro  ·  $40.00 envío');
    await _tocar(tester, find.text('Guardar dirección'));

    expect(hoja.cuerpo?['colonia'], 'Centro');
  });

  testWidgets('lo escrito se queda y «Corregir» abre el formulario lleno',
      (tester) async {
    final hoja = await _abrir(tester);
    await _escribir(tester, 'Alias (Casa, Trabajo…)', 'Casa de mamá');
    await _escribir(tester, 'Referencias (opcional)', 'Portón azul');
    await _usarUbicacion(tester);

    // La calle estaba vacía y se llenó; el alias escrito se quedó.
    expect(find.text('Hidalgo 12'), findsOneWidget);
    expect(_elegido(tester, 'Otro'), isTrue);
    expect(_textos(tester), containsAll(['Casa de mamá', 'Portón azul']));

    await _tocar(tester, find.text('Corregir'));

    expect(find.text('¿Entregamos aquí?'), findsNothing);
    expect(find.text('Ubicación agregada'), findsOneWidget);
    expect(_textos(tester),
        containsAll(['Casa de mamá', 'Hidalgo 12', 'Portón azul']));
    await _tocar(tester, find.text('Guardar dirección'));

    expect(hoja.cuerpo?['alias'], 'Casa de mamá');
    expect(hoja.cuerpo?['calle_numero'], 'Hidalgo 12');
    expect(hoja.cuerpo?['colonia'], 'Centro');
    expect(hoja.cuerpo?['referencias'], 'Portón azul');
    expect(hoja.cuerpo?['lat'], 21.14);
  });

  testWidgets('si el cliente ya escribió la calle, la tarjeta no la cambia',
      (tester) async {
    await _abrir(tester);
    await _escribir(tester, 'Calle y número, interior', 'Morelos 5');
    await _usarUbicacion(tester);

    expect(find.text('¿Entregamos aquí?'), findsOneWidget);
    expect(find.text('Morelos 5'), findsOneWidget);
    expect(find.text('Hidalgo 12'), findsNothing);
    expect(find.textContaining('Falta el número'), findsNothing);
  });

  testWidgets('con «Trabajo» y «Otro» el alias es el elegido',
      (tester) async {
    final hoja = await _abrir(tester);
    await _usarUbicacion(tester);

    await _tocar(tester, find.widgetWithText(ChoiceChip, 'Trabajo'));
    expect(_elegido(tester, 'Trabajo'), isTrue);
    await _tocar(tester, find.widgetWithText(ChoiceChip, 'Otro'));
    await _escribir(tester, 'Alias (Casa de mamá, Oficina…)', 'PRUEBA');
    await _tocar(tester, find.text('Guardar dirección'));

    expect(hoja.cuerpo?['alias'], 'PRUEBA');
  });

  testWidgets('sin geocodificador queda el formulario y guarda con lat y lng',
      (tester) async {
    final hoja = await _abrir(tester,
        leida: const ResultadoGeocodificacion(
            EstadoGeocodificacion.sinGeocodificador));
    await _usarUbicacion(tester);

    expect(find.text('¿Entregamos aquí?'), findsNothing);
    expect(find.textContaining('no pudimos leer la dirección'), findsOneWidget);
    await _escribir(tester, 'Alias (Casa, Trabajo…)', 'Casa');
    await _escribir(tester, 'Calle y número, interior', 'Hidalgo 12');
    await _elegirColonia(tester, r'Centro  ·  $40.00 envío');
    await _tocar(tester, find.text('Guardar dirección'));

    expect(hoja.cuerpo?['colonia'], 'Centro');
    expect(hoja.cuerpo?['lat'], 21.14);
    expect(hoja.cuerpo?['lng'], -98.42);
  });

  testWidgets('con la ubicación apagada ofrece «Activar ubicación»',
      (tester) async {
    final hoja = await _abrir(tester,
        ubicacion: const ResultadoUbicacion(EstadoUbicacion.servicioApagado));
    await _usarUbicacion(tester);

    expect(find.textContaining('Activa la ubicación del teléfono'),
        findsOneWidget);
    await _tocar(tester, find.text('Activar ubicación'));

    expect(hoja.ubicador.ajustesDeUbicacion, 1);
    expect(hoja.geocodificador.lecturas, 0);
    expect(hoja.monitor.fallos, isEmpty);
  });

  testWidgets('si no se pudo leer la ubicación, a Sentry va solo el tipo',
      (tester) async {
    final hoja = await _abrir(tester,
        ubicacion: const ResultadoUbicacion(EstadoUbicacion.fallo,
            tipoError: 'tiempo_agotado'));
    await _usarUbicacion(tester);

    expect(find.textContaining('No pudimos leer tu ubicación'), findsOneWidget);
    expect(hoja.monitor.fallos, [('ubicacion', 'tiempo_agotado')]);
  });

  testWidgets('con «Ahora no» no se pide el permiso', (tester) async {
    final hoja = await _abrir(tester);

    await _tocar(tester, find.text('Usar mi ubicación actual'));
    await _tocar(tester, find.text('Ahora no'));

    expect(hoja.ubicador.lecturas, 0);
    expect(find.text('Usar mi ubicación actual'), findsOneWidget);
  });

  testWidgets('negado para siempre ofrece abrir los Ajustes', (tester) async {
    final hoja = await _abrir(tester,
        ubicacion:
            const ResultadoUbicacion(EstadoUbicacion.sinPermisoParaSiempre));
    await _usarUbicacion(tester);

    expect(find.textContaining('Puedes darlo en Ajustes'), findsOneWidget);
    await _tocar(tester, find.text('Abrir Ajustes'));
    expect(hoja.ubicador.ajustes, 1);
  });

  testWidgets('con solo la ubicación aproximada avisa y ofrece los Ajustes',
      (tester) async {
    final hoja = await _abrir(tester,
        ubicacion: const ResultadoUbicacion(EstadoUbicacion.aproximada));
    await _usarUbicacion(tester);

    expect(
      find.textContaining('solo la ubicación aproximada'),
      findsOneWidget,
    );
    // Sigue sin coordenadas: el botón vuelve a ofrecer la ubicación.
    expect(find.text('Usar mi ubicación actual'), findsOneWidget);
    await _tocar(tester, find.text('Abrir Ajustes'));
    expect(hoja.ubicador.ajustes, 1);
  });
}
