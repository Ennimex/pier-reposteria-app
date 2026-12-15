// test/widget/core/bloqueo_pago_test.dart — con el pago bloqueado (el
// backend responde una llave pk_test_ en GET /pagos/config, o no responde),
// desde la 2.6.3 todo lo que agrega al carrito funciona como siempre: el «+»
// del catálogo, «Añadir» del detalle, el «+» de Favoritos, «Agregar» de
// Novedades, «Reordenar» del perfil y la hoja de temperatura. Lo único que
// sigue cerrado es pagar: «Proceder al Pago» se ve deshabilitado con
// «Próximamente» (también para TalkBack), el checkout y su ruta no se abren,
// y el detalle, el carrito y el checkout muestran la nota con WhatsApp. Con
// la llave real (pk_live_), se puede todo.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/data/repositories/carrito_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/routing/app_routes.dart';
import 'package:pier_reposteria/ui/auth/widgets/login_screen.dart';
import 'package:pier_reposteria/ui/cart/view_model/cart_view_model.dart';
import 'package:pier_reposteria/ui/cart/widgets/cart_screen.dart';
import 'package:pier_reposteria/ui/checkout/widgets/checkout_screen.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/state/compras_provider.dart';
import 'package:pier_reposteria/ui/core/state/product_provider.dart';
import 'package:pier_reposteria/ui/core/ui/aviso_pago.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_temperatura.dart';
import 'package:pier_reposteria/ui/favorites/view_model/favorites_view_model.dart';
import 'package:pier_reposteria/ui/favorites/widgets/favorites_screen.dart';
import 'package:pier_reposteria/ui/feed/widgets/feed_sliver.dart';
import 'package:pier_reposteria/ui/more/view_model/profile_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/profile_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/product_detail_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/producto_catalogo_card.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

const Map<String, dynamic> _llavePrueba = {
  'success': true,
  'publishableKey': 'pk_test_abc',
};

const Map<String, dynamic> _llaveReal = {
  'success': true,
  'publishableKey': 'pk_live_real',
};

Map<String, dynamic> _json(int id, String nombre, {num precio = 100}) => {
      'id': id,
      'nombre': nombre,
      'descripcion': 'Rico $nombre',
      'precio_chico': precio,
      'categoria': 'Pasteles',
      'imagen_url': '',
      'activo': true,
      'rating': 4.5,
    };

final Product _chocoflan = Product.fromJson(_json(7, 'Chocoflan', precio: 350));

/// Backend con la llave de prueba (pago bloqueado) y lo mínimo que piden las
/// pantallas que se montan aquí.
FakeApiClient _bloqueado({Map<String, dynamic>? respuestas}) =>
    FakeApiClient(respuestas: {
      ApiConstants.stripeConfig: _llavePrueba,
      ApiConstants.carrito: {
        'success': true,
        'carrito': {
          'items': [
            {
              'producto_id': 36,
              'carrito_item_id': 151,
              'nombre': 'Fresa Matcha Bliss',
              'precio_unitario': '90.00',
              'precio_original': '90.00',
              'cantidad': 1,
            },
          ],
        },
      },
      ApiConstants.productos: {'success': true, 'productos': <Object>[]},
      ApiConstants.promocionesActivas: {
        'success': true,
        'promociones': <Object>[],
      },
      ApiConstants.categorias: {'success': true, 'categorias': <Object>[]},
      ApiConstants.favoritosIds: {'success': true, 'ids': <int>[]},
      ApiConstants.favoritos: {'success': true, 'favoritos': <Object>[]},
      ApiConstants.misPedidos: {'success': true, 'pedidos': <Object>[]},
      ApiConstants.productoById('7'): {
        'success': true,
        'producto': {'imagenes': <Object>[], 'reviews': 0},
        'resenas': <Object>[],
      },
      ApiConstants.recomendaciones('7'): {
        'success': true,
        'recomendaciones': [_json(8, 'Pay de queso', precio: 250)],
      },
      ApiConstants.login: {
        'success': true,
        'token': 'jwt',
        'user': {'id': 1, 'email': 'ana@pier.mx', 'rol': 'cliente'},
      },
      ...?respuestas,
    });

/// Backend que no responde /pagos/config: también bloquea el pago.
FakeApiClient _sinRespuesta({Map<String, dynamic>? respuestas}) =>
    _bloqueado(respuestas: respuestas)
      ..fallar(ApiConstants.stripeConfig, 'Servidor caído');

/// Backend con la llave real: el pago se abre.
FakeApiClient _abierto({Map<String, dynamic>? respuestas}) =>
    _bloqueado(respuestas: {ApiConstants.stripeConfig: _llaveReal, ...?respuestas});

/// Los dos backends con el pago bloqueado.
final List<(String, FakeApiClient Function({Map<String, dynamic>? respuestas}))>
    _bloqueados = [
  ('con la llave de prueba', _bloqueado),
  ('sin respuesta de /pagos/config', _sinRespuesta),
];

/// Deja que llegue la respuesta de /pagos/config y se repinte.
Future<void> _asentar(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// Pantalla de celular (412×869 lógicos, como el Note 10+).
void _celular(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(1440, 3040)
    ..devicePixelRatio = 3.5;
  addTearDown(tester.view.reset);
}

Widget _carrito(FakeApiClient api) => CartScreen(
      viewModel: CartViewModel(
        carrito: CartProvider(repo: CarritoRepositoryRemote(api: api)),
        sesionIniciada: () => true,
      ),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Con el pago bloqueado se puede agregar al carrito (2.6.3)', () {
    for (final (caso, backend) in _bloqueados) {
      testWidgets('$caso, el «+» del catálogo agrega', (tester) async {
        var agregados = 0;
        await tester.pumpApp(
          Builder(
            builder: (context) => Scaffold(
              body: Center(
                child: SizedBox(
                  width: 180,
                  height: 300,
                  child: ProductoCatalogoCard(
                    producto: _chocoflan,
                    promociones: context.read<ProductProvider>(),
                    enCuadricula: true,
                    esFavorito: false,
                    onTap: () {},
                    onToggleFavorito: () {},
                    onAgregar: (_) => agregados++,
                  ),
                ),
              ),
            ),
          ),
          api: backend(),
        );
        await _asentar(tester);
        expect(
            tester.element(find.byType(ProductoCatalogoCard))
                .read<ComprasProvider>()
                .pagoBloqueado,
            isTrue);

        await tester.tap(find.byIcon(LucideIcons.plus));
        await tester.pump();

        expect(agregados, 1);
        expect(find.text(ComprasProvider.proximamente), findsNothing);
      });
    }

    testWidgets('«Agregar» de Novedades sigue habilitado y agrega',
        (tester) async {
      var toques = 0;
      await tester.pumpApp(
        Scaffold(
          body: BotonAgregar(productoId: '61', alTocar: () async => toques++),
        ),
        api: _bloqueado(),
      );
      await _asentar(tester);

      expect(find.text('Agregar'), findsOneWidget);
      expect(find.text(ComprasProvider.proximamente), findsNothing);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
          isTrue);
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      expect(toques, 1);
    });

    testWidgets('el detalle conserva «Añadir» y muestra la nota del pago '
        'con WhatsApp', (tester) async {
      tester.view
        ..physicalSize = const Size(1080, 4200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpApp(
        ProductDetailScreen(product: _chocoflan),
        api: _bloqueado(),
      );
      await _asentar(tester);
      await tester.pumpAndSettle();

      final boton = find.widgetWithText(ElevatedButton, 'Añadir');
      expect(boton, findsOneWidget);
      expect(tester.widget<ElevatedButton>(boton).enabled, isTrue);
      expect(find.text(ComprasProvider.proximamente), findsNothing);
      expect(find.byType(AvisoPagoProximamente), findsOneWidget);
      expect(find.text(ComprasProvider.aviso), findsOneWidget);
      expect(find.text(AvisoPagoProximamente.textoWhatsApp), findsOneWidget);
      // El «+» del recomendado también sigue (el otro es el de la cantidad).
      expect(find.byIcon(LucideIcons.plus), findsNWidgets(2));
    });

    testWidgets('con el producto agotado no hay nota y «Avísame» sigue',
        (tester) async {
      tester.view
        ..physicalSize = const Size(1080, 4200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final agotado = Product.fromJson({..._json(9, 'Rosca'), 'stock_online': 0});
      await tester.pumpApp(
        ProductDetailScreen(product: agotado),
        api: _bloqueado(respuestas: {
          ApiConstants.productoById('9'): {
            'success': true,
            'producto': {'imagenes': <Object>[], 'reviews': 0},
            'resenas': <Object>[],
          },
          ApiConstants.recomendaciones('9'): {
            'success': true,
            'recomendaciones': <Object>[],
          },
        }),
      );
      await _asentar(tester);
      await tester.pumpAndSettle();

      expect(find.text('Avísame'), findsOneWidget);
      expect(find.byType(AvisoPagoProximamente), findsNothing);
      expect(find.text(ComprasProvider.proximamente), findsNothing);
    });

    testWidgets('el «+» de Favoritos manda el alta al servidor',
        (tester) async {
      _celular(tester);
      final api = _bloqueado(respuestas: {
        ApiConstants.favoritos: {
          'success': true,
          'favoritos': [
            {'id': 36, 'nombre': 'Fresa Matcha Bliss', 'categoria': 'Pasteles'},
          ],
        },
      });
      await tester.pumpApp(
        FavoritesScreen(
          viewModel: FavoritesViewModel(
            favoritosRepo: FavoritosRepositoryRemote(api: api),
            productosRepo: ProductosRepositoryRemote(api: api),
            registrarInteres: (_) {},
          ),
        ),
        api: api,
      );
      await tester.iniciarSesion(find.byType(FavoritesScreen));
      await _asentar(tester);
      await tester.pumpAndSettle();

      expect(find.text(ComprasProvider.proximamente), findsNothing);
      await tester.tap(find.byIcon(LucideIcons.plus));
      await _asentar(tester);

      expect(api.llamo(ApiConstants.carrito, metodo: 'POST-Auth'), isTrue);
    });

    testWidgets('«Reordenar» del perfil sigue y pide el pedido',
        (tester) async {
      final api = _bloqueado(respuestas: {
        ApiConstants.misPedidos: {
          'success': true,
          'pedidos': [
            {
              'id': 9,
              'numero': 'PIER-9',
              'estado': 'entregado',
              'total': '640',
              'items': [
                {'nombre_producto': 'Fresa Matcha Bliss', 'cantidad': 2},
              ],
            },
          ],
        },
      });
      await tester.pumpApp(
        ProfileScreen(
          viewModel: ProfileViewModel(
            favoritosRepo: FavoritosRepositoryRemote(api: api),
            pedidosRepo: PedidosRepositoryRemote(api: api),
          ),
        ),
        api: api,
      );
      await _asentar(tester);

      expect(find.text(ComprasProvider.proximamente), findsNothing);
      expect(find.text('Reordenar'), findsOneWidget);
      await tester.tap(find.text('Reordenar'));
      await _asentar(tester);

      expect(api.llamo(ApiConstants.pedidoById('9')), isTrue);
    });

    testWidgets('agregarConTemperatura llama al alta', (tester) async {
      var altas = 0;
      await tester.pumpApp(const Scaffold(body: SizedBox()), api: _bloqueado());
      await _asentar(tester);

      final resultado = await agregarConTemperatura(
        tester.element(find.byType(SizedBox)),
        nombre: 'Moka',
        agregar: (_) async {
          altas++;
          return null;
        },
      );

      expect(resultado, isNull);
      expect(altas, 1);
    });
  });

  group('Con el pago bloqueado no se puede pagar', () {
    for (final (caso, backend) in _bloqueados) {
      testWidgets('$caso, el carrito conserva sus renglones, cambia «Proceder '
          'al Pago» por «Próximamente» y muestra la nota', (tester) async {
        _celular(tester);
        final api = backend();
        await tester.pumpApp(_carrito(api), api: api);
        await _asentar(tester);
        await tester.pumpAndSettle();

        expect(find.text('Fresa Matcha Bliss'), findsOneWidget);
        expect(find.text('Proceder al Pago'), findsNothing);
        final boton =
            find.widgetWithText(ElevatedButton, ComprasProvider.proximamente);
        expect(boton, findsOneWidget);
        expect(tester.widget<ElevatedButton>(boton).enabled, isFalse);
        expect(find.byType(AvisoPagoProximamente), findsOneWidget);
        expect(find.text(ComprasProvider.aviso), findsOneWidget);
        await tester.tap(boton, warnIfMissed: false);
        await tester.pump();
        expect(find.byType(CheckoutScreen), findsNothing);
      });
    }

    testWidgets('TalkBack lee «Próximamente» en el botón de pagar',
        (tester) async {
      final semantica = tester.ensureSemantics();
      _celular(tester);
      final api = _bloqueado();
      await tester.pumpApp(_carrito(api), api: api);
      await _asentar(tester);
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel(ComprasProvider.proximamente), findsOneWidget);
      semantica.dispose();
    });

    testWidgets('el checkout abierto con el bloqueo solo muestra la nota',
        (tester) async {
      await tester.pumpApp(const CheckoutScreen(), api: _bloqueado());
      await _asentar(tester);

      expect(find.text('Finalizar Pedido'), findsOneWidget);
      expect(find.byType(AvisoPagoProximamente), findsOneWidget);
      expect(find.textContaining('Pagar'), findsNothing);
      expect(find.text('Método de pago'), findsNothing);
      expect(find.text(ComprasProvider.proximamente), findsOneWidget);
    });

    testWidgets('la ruta del checkout regresa al inicio con el bloqueo',
        (tester) async {
      late GoRouter router;
      await tester.pumpWidget(
        MultiProvider(
          providers: dependencias(_bloqueado()),
          child: Builder(builder: (context) {
            router = AppRoutes.router(context, initialLocation: AppRoutes.login);
            return MaterialApp.router(routerConfig: router);
          }),
        ),
      );
      await _asentar(tester);
      await tester.iniciarSesion(find.byType(LoginScreen));
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, AppRoutes.main);

      router.go(AppRoutes.checkout);
      await tester.pumpAndSettle();

      expect(router.routeInformationProvider.value.uri.path, AppRoutes.main);
      expect(find.byType(CheckoutScreen), findsNothing);
    });
  });

  group('Con la llave real se puede todo', () {
    testWidgets('el carrito ofrece «Proceder al Pago» sin la nota',
        (tester) async {
      _celular(tester);
      final api = _abierto();
      await tester.pumpApp(_carrito(api), api: api);
      await _asentar(tester);
      await tester.pumpAndSettle();

      final boton = find.widgetWithText(ElevatedButton, 'Proceder al Pago');
      expect(boton, findsOneWidget);
      expect(tester.widget<ElevatedButton>(boton).enabled, isTrue);
      expect(find.byType(AvisoPagoProximamente), findsNothing);
      expect(find.text(ComprasProvider.proximamente), findsNothing);
    });

    testWidgets('el detalle no muestra la nota', (tester) async {
      tester.view
        ..physicalSize = const Size(1080, 4200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpApp(
        ProductDetailScreen(product: _chocoflan),
        api: _abierto(),
      );
      await _asentar(tester);
      await tester.pumpAndSettle();

      expect(find.widgetWithText(ElevatedButton, 'Añadir'), findsOneWidget);
      expect(find.byType(AvisoPagoProximamente), findsNothing);
    });

    testWidgets('la ruta del checkout abre', (tester) async {
      late GoRouter router;
      await tester.pumpWidget(
        MultiProvider(
          providers: dependencias(_abierto()),
          child: Builder(builder: (context) {
            router = AppRoutes.router(context, initialLocation: AppRoutes.login);
            return MaterialApp.router(routerConfig: router);
          }),
        ),
      );
      await _asentar(tester);
      await tester.iniciarSesion(find.byType(LoginScreen));
      await tester.pumpAndSettle();

      router.go(AppRoutes.checkout);
      await tester.pumpAndSettle();

      expect(router.routeInformationProvider.value.uri.path, AppRoutes.checkout);
      expect(find.byType(CheckoutScreen), findsOneWidget);
    });
  });
}
