// test/widget/core/bloqueo_compras_test.dart — con las compras bloqueadas
// (2.6.2: el backend responde una llave pk_test_ en GET /pagos/config), todo
// lo que agrega al carrito o lleva a pagar se ve pero no hace nada, con
// «Próximamente» (también para TalkBack): el «+» del catálogo, «Añadir» del
// detalle, el «+» de los recomendados y de Favoritos, «Agregar» de
// Novedades, «Reordenar» del perfil, «Proceder al Pago», el checkout y su
// ruta, y el embudo de la hoja de temperatura. El detalle y el carrito
// muestran la nota con el botón de WhatsApp. Con la llave real, nada cambia.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/data/repositories/carrito_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/demanda_repository.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/routing/app_routes.dart';
import 'package:pier_reposteria/ui/auth/widgets/login_screen.dart';
import 'package:pier_reposteria/ui/cart/view_model/cart_view_model.dart';
import 'package:pier_reposteria/ui/cart/widgets/cart_screen.dart';
import 'package:pier_reposteria/ui/checkout/widgets/checkout_screen.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/state/compras_provider.dart';
import 'package:pier_reposteria/ui/core/state/product_provider.dart';
import 'package:pier_reposteria/ui/core/ui/aviso_compras.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_temperatura.dart';
import 'package:pier_reposteria/ui/favorites/view_model/favorites_view_model.dart';
import 'package:pier_reposteria/ui/favorites/widgets/favorites_screen.dart';
import 'package:pier_reposteria/ui/feed/widgets/feed_sliver.dart';
import 'package:pier_reposteria/ui/more/view_model/profile_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/profile_screen.dart';
import 'package:pier_reposteria/ui/products/view_model/product_detail_view_model.dart';
import 'package:pier_reposteria/ui/products/widgets/detalle_compra.dart';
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

/// Backend con la llave de prueba (compras bloqueadas) y lo mínimo que piden
/// las pantallas que se montan aquí.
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
      ApiConstants.login: {
        'success': true,
        'token': 'jwt',
        'user': {'id': 1, 'email': 'ana@pier.mx', 'rol': 'cliente'},
      },
      ...?respuestas,
    });

/// Deja que llegue la respuesta de /pagos/config y se repinte.
Future<void> _asentar(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('Bloqueo de compras (2.6.2)', () {
    testWidgets('«Agregar» de Novedades queda deshabilitado con «Próximamente»',
        (tester) async {
      var toques = 0;
      await tester.pumpApp(
        Scaffold(
          body: BotonAgregar(productoId: '61', alTocar: () async => toques++),
        ),
        api: _bloqueado(),
      );
      await _asentar(tester);

      expect(find.text(ComprasProvider.proximamente), findsOneWidget);
      expect(find.text('Agregar'), findsNothing);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
          isFalse);
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      expect(toques, 0);
    });

    testWidgets('con la llave real, «Agregar» sigue igual', (tester) async {
      await tester.pumpApp(
        Scaffold(
          body: BotonAgregar(productoId: '61', alTocar: () async {}),
        ),
        api: _bloqueado(respuestas: {
          ApiConstants.stripeConfig: {
            'success': true,
            'publishableKey': 'pk_live_real',
          },
        }),
      );
      await _asentar(tester);

      expect(find.text('Agregar'), findsOneWidget);
      expect(tester.widget<FilledButton>(find.byType(FilledButton)).enabled,
          isTrue);
    });

    testWidgets('el «+» del catálogo no hace nada y TalkBack lee «Próximamente»',
        (tester) async {
      final semantica = tester.ensureSemantics();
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
        api: _bloqueado(),
      );
      await _asentar(tester);

      final boton = find.bySemanticsLabel(ComprasProvider.proximamente);
      expect(boton, findsOneWidget);
      await tester.tap(boton, warnIfMissed: false);
      await tester.pump();
      expect(agregados, 0);
      semantica.dispose();
    });

    testWidgets('el detalle muestra «Próximamente» en vez de «Añadir» y la '
        'nota con WhatsApp', (tester) async {
      tester.view
        ..physicalSize = const Size(1080, 4200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpApp(
        ProductDetailScreen(product: _chocoflan),
        api: _bloqueado(respuestas: {
          ApiConstants.productoById('7'): {
            'success': true,
            'producto': {'imagenes': <Object>[], 'reviews': 0},
            'resenas': <Object>[],
          },
          ApiConstants.recomendaciones('7'): {
            'success': true,
            'recomendaciones': [_json(8, 'Pay de queso', precio: 250)],
          },
        }),
      );
      await _asentar(tester);
      await tester.pumpAndSettle();

      expect(find.text('Añadir'), findsNothing);
      final boton = find.widgetWithText(ElevatedButton, ComprasProvider.proximamente);
      expect(boton, findsOneWidget);
      expect(tester.widget<ElevatedButton>(boton).enabled, isFalse);
      expect(find.byType(AvisoComprasProximamente), findsOneWidget);
      expect(find.text(ComprasProvider.aviso), findsOneWidget);
      expect(find.text(AvisoComprasProximamente.textoWhatsApp), findsOneWidget);
      // El «+» del recomendado también.
      expect(find.bySemanticsLabel(ComprasProvider.proximamente), findsWidgets);
    });

    testWidgets('DetalleBarraCompra bloqueada conserva «Avísame» si el producto '
        'está agotado', (tester) async {
      final agotado = Product.fromJson({..._json(9, 'Rosca'), 'stock_online': 0});
      ProductDetailViewModel? vm;
      addTearDown(() => vm?.dispose());
      await tester.pumpApp(
        Builder(
          builder: (context) => Scaffold(
            body: DetalleBarraCompra(
              viewModel: vm ??= ProductDetailViewModel(
                producto: agotado,
                productosRepo: context.read<ProductosRepository>(),
                favoritosRepo: context.read<FavoritosRepository>(),
                resenasRepo: context.read<ResenasRepository>(),
                demandaRepo: context.read<DemandaRepository>(),
              ),
              promociones: context.read<ProductProvider>(),
              animacion: kAlwaysCompleteAnimation,
              onAgregar: () {},
              onAvisarme: () {},
              bloqueado: true,
            ),
          ),
        ),
        api: _bloqueado(),
      );
      await _asentar(tester);

      expect(find.text('Avísame'), findsOneWidget);
      expect(find.text(ComprasProvider.proximamente), findsNothing);
    });

    testWidgets('el carrito conserva sus renglones, cambia «Proceder al Pago» '
        'por «Próximamente» y muestra la nota', (tester) async {
      tester.view
        ..physicalSize = const Size(1440, 3040)
        ..devicePixelRatio = 3.5;
      addTearDown(tester.view.reset);
      final api = _bloqueado();
      await tester.pumpApp(
        CartScreen(
          viewModel: CartViewModel(
            carrito: CartProvider(repo: CarritoRepositoryRemote(api: api)),
            sesionIniciada: () => true,
          ),
        ),
        api: api,
      );
      await _asentar(tester);
      await tester.pumpAndSettle();

      expect(find.text('Fresa Matcha Bliss'), findsOneWidget);
      expect(find.text('Proceder al Pago'), findsNothing);
      final boton = find.widgetWithText(ElevatedButton, ComprasProvider.proximamente);
      expect(boton, findsOneWidget);
      expect(tester.widget<ElevatedButton>(boton).enabled, isFalse);
      expect(find.byType(AvisoComprasProximamente), findsOneWidget);
      await tester.tap(boton, warnIfMissed: false);
      await tester.pump();
      expect(find.byType(CheckoutScreen), findsNothing);
    });

    testWidgets('el checkout abierto con el bloqueo solo muestra la nota',
        (tester) async {
      await tester.pumpApp(const CheckoutScreen(), api: _bloqueado());
      await _asentar(tester);

      expect(find.text('Finalizar Pedido'), findsOneWidget);
      expect(find.byType(AvisoComprasProximamente), findsOneWidget);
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

    testWidgets('«Reordenar» del perfil se ve deshabilitado con «Próximamente»',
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

      expect(find.text('Reordenar'), findsNothing);
      expect(find.text(ComprasProvider.proximamente), findsOneWidget);
      await tester.tap(find.text(ComprasProvider.proximamente),
          warnIfMissed: false);
      await tester.pump();
      // No pidió el pedido para repetirlo.
      expect(api.llamo(ApiConstants.pedidoById('9')), isFalse);
    });

    testWidgets('el «+» de Favoritos no hace nada y TalkBack lee «Próximamente»',
        (tester) async {
      final semantica = tester.ensureSemantics();
      tester.view
        ..physicalSize = const Size(1440, 3040)
        ..devicePixelRatio = 3.5;
      addTearDown(tester.view.reset);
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
      await _asentar(tester);
      await tester.pumpAndSettle();

      final boton = find.bySemanticsLabel(ComprasProvider.proximamente);
      expect(boton, findsOneWidget);
      await tester.tap(boton, warnIfMissed: false);
      await tester.pump();
      expect(api.llamo(ApiConstants.carrito, metodo: 'POST-Auth'), isFalse);
      semantica.dispose();
    });

    testWidgets('agregarConTemperatura devuelve el aviso sin llamar al alta',
        (tester) async {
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

      expect(resultado, ComprasProvider.avisoCorto);
      expect(altas, 0);
    });
  });
}
