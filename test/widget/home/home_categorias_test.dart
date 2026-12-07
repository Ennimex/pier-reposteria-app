// test/widget/home/home_categorias_test.dart — la fila de categorías del
// Inicio con las fuentes de la app y las 5 categorías que hoy manda el
// servidor, a 360 dp (los teléfonos más angostos) y a 411 dp (el Samsung de
// pruebas), con la letra al 100 % y al 200 %: no se desborda, cada nombre se
// lee completo, la de la orilla se asoma (así se nota que la fila sigue) y,
// arrastrándola con el dedo, la última queda entera en la pantalla y abre el
// catálogo con su categoría. Cuando llegan las del servidor en lugar de las
// de respaldo, la fila no cambia de alto y nada brinca. Cada una lleva el
// ícono de su nombre.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/ui/core/state/navigation_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/core/ui/icono_categoria.dart';
import 'package:pier_reposteria/ui/home/view_model/home_view_model.dart';
import 'package:pier_reposteria/ui/home/widgets/home_encabezado.dart';
import 'package:provider/provider.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/fuentes_reales.dart';

/// Las que manda hoy el servidor, en su orden.
const List<String> _delServidor = [
  'Repostería',
  'Porciones individuales',
  'Galletas y panadería',
  'Cafetería',
  'Productos de temporada',
];

/// Lo que sigue debajo de la fila en la pantalla.
const Key _debajo = Key('debajo');

/// La fila que se recorre de lado.
final Finder _fila = find.descendant(
  of: find.byType(HomeCategorias),
  matching: find.byWidgetPredicate((widget) =>
      widget is Scrollable &&
      axisDirectionToAxis(widget.axisDirection) == Axis.horizontal),
);

/// Lo que se toca de una categoría (su círculo y su nombre).
Finder _categoria(String nombre) => find
    .ancestor(of: find.text(nombre), matching: find.byType(GestureDetector))
    .first;

/// La fila dentro de una lista vertical, como en el Inicio, con algo debajo.
/// Devuelve la navegación, para ver a dónde lleva tocar una categoría, y los
/// nombres: cambiarlos reconstruye la fila en su lugar, como cuando llegan
/// las del servidor.
Future<({NavigationProvider navegacion, ValueNotifier<List<String>> nombres})>
    _montar(
  WidgetTester tester, {
  required double ancho,
  required double escala,
  List<String> nombres = _delServidor,
}) async {
  tester.view.physicalSize = Size(ancho, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final lista = ValueNotifier<List<String>>(nombres);
  addTearDown(lista.dispose);
  late NavigationProvider navegacion;
  await tester.pumpWidget(MultiProvider(
    providers: dependencias(FakeApiClient()),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, hijo) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(escala)),
        child: hijo!,
      ),
      home: Scaffold(
        body: Builder(builder: (context) {
          navegacion = context.read<NavigationProvider>();
          return ValueListenableBuilder<List<String>>(
            valueListenable: lista,
            builder: (context, actuales, _) => ListView(children: [
              HomeCategorias(nombres: actuales),
              const SizedBox(key: _debajo, height: 10),
            ]),
          );
        }),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return (navegacion: navegacion, nombres: lista);
}

void main() {
  setUpAll(cargarFuentesReales);

  for (final ancho in [360.0, 411.0]) {
    for (final escala in [1.0, 2.0]) {
      testWidgets(
          'a ${ancho.round()} dp con la letra al ${(escala * 100).round()} %, '
          'la fila se recorre de lado hasta la última categoría',
          (tester) async {
        final montada = await _montar(tester, ancho: ancho, escala: escala);
        expect(tester.takeException(), isNull, reason: 'la fila se desborda');
        expect(_fila, findsOneWidget, reason: 'la fila no se recorre de lado');

        // Cada nombre se lee completo: sin «…» y, si algún día el nombre
        // tiene un alto fijo, sin cortarse por abajo.
        for (final nombre in _delServidor) {
          final p = tester.renderObject<RenderParagraph>(find.text(nombre));
          expect(p.didExceedMaxLines, isFalse,
              reason: '«$nombre» termina en «…»');
          expect(p.size.height, greaterThanOrEqualTo(p.textSize.height),
              reason: '«$nombre» se corta por abajo');
        }

        // La de la orilla se asoma: así se nota que hay más.
        final asomadas = _delServidor.where((nombre) {
          final caja = tester.getRect(_categoria(nombre));
          return caja.left < ancho && caja.right > ancho;
        });
        expect(asomadas, hasLength(1),
            reason: 'ninguna categoría se asoma en la orilla');

        // Arrastrando la fila con el dedo hasta el final, la última queda
        // entera en la pantalla.
        await tester.drag(_fila, const Offset(-2000, 0));
        await tester.pumpAndSettle();
        final ultima = find.text(_delServidor.last);
        final caja = tester.getRect(_categoria(_delServidor.last));
        expect(caja.left, greaterThanOrEqualTo(0));
        expect(caja.right, lessThanOrEqualTo(ancho),
            reason: 'la última categoría no se alcanza entera');

        // Y al tocarla abre el catálogo con esa categoría.
        await tester.tap(ultima);
        await tester.pumpAndSettle();
        expect(montada.navegacion.selectedIndex, 1);
        expect(montada.navegacion.consumirCategoriaPendiente(),
            _delServidor.last);
      });
    }
  }

  // Al abrir el Inicio se ven las de respaldo (nombres cortos, de un
  // renglón) y luego llegan las del servidor (varias en dos renglones).
  for (final escala in [1.0, 1.3, 2.0]) {
    testWidgets(
        'con la letra al ${(escala * 100).round()} %, la fila no cambia de alto '
        'cuando llegan las del servidor', (tester) async {
      final montada = await _montar(tester,
          ancho: 360,
          escala: escala,
          nombres: HomeViewModel.categoriasDeRespaldo);
      final circulo = tester.getRect(_categoria('Pasteles')).top;
      final debajo = tester.getTopLeft(find.byKey(_debajo)).dy;

      montada.nombres.value = _delServidor;
      await tester.pump(); // Primer cuadro del fundido: están las dos filas.
      expect(tester.getRect(_categoria('Pasteles')).top, circulo,
          reason: 'la fila que sale baja');
      expect(tester.getTopLeft(find.byKey(_debajo)).dy, debajo,
          reason: 'lo de abajo brinca');

      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(_debajo)).dy, debajo,
          reason: 'lo de abajo quedó en otro lugar');
    });
  }

  testWidgets(
      'cada categoría lleva el ícono de su nombre y la que no se reconoce, '
      'el genérico', (tester) async {
    await _montar(tester, ancho: 411, escala: 1, nombres: const [
      'Repostería',
      'Productos de temporada',
      'Promociones',
    ]);
    Finder icono(String nombre, IconData icono) => find.descendant(
        of: _categoria(nombre), matching: find.byIcon(icono));
    expect(icono('Repostería', LucideIcons.cake), findsOneWidget);
    expect(icono('Productos de temporada', LucideIcons.calendarHeart),
        findsOneWidget);
    expect(icono('Promociones', iconoGenericoDeCategoria), findsOneWidget);
  });

  testWidgets('si caben todas, se reparten el ancho y la fila no se mueve',
      (tester) async {
    await _montar(tester,
        ancho: 411, escala: 1, nombres: const ['Pasteles', 'Galletas']);
    expect(tester.takeException(), isNull);
    expect(tester.getRect(_categoria('Pasteles')).left, 16);
    expect(tester.getRect(_categoria('Galletas')).right, 411 - 16);
    expect(tester.state<ScrollableState>(_fila).position.maxScrollExtent, 0);
  });
}
