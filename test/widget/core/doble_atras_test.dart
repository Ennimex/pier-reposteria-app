// test/widget/core/doble_atras_test.dart — «Presiona atrás otra vez para
// salir» en la raíz de cada rol (#412). El botón atrás de Android se simula
// con tester.binding.handlePopRoute(); salir de la app es la llamada
// SystemNavigator.pop, que aquí se cuenta en vez de cerrar nada.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/ui/comandas/widgets/agenda_comandas_screen.dart';
import 'package:pier_reposteria/ui/core/state/navigation_provider.dart';
import 'package:pier_reposteria/ui/core/ui/doble_atras_para_salir.dart';
import 'package:pier_reposteria/ui/home/widgets/home_screen.dart';
import 'package:pier_reposteria/ui/main/widgets/main_screen.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/repartidor_main_screen.dart';
import 'package:provider/provider.dart';

import '../../fakes/comandas_json.dart';
import '../../fakes/entregas_json.dart';
import '../../fakes/fake_api_client.dart';
import '../../helpers/montar_comandas.dart';
import '../../helpers/montar_repartidor.dart';
import '../../helpers/pump_app.dart';

/// Cuenta las veces que la app pidió salir (SystemNavigator.pop).
int Function() _contarSalidas(WidgetTester tester) {
  var salidas = 0;
  final mensajero = tester.binding.defaultBinaryMessenger
    ..setMockMethodCallHandler(SystemChannels.platform, (llamada) async {
      if (llamada.method == 'SystemNavigator.pop') salidas++;
      return null;
    });
  addTearDown(
    () => mensajero.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return () => salidas;
}

/// El botón atrás de Android, y deja correr la animación.
Future<void> _atras(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Deja pasar la ventana del segundo atrás (y el aviso).
Future<void> _esperarVentana(WidgetTester tester) async {
  await tester.pump(DobleAtrasParaSalir.ventana);
  await tester.pump(const Duration(milliseconds: 500));
}

final Finder _aviso = find.text(DobleAtrasParaSalir.aviso);

FakeApiClient _backendCliente() => FakeApiClient(
  respuestas: {
    ApiConstants.productos: {
      'success': true,
      'productos': <Map<String, dynamic>>[],
    },
    ApiConstants.promocionesActivas: {
      'success': true,
      'promociones': <Map<String, dynamic>>[],
    },
    ApiConstants.categorias: {
      'success': true,
      'categorias': <Map<String, dynamic>>[],
    },
    ApiConstants.filtros: {'success': true, 'filtros': <String, dynamic>{}},
    ApiConstants.configuracionSeccion('personalizacion'): {
      'success': true,
      'config': <String, dynamic>{},
    },
    ApiConstants.carrito: {
      'success': true,
      'carrito': {'items': <Map<String, dynamic>>[]},
    },
  },
);

Future<void> _montarCliente(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(1440, 3040)
    ..devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
  await tester.pumpApp(const MainScreen(), api: _backendCliente());
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

Future<void> _desmontar(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 1));
}

int _pestana(WidgetTester tester) => tester
    .element(find.byType(MainScreen))
    .read<NavigationProvider>()
    .selectedIndex;

void main() {
  group('Cliente', () {
    testWidgets('desde un detalle abierto en Inicio, atrás regresa a Inicio '
        'sin aviso', (tester) async {
      final salidas = _contarSalidas(tester);
      await _montarCliente(tester);
      Navigator.of(tester.element(find.byType(HomeScreen)))
          .push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  const Scaffold(body: Center(child: Text('Detalle'))),
            ),
          )
          .ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Detalle'), findsOneWidget);

      await _atras(tester);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Detalle'), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(_aviso, findsNothing);
      expect(salidas(), 0);
      await _desmontar(tester);
    });

    testWidgets('desde otra pestaña, atrás va a Inicio', (tester) async {
      final salidas = _contarSalidas(tester);
      await _montarCliente(tester);
      tester
          .element(find.byType(MainScreen))
          .read<NavigationProvider>()
          .setSelectedIndex(1);
      await tester.pump(const Duration(milliseconds: 600));

      await _atras(tester);
      expect(_pestana(tester), 0);
      expect(_aviso, findsNothing);
      expect(salidas(), 0);
      await _desmontar(tester);
    });

    testWidgets('en Inicio, el primer atrás muestra el aviso y el segundo, '
        'dentro de 2 s, llama a SystemNavigator.pop', (tester) async {
      final salidas = _contarSalidas(tester);
      await _montarCliente(tester);

      await _atras(tester);
      expect(_aviso, findsOneWidget);
      expect(salidas(), 0);

      await _atras(tester);
      expect(salidas(), 1);
      await _esperarVentana(tester);
      await _desmontar(tester);
    });

    testWidgets('si pasan los 2 s, vuelve a pedir dos', (tester) async {
      final salidas = _contarSalidas(tester);
      await _montarCliente(tester);

      await _atras(tester);
      await _esperarVentana(tester);
      expect(_aviso, findsNothing, reason: 'el aviso dura la ventana');

      await _atras(tester);
      expect(salidas(), 0);
      expect(_aviso, findsOneWidget);
      await _esperarVentana(tester);
      await _desmontar(tester);
    });

    testWidgets('con un diálogo abierto, atrás primero lo cierra', (
      tester,
    ) async {
      final salidas = _contarSalidas(tester);
      await _montarCliente(tester);
      showDialog<void>(
        context: tester.element(find.byType(HomeScreen)),
        builder: (_) => const AlertDialog(title: Text('¿Seguro?')),
      ).ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('¿Seguro?'), findsOneWidget);

      await _atras(tester);
      expect(find.text('¿Seguro?'), findsNothing);
      expect(_aviso, findsNothing);
      expect(salidas(), 0);
      await _desmontar(tester);
    });

    testWidgets('una hoja abierta en la pestaña se cierra aunque corra la '
        'ventana, y el siguiente atrás vuelve a avisar', (tester) async {
      final salidas = _contarSalidas(tester);
      await _montarCliente(tester);
      await _atras(tester);
      expect(_aviso, findsOneWidget);

      showModalBottomSheet<void>(
        context: tester.element(find.byType(HomeScreen)),
        builder: (_) => const SizedBox(height: 200, child: Text('Hoja')),
      ).ignore();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Hoja'), findsOneWidget);

      await _atras(tester);
      expect(find.text('Hoja'), findsNothing);
      expect(salidas(), 0, reason: 'el atrás era para la hoja');

      await _atras(tester);
      expect(salidas(), 0, reason: 'la hoja cerró la ventana: vuelve a avisar');
      expect(_aviso, findsOneWidget);
      await _esperarVentana(tester);
      await _desmontar(tester);
    });
  });

  group('Repartidor', () {
    testWidgets('en Historial, atrás regresa a Entregas; ahí avisa y luego '
        'sale', (tester) async {
      final salidas = _contarSalidas(tester);
      await abrirPanelRepartidor(tester, BackendEntregas());
      await irAPestana(tester, 'Historial');

      await _atras(tester);
      final barra = tester.widget<BottomNavigationBar>(
        find.byType(BottomNavigationBar),
      );
      expect(barra.currentIndex, 0);
      expect(_aviso, findsNothing);

      await _atras(tester);
      expect(_aviso, findsOneWidget);
      expect(salidas(), 0);
      await _atras(tester);
      expect(salidas(), 1);
      await _esperarVentana(tester);
      expect(find.byType(RepartidorMainScreen), findsOneWidget);
    });
  });

  group('Personal', () {
    FakeApiClient backend() {
      final agenda = agendaJson([comandaJson()]);
      return FakeApiClient(
        respuestas: {
          for (final vista in ['proximas', 'activas', 'entregadas', 'canceladas'])
            '/comandas?vista=$vista': agenda,
        },
      );
    }

    testWidgets('en otra vista, atrás regresa a «Próximos 15 días»; ahí '
        'avisa y luego sale', (tester) async {
      final salidas = _contarSalidas(tester);
      await montarComandas(
        tester,
        backend(),
        pantalla: const AgendaComandasScreen(),
        rol: 'gerencia',
      );
      // Los chips de las vistas se recorren de lado
      await tester.ensureVisible(find.text('Entregadas'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Entregadas'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, 'Entregadas'),
        ).selected,
        isTrue,
      );

      await _atras(tester);
      await tester.pumpAndSettle();
      expect(
        tester.widget<ChoiceChip>(
          find.widgetWithText(ChoiceChip, 'Próximos 15 días'),
        ).selected,
        isTrue,
      );
      expect(_aviso, findsNothing);

      await _atras(tester);
      expect(_aviso, findsOneWidget);
      expect(salidas(), 0);
      await _atras(tester);
      expect(salidas(), 1);
      await _esperarVentana(tester);
    });
  });
}
