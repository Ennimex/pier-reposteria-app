// test/widget/core/contraste_compra_test.dart — el contraste de los textos
// del camino de compra del cliente con cada paleta de temporada (#400): el
// detalle del producto, el catálogo con un filtro puesto («Quitar filtros»),
// el carrito, el pago (recoger y domicilio), «Mis Pedidos» (activos e
// historial), el detalle de un pedido en cada estado, «Mis Favoritos» (con el
// aviso de error al quitar uno) y «Mis Reseñas». Todo texto normal pide 4.5:1
// y el grande, 3:1.
//
// Los rellenos de las paletas no cambian: son espejo de la web. Lo que se
// ajusta es el color del texto.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/data/repositories/carrito_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/configuracion_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/direcciones_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pagos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/data/services/pasarela_pago.dart';
import 'package:pier_reposteria/domain/models/order_model.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/ui/cart/view_model/cart_view_model.dart';
import 'package:pier_reposteria/ui/cart/widgets/cart_screen.dart';
import 'package:pier_reposteria/ui/checkout/view_model/checkout_view_model.dart';
import 'package:pier_reposteria/ui/checkout/widgets/checkout_screen.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/state/navigation_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/core/ui/tarjeta_producto_angosta.dart';
import 'package:pier_reposteria/ui/favorites/view_model/favorites_view_model.dart';
import 'package:pier_reposteria/ui/favorites/widgets/favorites_screen.dart';
import 'package:pier_reposteria/ui/orders/view_model/order_detail_view_model.dart';
import 'package:pier_reposteria/ui/orders/view_model/orders_view_model.dart';
import 'package:pier_reposteria/ui/orders/widgets/order_detail_screen.dart';
import 'package:pier_reposteria/ui/orders/widgets/orders_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/product_detail_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/products_screen.dart';
import 'package:pier_reposteria/ui/reviews/view_model/my_reviews_view_model.dart';
import 'package:pier_reposteria/ui/reviews/widgets/my_reviews_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../fakes/mis_pedidos_json.dart';
import '../../helpers/catalogo.dart';
import '../../helpers/contraste_pantalla.dart';
import '../../helpers/fuentes_reales.dart';
import '../../helpers/pump_app.dart';

/// Lo que responde el backend con [tema] elegido en el panel (sin esto
/// TemaProvider aplicaría el de la fecha), la sesión de un cliente y [extra].
Map<String, dynamic> _respuestas(TemaPier tema, Map<String, dynamic> extra) => {
  ApiConstants.configuracionSeccion('personalizacion'): {
    'success': true,
    'config': {'modo_auto': false, 'tema_activo': tema.id},
  },
  ApiConstants.login: {
    'success': true,
    'token': 'jwt',
    'user': {'id': 1, 'nombre': 'Ana', 'email': 'ana@pier.mx', 'rol': 'cliente'},
  },
  ...extra,
};

Map<String, dynamic> _producto(
  int id,
  String nombre, {
  num precio = 300,
  num? grande,
  String categoria = 'Pasteles',
}) => {
  'id': id,
  'nombre': nombre,
  'descripcion': 'Delicioso $nombre',
  'precio_chico': precio,
  'precio_grande': grande,
  'categoria': categoria,
  'imagen_url': '',
  'sabor': 'Chocolate',
  'tipo': 'Horneado',
  'ingredientes': ['Cacao', 'Huevo'],
  'popular': true,
  'activo': true,
  'rating': 4,
  'reviews': 2,
};

/// Monta [pantalla] con la paleta de [tema], con sesión de cliente si
/// [conSesion], deja correr las animaciones y revisa que la paleta medida
/// sea la de [tema].
Future<void> _montar(
  WidgetTester tester,
  TemaPier tema,
  FakeApiClient api,
  Widget pantalla, {
  bool conSesion = true,
  double alto = 2400,
  Future<void> Function()? antesDeAsentar,
}) async {
  tester.view
    ..physicalSize = Size(360, alto)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    MultiProvider(providers: dependencias(api), child: appConTema(pantalla)),
  );
  if (conSesion) {
    await tester.iniciarSesion(find.byWidget(pantalla));
  }
  await antesDeAsentar?.call();
  await _asentar(tester);
  expect(
    AppColors.pierVerde,
    tema.colores.verde,
    reason: 'la paleta que se mide es la de ${tema.nombre}',
  );
}

/// Algunas pantallas tienen animaciones que no terminan (esqueletos,
/// latidos): se deja correr el tiempo en pasos en vez de pumpAndSettle.
Future<void> _asentar(WidgetTester tester) async {
  await tester.pump();
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 250));
  }
}

void _sinTextosMalos(
  WidgetTester tester,
  String donde, {
  List<Finder> ignorarDentroDe = const [],
}) {
  final malos = textosConPocoContraste(tester, ignorarDentroDe: ignorarDentroDe);
  expect(malos, isEmpty, reason: '$donde:\n${malos.join('\n')}');
}

/// El precio de las tarjetas recomendadas va en blanco sobre su foto, con un
/// degradado oscuro debajo: no tiene un fondo de color que medir.
final Finder _precioSobreLaFoto = find.descendant(
  of: find.byType(TarjetaProductoAngosta),
  matching: find.byWidgetPredicate((w) => w is Positioned && w.child is Text),
);

/// La pestaña elegida: su fondo es el indicador que pinta el TabBar (no un
/// ancestro), del relleno verde; su texto es textoSobreRelleno de ese verde.
Finder _pestanaElegida(String texto) => find.widgetWithText(Tab, texto);

class _PasarelaFalsa implements PasarelaPago {
  @override
  Future<void> cobrar({
    required String clientSecret,
    required String publishableKey,
  }) async {}
}

void main() {
  setUpAll(cargarFuentesReales);
  tearDown(() => AppColors.aplicarPaleta(temaNormal.colores));

  for (final tema in catalogoTemas) {
    group(tema.nombre, () {
      testWidgets('detalle del producto con promoción y recomendados', (
        tester,
      ) async {
        final api = FakeApiClient(
          respuestas: _respuestas(tema, {
            ApiConstants.productoById('7'): {
              'success': true,
              'producto': {'imagenes': <String>[], 'reviews': 12, 'rating_promedio': 4.5},
              'resenas': [
                {
                  'id': 1,
                  'autor_nombre': 'Ana',
                  'autor_apellido': 'García',
                  'rating': 5,
                  'comentario': 'Me encantó',
                  'created_at': DateTime.now().toIso8601String(),
                  'likes_count': 2,
                },
              ],
            },
            ApiConstants.recomendaciones('7'): {
              'success': true,
              'recomendaciones': [
                _producto(8, 'Pay de queso', precio: 250),
                _producto(9, 'Brownie', precio: 90),
              ],
            },
            ApiConstants.productos: {
              'success': true,
              'productos': [
                _producto(8, 'Pay de queso', precio: 250),
                _producto(9, 'Brownie', precio: 90),
              ],
            },
            ApiConstants.promocionesActivas: {
              'success': true,
              'promociones': [
                {
                  'producto_id': 7,
                  'tipo': 'temporada',
                  'descuento_porcentaje': 10,
                  'nombre_temporada': 'Día de Muertos',
                },
                {'producto_id': 8, 'tipo': 'relampago', 'descuento_porcentaje': 20},
                {'producto_id': 9, 'tipo': 'porcentaje', 'descuento_porcentaje': 15},
              ],
            },
            ApiConstants.favoritosIds: {'success': true, 'ids': <int>[]},
          }),
        );
        await _montar(
          tester,
          tema,
          api,
          ProductDetailScreen(
            product: Product.fromJson(_producto(7, 'Chocoflan', grande: 500)),
          ),
          alto: 4000,
        );
        expect(find.text('Chocoflan'), findsWidgets);
        expect(_precioSobreLaFoto, findsNWidgets(2));
        _sinTextosMalos(
          tester,
          'detalle',
          ignorarDentroDe: [_precioSobreLaFoto],
        );
      });

      testWidgets('catálogo con un filtro: «Quitar filtros»', (tester) async {
        final api = FakeApiClient(
          respuestas: _respuestas(tema, {
            ApiConstants.productos: productosQueCoinciden([
              _producto(1, 'Chocoflan'),
              _producto(2, 'Cheesecake', categoria: 'Pays'),
            ]),
          }),
        );
        await _montar(
          tester,
          tema,
          api,
          const ProductsScreen(),
          conSesion: false,
          alto: 1600,
        );
        await tester.enterText(find.byType(TextField).first, 'choco');
        await _asentar(tester);
        expect(find.text('Quitar filtros'), findsOneWidget);
        _sinTextosMalos(tester, 'catálogo con filtro');
      });

      testWidgets('carrito con descuento', (tester) async {
        final api = FakeApiClient(
          respuestas: _respuestas(tema, {
            ApiConstants.carrito: {
              'success': true,
              'carrito': {
                'items': [
                  {
                    'producto_id': 36,
                    'carrito_item_id': 151,
                    'nombre': 'Fresa Matcha Bliss',
                    'precio_unitario': '90.00',
                    'precio_original': '100.00',
                    'cantidad': 2,
                    'tiene_descuento': true,
                    'promo_nombre': 'Temporada de fresas',
                  },
                  {
                    'producto_id': 12,
                    'carrito_item_id': 152,
                    'nombre': 'Pay de limón',
                    'precio_unitario': '50.00',
                    'precio_original': '50.00',
                    'cantidad': 1,
                    'tamano': 'grande',
                  },
                ],
              },
            },
          }),
        );
        await _montar(
          tester,
          tema,
          api,
          CartScreen(
            viewModel: CartViewModel(
              carrito: CartProvider(repo: CarritoRepositoryRemote(api: api)),
              sesionIniciada: () => true,
            ),
          ),
        );
        expect(find.text('Fresa Matcha Bliss'), findsOneWidget);
        _sinTextosMalos(tester, 'carrito');
      });

      for (final abierto in [true, false]) {
        testWidgets('pago: recoger y domicilio'
            '${abierto ? '' : ', con la sucursal cerrada'}', (tester) async {
          final api = FakeApiClient(
            respuestas: _respuestas(tema, {
              ApiConstants.configuracionSeccion('contacto'): {
                'success': true,
                'config': {
                  'direccion': 'Av. Revolución 100',
                  'horarios': [
                    {'sucursal': 'Sucursal Centro', 'horario': 'Lun - Dom 8 a 21'},
                  ],
                },
              },
              ApiConstants.direcciones: {
                'success': true,
                'direcciones': [
                  {
                    'id': 2,
                    'alias': 'Trabajo',
                    'calle_numero': 'Juárez 9',
                    'colonia': 'Centro',
                    'tarifa': 40,
                    'referencias': 'Portón verde',
                  },
                  {'id': 3, 'alias': 'Rancho', 'calle_numero': 'Km 5', 'colonia': 'Lejos'},
                ],
              },
              ApiConstants.zonasColonias: {
                'success': true,
                'colonias': [
                  {'colonia': 'Centro', 'tarifa': '40.00'},
                ],
              },
            }),
          );
          await _montar(
            tester,
            tema,
            api,
            CheckoutScreen(
              viewModel: CheckoutViewModel(
                configRepo: ConfiguracionRepositoryRemote(api: api),
                direccionesRepo: DireccionesRepositoryRemote(api: api),
                pagosRepo: PagosRepositoryRemote(api: api),
                pasarela: _PasarelaFalsa(),
                totalCarrito: () => 300,
                confirmarPorConfirmar: (_) async => true,
                estaAbierto: () => abierto,
                esperar: (_) async {},
              ),
            ),
            alto: 3200,
          );
          expect(find.text('Finalizar Pedido'), findsOneWidget);
          // Con la sucursal cerrada sale «Fuera de servicio» sobre su tinte
          expect(find.text('Fuera de servicio'), abierto ? findsNothing : findsOneWidget);
          _sinTextosMalos(tester, 'pago, recoger');

          await tester.tap(find.text('Domicilio'));
          await _asentar(tester);
          _sinTextosMalos(tester, 'pago, domicilio');
        });
      }

      testWidgets('«Mis Pedidos»: activos e historial', (tester) async {
        final backend = BackendMisPedidos([
          miPedidoJson(id: 1, estado: 'pendiente'),
          miPedidoJson(id: 2, estado: 'en_preparacion'),
          miPedidoJson(id: 3, estado: 'listo', porConfirmar: true),
          miPedidoJson(id: 4, estado: 'asignado', domicilio: true),
          miPedidoJson(id: 5, estado: 'en_camino', domicilio: true),
          miPedidoJson(id: 6, estado: 'entregado', domicilio: true),
          miPedidoJson(id: 7, estado: 'completado'),
          miPedidoJson(id: 8, estado: 'cancelado'),
          miPedidoJson(id: 9, estado: 'entrega_fallida', domicilio: true),
        ]);
        final api = backend.api;
        for (final r in _respuestas(tema, const {}).entries) {
          api.responder(r.key, r.value as Map<String, dynamic>);
        }
        final pantalla = OrdersScreen(
          viewModel: OrdersViewModel(repo: PedidosRepositoryRemote(api: api)),
        );
        await _montar(
          tester,
          tema,
          api,
          pantalla,
          alto: 3600,
          antesDeAsentar: () async {
            tester
                .element(find.byWidget(pantalla))
                .read<NavigationProvider>()
                .setSelectedIndex(3);
          },
        );
        expect(find.text('PIER-261031-0001'), findsOneWidget);
        _sinTextosMalos(
          tester,
          'pedidos activos',
          ignorarDentroDe: [_pestanaElegida('Activos')],
        );

        await tester.tap(find.text('Historial'));
        await _asentar(tester);
        expect(find.text('PIER-261031-0008'), findsOneWidget);
        _sinTextosMalos(
          tester,
          'historial',
          ignorarDentroDe: [_pestanaElegida('Historial')],
        );
      });

      for (final (estado, domicilio) in [
        ('pendiente', false),
        ('listo', false),
        ('en_camino', true),
        ('entregado', true),
        ('cancelado', false),
        ('entrega_fallida', true),
      ]) {
        testWidgets('detalle de un pedido $estado', (tester) async {
          final json = {
            'id': 7,
            'numero': 'PIER-261010-0007',
            'estado': estado,
            'tipo_entrega': domicilio ? 'domicilio' : 'pickup',
            'total': 300,
            'horario_recogida': '10:00 - 11:00',
            'notas': 'Sin nuez',
            'created_at': '2026-10-10T15:05:00.000Z',
          };
          final api = FakeApiClient(
            respuestas: _respuestas(tema, {
              ApiConstants.pedidoById('7'): {
                'success': true,
                'pedido': json,
                'items': [
                  {
                    'nombre_producto': 'Chocoflan',
                    'cantidad': 2,
                    'precio_unitario': 150,
                    'subtotal': 300,
                    'tamano': 'grande',
                  },
                ],
              },
            }),
          );
          final pedido = Order.fromJson(json);
          await _montar(
            tester,
            tema,
            api,
            OrderDetailScreen(
              order: pedido,
              viewModel: OrderDetailViewModel(
                repo: PedidosRepositoryRemote(api: api),
                pedido: pedido,
              ),
            ),
            alto: 3200,
          );
          _sinTextosMalos(tester, 'detalle del pedido $estado');
        });
      }

      testWidgets('«Mis Favoritos» y el aviso si no se pudo quitar', (
        tester,
      ) async {
        final api = FakeApiClient(
          respuestas: _respuestas(tema, {
            ApiConstants.favoritos: {
              'success': true,
              'favoritos': [
                {'id': 36, 'nombre': 'Fresa Matcha Bliss', 'categoria': 'Pasteles'},
                {'id': 40, 'nombre': 'Pay de queso', 'categoria': 'Pays'},
              ],
            },
            ApiConstants.favoritoById('36'): {'success': false},
          }),
        );
        await _montar(
          tester,
          tema,
          api,
          FavoritesScreen(
            viewModel: FavoritesViewModel(
              favoritosRepo: FavoritosRepositoryRemote(api: api),
              productosRepo: ProductosRepositoryRemote(api: api),
              registrarInteres: (_) {},
            ),
          ),
        );
        expect(find.text('2 productos guardados'), findsOneWidget);
        _sinTextosMalos(tester, 'favoritos');

        await tester.tap(find.byIcon(Icons.favorite_rounded).first);
        await _asentar(tester);
        expect(find.text('Error al quitar de favoritos'), findsOneWidget);
        _sinTextosMalos(tester, 'aviso de favoritos');
      });

      testWidgets('«Mis Reseñas» en cada estado', (tester) async {
        final api = FakeApiClient(
          respuestas: _respuestas(tema, {
            ApiConstants.misResenas: {
              'success': true,
              'resenas': [
                {
                  'id': 7,
                  'rating': 4,
                  'comentario': 'Muy esponjoso',
                  'estado': 'aprobada',
                  'producto_nombre': 'Fresa Matcha Bliss',
                  'respuesta_negocio': 'Gracias',
                },
                {
                  'id': 8,
                  'rating': 2,
                  'comentario': 'Llegó tarde',
                  'estado': 'rechazada',
                  'producto_nombre': 'Red Velvet',
                  'motivo_rechazo': 'Lenguaje inapropiado',
                },
                {
                  'id': 9,
                  'rating': 5,
                  'comentario': 'Riquísimo',
                  'estado': 'pendiente',
                  'producto_nombre': 'Chocoflan',
                },
              ],
            },
          }),
        );
        await _montar(
          tester,
          tema,
          api,
          MyReviewsScreen(
            viewModel: MyReviewsViewModel(repo: ResenasRepositoryRemote(api: api)),
          ),
          alto: 3000,
        );
        expect(find.text('Red Velvet'), findsOneWidget);
        _sinTextosMalos(tester, 'reseñas');
      });
    });
  }
}
