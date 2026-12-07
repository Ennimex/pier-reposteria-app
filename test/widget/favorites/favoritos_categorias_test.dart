// test/widget/favorites/favoritos_categorias_test.dart — la fila «Explora
// por categoría» de Favoritos vacío, con las fuentes de la app y las
// categorías que manda hoy el servidor, a 360 dp (los teléfonos más
// angostos) y a 411 dp (el Samsung de pruebas), con la letra al 100 % y al
// 200 %: no se desborda, cada nombre se lee completo, la de la orilla se
// asoma y, arrastrándola con el dedo, la última queda entera en la pantalla y
// lleva al catálogo. Cuando llegan las del servidor en lugar de las de
// respaldo, nada brinca.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/ui/core/state/navigation_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/favorites/view_model/favorites_view_model.dart';
import 'package:pier_reposteria/ui/favorites/widgets/favorites_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/fuentes_reales.dart';

/// Las que manda hoy el servidor, en su orden (Favoritos muestra 4).
const List<String> _delServidor = [
  'Repostería',
  'Porciones individuales',
  'Galletas y panadería',
  'Cafetería',
  'Productos de temporada',
];

/// Las 4 que se ven.
final List<String> _visibles = _delServidor.take(4).toList();

/// La fila que se recorre de lado (el buscador también es un Scrollable
/// horizontal: se busca el de las categorías).
final Finder _fila = find
    .ancestor(
      of: find.text(_visibles.first),
      matching: find.byWidgetPredicate((widget) =>
          widget is Scrollable &&
          axisDirectionToAxis(widget.axisDirection) == Axis.horizontal),
    )
    .first;

/// Lo que se toca de una categoría (su círculo y su nombre).
Finder _categoria(String nombre) => find
    .ancestor(of: find.text(nombre), matching: find.byType(GestureDetector))
    .first;

/// Abre Favoritos sin favoritos desde otra pantalla (al tocar una categoría
/// se cierra) y devuelve la navegación. Las categorías tardan [demora] en
/// llegar; mientras, se ven las de respaldo. [margen] es lo que el sistema
/// ocupa a la derecha (acostado, la barra de 3 botones).
Future<NavigationProvider> _abrir(
  WidgetTester tester, {
  required double ancho,
  required double escala,
  double alto = 800,
  double margen = 0,
  List<String> categorias = _delServidor,
  Duration? demora,
}) async {
  tester.view.physicalSize = Size(ancho, alto);
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(right: margen);
  tester.view.viewPadding = FakeViewPadding(right: margen);
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final api = FakeApiClient(respuestas: {
    ApiConstants.favoritos: {'success': true, 'favoritos': <Object>[]},
    ApiConstants.categorias: {
      'success': true,
      'categorias': [
        for (final nombre in categorias) {'nombre': nombre},
      ],
    },
  });
  if (demora != null) api.demorar(ApiConstants.categorias, demora);
  late NavigationProvider navegacion;
  await tester.pumpWidget(MultiProvider(
    providers: dependencias(api),
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, hijo) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(escala)),
        child: hijo!,
      ),
      home: Builder(builder: (context) {
        navegacion = context.read<NavigationProvider>();
        return Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => FavoritesScreen(
                    viewModel: FavoritesViewModel(
                      favoritosRepo: FavoritosRepositoryRemote(api: api),
                      productosRepo: ProductosRepositoryRemote(api: api),
                      registrarInteres: (_) {},
                    ),
                  ),
                ),
              ),
              child: const Text('Abrir favoritos'),
            ),
          ),
        );
      }),
    ),
  ));
  await tester.tap(find.text('Abrir favoritos'));
  await tester.pumpAndSettle();
  return navegacion;
}

void main() {
  setUpAll(cargarFuentesReales);

  for (final ancho in [360.0, 411.0]) {
    for (final escala in [1.0, 2.0]) {
      testWidgets(
          'a ${ancho.round()} dp con la letra al ${(escala * 100).round()} %, '
          '«Explora por categoría» se recorre de lado hasta la última',
          (tester) async {
        final navegacion = await _abrir(tester, ancho: ancho, escala: escala);
        expect(tester.takeException(), isNull, reason: 'la fila se desborda');
        expect(find.text('Explora por categoría'), findsOneWidget);
        expect(_fila, findsOneWidget, reason: 'la fila no se recorre de lado');

        // Cada nombre se lee completo: sin «…».
        for (final nombre in _visibles) {
          final p = tester.renderObject<RenderParagraph>(find.text(nombre));
          expect(p.didExceedMaxLines, isFalse,
              reason: '«$nombre» termina en «…»');
        }

        // La de la orilla se asoma: así se nota que hay más.
        final asomadas = _visibles.where((nombre) {
          final caja = tester.getRect(_categoria(nombre));
          return caja.left < ancho && caja.right > ancho;
        });
        expect(asomadas, hasLength(1),
            reason: 'ninguna categoría se asoma en la orilla');

        // Con la letra grande el panel queda abajo: se baja hasta él y,
        // arrastrando la fila con el dedo hasta el final, la última queda
        // entera en la pantalla.
        await tester.ensureVisible(_fila);
        await tester.pumpAndSettle();
        await tester.drag(_fila, const Offset(-2000, 0));
        await tester.pumpAndSettle();
        final caja = tester.getRect(_categoria(_visibles.last));
        expect(caja.left, greaterThanOrEqualTo(0));
        expect(caja.right, lessThanOrEqualTo(ancho),
            reason: 'la última categoría no se alcanza entera');
        expect(find.text(_visibles.last).hitTestable(), findsOneWidget,
            reason: 'la última categoría no se puede tocar');

        // Y al tocarla, Favoritos se cierra y abre el catálogo.
        await tester.tap(find.text(_visibles.last));
        await tester.pumpAndSettle();
        expect(find.byType(FavoritesScreen), findsNothing);
        expect(navegacion.selectedIndex, 1);
      });
    }
  }

  testWidgets(
      'los nombres más largos del servidor caben en dos renglones, '
      'a 360 y 411 dp y con la letra al 100 y al 200 %', (tester) async {
    const largos = [
      'Productos de temporada',
      'Porciones individuales',
      'Galletas y panadería',
      'Repostería',
    ];
    for (final ancho in [360.0, 411.0]) {
      for (final escala in [1.0, 2.0]) {
        await _abrir(tester,
            ancho: ancho, escala: escala, categorias: largos);
        expect(tester.takeException(), isNull);
        for (final nombre in largos) {
          final p = tester.renderObject<RenderParagraph>(find.text(nombre));
          expect(p.didExceedMaxLines, isFalse,
              reason: '«$nombre» a ${ancho.round()} dp y '
                  '${(escala * 100).round()} %');
        }
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  for (final escala in [1.0, 2.0]) {
    testWidgets(
        'con la letra al ${(escala * 100).round()} %, nada brinca cuando '
        'llegan las categorías del servidor', (tester) async {
      // «Cafetería» está en las de respaldo y en las del servidor.
      final fila = find
          .ancestor(
            of: find.text('Cafetería'),
            matching: find.byWidgetPredicate((widget) =>
                widget is Scrollable &&
                axisDirectionToAxis(widget.axisDirection) == Axis.horizontal),
          )
          .first;
      await _abrir(tester,
          ancho: 360, escala: escala, demora: const Duration(seconds: 2));
      // Todavía las de respaldo.
      expect(find.text('Pasteles'), findsOneWidget);
      final titulo = tester.getTopLeft(find.text('Sin favoritos aún')).dy;
      final panel = tester.getTopLeft(find.text('Explora por categoría')).dy;
      final alto = tester.getSize(fila).height;

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text(_visibles.first), findsOneWidget);
      expect(tester.getTopLeft(find.text('Sin favoritos aún')).dy, titulo,
          reason: 'lo de arriba brinca');
      expect(tester.getTopLeft(find.text('Explora por categoría')).dy, panel,
          reason: 'el panel cambia de alto');
      // Con la letra grande no cabe todo y lo de arriba no se mueve aunque
      // la fila crezca: se compara la fila misma.
      expect(tester.getSize(fila).height, alto,
          reason: 'la fila cambia de alto');
    });
  }

  // Acostado y en Android 15 o más (de orilla a orilla), la barra de 3
  // botones deja un margen a un lado y el SafeArea se lo quita al panel.
  testWidgets(
      'acostado y con un margen a un lado, la de la orilla se asoma a la '
      'mitad de la fila', (tester) async {
    await _abrir(tester, ancho: 740, alto: 360, escala: 2, margen: 48);
    await tester.ensureVisible(_fila);
    await tester.pumpAndSettle();
    final orilla = tester.getRect(_fila).right;
    expect(orilla, 740 - 48);
    final asomada = _visibles
        .map((nombre) => tester.getRect(_categoria(nombre)))
        .where((caja) => caja.left < orilla && caja.right > orilla);
    expect(asomada, hasLength(1),
        reason: 'ninguna categoría se asoma en la orilla');
    expect(orilla - asomada.single.left,
        closeTo(asomada.single.width / 2, 0.5),
        reason: 'la de la orilla no se asoma a la mitad');
  });

  testWidgets(
      'acostado y con un margen a un lado, si caben todas la fila no se '
      'recorre', (tester) async {
    await _abrir(tester, ancho: 915, alto: 412, escala: 1, margen: 48);
    await tester.ensureVisible(_fila);
    await tester.pumpAndSettle();
    expect(tester.state<ScrollableState>(_fila).position.maxScrollExtent,
        closeTo(0, 0.01));
  });
}
