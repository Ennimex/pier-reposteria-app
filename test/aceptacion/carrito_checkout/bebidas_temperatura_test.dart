// test/aceptacion/carrito_checkout/bebidas_temperatura_test.dart —
// escenarios Gherkin de las bebidas frías o calientes (#395), sin red. El
// backend falso se porta como el real: con exigir_temperatura y sin
// temperatura responde ELIGE_TEMPERATURA con los dos precios, y GET /carrito
// devuelve el renglón con la temperatura que se mandó.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/carrito_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/demanda_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/cart/view_model/cart_view_model.dart';
import 'package:pier_reposteria/ui/cart/widgets/cart_screen.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_temperatura.dart';
import 'package:pier_reposteria/ui/favorites/view_model/favorites_view_model.dart';
import 'package:pier_reposteria/ui/favorites/widgets/favorites_screen.dart';
import 'package:pier_reposteria/ui/more/view_model/profile_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/profile_screen.dart';
import 'package:pier_reposteria/ui/products/view_model/product_detail_view_model.dart';
import 'package:pier_reposteria/ui/products/widgets/product_detail_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/producto_catalogo_card.dart';
import 'package:pier_reposteria/ui/products/widgets/products_screen.dart';
import 'package:provider/provider.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

const String _pide = '¿Caliente o fría? Elige cómo quieres "Moka"';

Product _moka({bool conOpcion = true}) => Product(
      id: '61',
      nombre: 'Moka',
      descripcion: 'Café con chocolate',
      precio: 60,
      categoria: 'Cafetería',
      imagenUrl: '',
      opcionTemperatura: conOpcion,
    );

/// Backend falso de la tienda con el Moka. [conOpcion]: se sirve frío o
/// caliente. Las altas quedan en [altas] (el cuerpo de cada POST /carrito).
FakeApiClient _backend({
  bool conOpcion = true,
  List<Map<String, dynamic>>? altas,
}) {
  final cuerpos = altas ?? [];
  return FakeApiClient(respuestas: {
    ApiConstants.productoById('61'): {
      'success': true,
      'producto': {'opcion_temperatura': conOpcion},
      'resenas': <Map<String, dynamic>>[],
    },
    ApiConstants.recomendaciones('61'): {
      'success': true,
      'recomendaciones': <Map<String, dynamic>>[],
    },
    ApiConstants.productos: {
      'success': true,
      'productos': <Map<String, dynamic>>[],
    },
    ApiConstants.promocionesActivas: {
      'success': true,
      'promociones': <Map<String, dynamic>>[],
    },
    ApiConstants.login: {
      'success': true,
      'token': 'jwt',
      'user': {'id': 1, 'email': 'ana@pier.mx', 'rol': 'cliente'},
    },
    ApiConstants.favoritosIds: {'success': true, 'ids': <int>[]},
    ApiConstants.carrito: (LlamadaApi llamada) {
      if (llamada.metodo == 'POST-Auth') {
        final cuerpo = llamada.body ?? const <String, dynamic>{};
        if (conOpcion &&
            cuerpo['temperatura'] == null &&
            cuerpo['exigir_temperatura'] == true) {
          return {
            'success': false,
            'codigo': 'ELIGE_TEMPERATURA',
            'message': _pide,
            'temperaturas': [
              {'temperatura': 'caliente', 'precio': 60},
              {'temperatura': 'fria', 'precio': 60},
            ],
          };
        }
        cuerpos.add(Map<String, dynamic>.from(cuerpo));
        return {'success': true};
      }
      return {
        'success': true,
        'carrito': {
          'items': [
            for (final (i, alta) in cuerpos.indexed)
              {
                'producto_id': 61,
                'carrito_item_id': 300 + i,
                'nombre': 'Moka',
                'precio_unitario': '60.00',
                'cantidad': alta['cantidad'],
                'tamano': alta['tamano'],
                'temperatura': alta['temperatura'],
                'opcion_temperatura': conOpcion,
              },
          ],
        },
      };
    },
  });
}

/// Página anfitriona: abre el detalle con push para que «Añadir», que cierra
/// el detalle al agregar, tenga a dónde regresar.
class _Anfitrion extends StatelessWidget {
  const _Anfitrion(this.producto, this.viewModel);

  final Product producto;
  final ProductDetailViewModel viewModel;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => ProductDetailScreen(
                        product: producto, viewModel: viewModel))),
            child: const Text('Abrir'),
          ),
        ),
      );
}

/// Abre el detalle de [producto] con la sesión de Ana. Devuelve su ViewModel
/// para ver lo que quedó elegido.
Future<ProductDetailViewModel> _abrirDetalle(
  WidgetTester tester,
  FakeApiClient api,
  Product producto,
) async {
  tester.view.physicalSize = const Size(1080, 4200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final vm = ProductDetailViewModel(
    producto: producto,
    productosRepo: ProductosRepositoryRemote(api: api),
    favoritosRepo: FavoritosRepositoryRemote(api: api),
    resenasRepo: ResenasRepositoryRemote(api: api),
    demandaRepo: DemandaRepositoryRemote(api: api),
  );
  await tester.pumpApp(_Anfitrion(producto, vm), api: api);
  await tester.iniciarSesion(find.byType(_Anfitrion));
  await tester.tap(find.text('Abrir'));
  await tester.pumpAndSettle();
  return vm;
}

Future<void> _anadir(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Añadir'));
  await tester.tap(find.text('Añadir'));
}

/// Lo que responde el servidor si la bebida pide la temperatura.
Map<String, dynamic> _pideElegirla() => {
      'success': false,
      'codigo': 'ELIGE_TEMPERATURA',
      'message': _pide,
      'temperaturas': [
        {'temperatura': 'caliente', 'precio': 60},
        {'temperatura': 'fria', 'precio': 60},
      ],
    };

/// /carrito como el servidor real para el Moka: sin temperatura la pide; con
/// ella acepta, y GET devuelve los renglones aceptados.
RespuestaDinamica _carritoQuePide() {
  var aceptados = 0;
  return (LlamadaApi llamada) {
    if (llamada.metodo == 'POST-Auth') {
      if (llamada.body?['temperatura'] == null) return _pideElegirla();
      aceptados++;
      return {'success': true};
    }
    return {
      'success': true,
      'carrito': {
        'items': [
          if (aceptados > 0)
            {
              'producto_id': 61,
              'carrito_item_id': 301,
              'nombre': 'Moka',
              'precio_unitario': '60.00',
              'cantidad': aceptados,
              'tamano': 'chico',
              'temperatura': 'fria',
              'opcion_temperatura': true,
            },
        ],
      },
    };
  };
}

/// El catálogo con el Moka y la sesión de Ana; [carrito] responde /carrito.
Future<FakeApiClient> _abrirCatalogo(
  WidgetTester tester,
  RespuestaDinamica carrito, {
  List<Map<String, dynamic>> promociones = const [],
}) async {
  tester.view.physicalSize = const Size(1080, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = FakeApiClient(respuestas: {
    ApiConstants.productos: {
      'success': true,
      'productos': [
        {
          'id': 61,
          'nombre': 'Moka',
          'descripcion': 'Café con chocolate',
          'precio_chico': 60,
          'categoria': 'Cafetería',
          'imagen_url': '',
          'activo': true,
          'opcion_temperatura': true,
        },
      ],
    },
    ApiConstants.promocionesActivas: {
      'success': true,
      'promociones': promociones,
    },
    ApiConstants.categorias: {
      'success': true,
      'categorias': <Map<String, dynamic>>[],
    },
    ApiConstants.filtros: {
      'success': true,
      'filtros': {
        'sabores': ['Todos'],
        'tamanos': ['Chico'],
        'tipos': <String>[],
      },
    },
    ApiConstants.login: {
      'success': true,
      'token': 'jwt',
      'user': {'id': 1, 'email': 'ana@pier.mx', 'rol': 'cliente'},
    },
    ApiConstants.favoritosIds: {'success': true, 'ids': <int>[]},
    ApiConstants.carrito: carrito,
  });
  await tester.pumpApp(const ProductsScreen(), api: api);
  await tester.iniciarSesion(find.byType(ProductsScreen));
  await tester.pumpAndSettle();
  return api;
}

/// Los cuerpos de los POST /carrito, en orden.
List<Map<String, dynamic>?> _posts(FakeApiClient api) => [
      for (final l in api.llamadas)
        if (l.endpoint == ApiConstants.carrito && l.metodo == 'POST-Auth') l.body,
    ];

int _renglones(WidgetTester tester, Type pantalla) =>
    tester.element(find.byType(pantalla)).read<CartProvider>().itemCount;

void _escenariosDesdeTarjetas() {
  group('#395 Bebidas frías o calientes desde las tarjetas', () {
    // Escenario: agregar desde una tarjeta abre la hoja
    //   Dado que en el catálogo hay una bebida que se sirve fría o caliente
    //   Cuando toco su «+» y en la hoja elijo «Fría»
    //   Entonces se agrega fría
    testWidgets('Escenario: agregar desde una tarjeta abre la hoja',
        (tester) async {
      // Dado que en el catálogo hay una bebida que se sirve fría o caliente
      final api = await _abrirCatalogo(tester, _carritoQuePide());

      // Cuando toco su «+» y en la hoja elijo «Fría»
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      expect(find.byType(HojaTemperatura), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(HojaTemperatura), matching: find.text('Fría')));
      await tester.pumpAndSettle();

      // Entonces se agrega fría
      expect([for (final p in _posts(api)) p?['temperatura']], [null, 'fria']);
      expect(_renglones(tester, ProductsScreen), 1);
    });

    // Escenario: la hoja muestra el precio con la promoción
    //   Dado que el Moka tiene 10 % de descuento y la fría cuesta $65
    //   Cuando toco su «+»
    //   Entonces la hoja muestra $54 caliente y $59 fría (Math.round)
    testWidgets('Escenario: la hoja muestra el precio con la promoción',
        (tester) async {
      // Dado que el Moka tiene 10 % de descuento y la fría cuesta $65
      final api = await _abrirCatalogo(
          tester,
          (LlamadaApi l) => l.metodo == 'POST-Auth'
              ? {
                  'success': false,
                  'codigo': 'ELIGE_TEMPERATURA',
                  'message': _pide,
                  'temperaturas': [
                    {'temperatura': 'caliente', 'precio': 60},
                    {'temperatura': 'fria', 'precio': 65},
                  ],
                }
              : {'success': true, 'carrito': {'items': <Object>[]}},
          promociones: [
            {'producto_id': 61, 'tipo': 'temporada', 'descuento_porcentaje': 10},
          ]);

      // Cuando toco su «+»
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();

      // Entonces la hoja muestra $54 caliente y $59 fría (65 × 0.9 = 58.5)
      final hoja = find.byType(HojaTemperatura);
      expect(find.descendant(of: hoja, matching: find.text(r'$54')), findsOneWidget);
      expect(find.descendant(of: hoja, matching: find.text(r'$59')), findsOneWidget);
      expect(_posts(api), hasLength(1));
    });

    // Escenario: cerrar la hoja no agrega nada
    //   Dado que toqué el «+» de una bebida y salió la hoja
    //   Cuando la cierro sin elegir
    //   Entonces el carrito queda igual y no sale ningún error
    testWidgets('Escenario: cerrar la hoja no agrega nada', (tester) async {
      // Dado que toqué el «+» de una bebida y salió la hoja
      final api = await _abrirCatalogo(tester, _carritoQuePide());
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();

      // Cuando la cierro sin elegir
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      // Entonces el carrito queda igual y no sale ningún error
      expect(_posts(api), hasLength(1));
      expect(_renglones(tester, ProductsScreen), 0);
      expect(find.byType(SnackBar), findsNothing);
    });

    // Escenario: una bebida agotada no abre la hoja
    //   Dado que la bebida ya se agotó (la API revisa la existencia antes
    //   que la temperatura)
    //   Cuando toco su «+»
    //   Entonces sale «"Moka" está agotado» y no aparece la hoja
    testWidgets('Escenario: una bebida agotada no abre la hoja',
        (tester) async {
      // Dado que la bebida ya se agotó
      await _abrirCatalogo(
          tester,
          (LlamadaApi l) => l.metodo == 'POST-Auth'
              ? {'success': false, 'message': '"Moka" está agotado'}
              : {'success': true, 'carrito': {'items': <Object>[]}});

      // Cuando toco su «+»
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();

      // Entonces sale «"Moka" está agotado» y no aparece la hoja
      expect(find.text('"Moka" está agotado'), findsOneWidget);
      expect(find.byType(HojaTemperatura), findsNothing);
    });

    // Escenario: si el segundo alta vuelve a pedirla, la hoja no reaparece
    //   Dado que elegí «Fría» en la hoja
    //   Cuando el servidor vuelve a pedir la temperatura
    //   Entonces sale su mensaje y no se abre otra hoja
    testWidgets('Escenario: si el segundo alta vuelve a pedirla, la hoja no '
        'reaparece', (tester) async {
      final api = await _abrirCatalogo(
          tester,
          (LlamadaApi l) => l.metodo == 'POST-Auth'
              ? _pideElegirla()
              : {'success': true, 'carrito': {'items': <Object>[]}});
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();

      // Dado que elegí «Fría» en la hoja / Cuando el servidor vuelve a pedirla
      await tester.tap(find.descendant(
          of: find.byType(HojaTemperatura), matching: find.text('Fría')));
      await tester.pumpAndSettle();

      // Entonces sale su mensaje y no se abre otra hoja
      expect(find.text(_pide), findsOneWidget);
      expect(find.byType(HojaTemperatura), findsNothing);
      expect(_posts(api), hasLength(2));
    });

    // Escenario: mientras el servidor no confirma, nada cambia
    //   Dado que la conexión va lenta
    //   Cuando toco el «+» dos veces seguidas
    //   Entonces el «+» muestra que está cargando, el carrito no cambia
    //   hasta la respuesta y solo hay un alta
    testWidgets('Escenario: mientras el servidor no confirma, nada cambia',
        (tester) async {
      var aceptados = 0;
      final api = await _abrirCatalogo(tester, (LlamadaApi l) {
        if (l.metodo == 'POST-Auth') {
          aceptados++;
          return {'success': true};
        }
        return {
          'success': true,
          'carrito': {
            'items': [
              if (aceptados > 0)
                {
                  'producto_id': 61,
                  'carrito_item_id': 301,
                  'nombre': 'Moka',
                  'precio_unitario': '60.00',
                  'cantidad': aceptados,
                  'tamano': 'chico',
                  'temperatura': 'caliente',
                  'opcion_temperatura': true,
                },
            ],
          },
        };
      });
      // Dado que la conexión va lenta
      api.demorar(ApiConstants.carrito, const Duration(seconds: 2));

      // Cuando toco el «+» dos veces seguidas
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pump(const Duration(milliseconds: 300));
      // El segundo toque cae en el mismo «+», que ya muestra la carga.
      await tester.tap(
          find.descendant(
              of: find.byType(ProductoCatalogoCard),
              matching: find.byType(CircularProgressIndicator)),
          warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));

      // Entonces el «+» muestra que está cargando, el carrito no cambia...
      expect(
          find.descendant(
              of: find.byType(ProductoCatalogoCard),
              matching: find.byType(CircularProgressIndicator)),
          findsOneWidget);
      expect(_renglones(tester, ProductsScreen), 0);

      // ...hasta la respuesta, y solo hay un alta
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(_posts(api), hasLength(1));
      expect(_renglones(tester, ProductsScreen), 1);
    });

    // Escenario: si tarda más de 8 s aparece el aviso
    //   Dado que la conexión va muy lenta
    //   Cuando toco el «+»
    //   Entonces a los 8 s dice que seguimos agregando el producto
    testWidgets('Escenario: si tarda más de 8 s aparece el aviso',
        (tester) async {
      final api = await _abrirCatalogo(
          tester,
          (LlamadaApi l) => l.metodo == 'POST-Auth'
              ? {'success': true}
              : {'success': true, 'carrito': {'items': <Object>[]}});
      // Dado que la conexión va muy lenta
      api.demorar(ApiConstants.carrito, const Duration(seconds: 10));

      // Cuando toco el «+»
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pump(const Duration(seconds: 9));

      // Entonces a los 8 s dice que seguimos agregando el producto
      expect(
          find.text('La conexión está lenta: seguimos agregando «Moka» al '
              'carrito.'),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 12));
      await tester.pumpAndSettle();
    });

    // Escenario: desde Favoritos también pregunta
    //   Dado que tengo una bebida en Favoritos
    //   Cuando toco su «+» y en la hoja elijo «Fría»
    //   Entonces se agrega fría
    testWidgets('Escenario: desde Favoritos también pregunta', (tester) async {
      tester.view
        ..physicalSize = const Size(1440, 3040)
        ..devicePixelRatio = 3.5;
      addTearDown(tester.view.reset);
      // Dado que tengo una bebida en Favoritos
      final api = FakeApiClient(respuestas: {
        ApiConstants.favoritos: {
          'success': true,
          'favoritos': [
            {'id': 61, 'nombre': 'Moka', 'categoria': 'Cafetería'},
          ],
        },
        ApiConstants.login: {
          'success': true,
          'token': 'jwt',
          'user': {'id': 1, 'email': 'ana@pier.mx', 'rol': 'cliente'},
        },
        ApiConstants.carrito: _carritoQuePide(),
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
      await tester.pumpAndSettle();
      await tester.iniciarSesion(find.byType(FavoritesScreen));

      // Cuando toco su «+» y en la hoja elijo «Fría»
      await tester.tap(find.byIcon(LucideIcons.plus));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(HojaTemperatura), matching: find.text('Fría')));
      await tester.pumpAndSettle();

      // Entonces se agrega fría
      expect([for (final p in _posts(api)) p?['temperatura']], [null, 'fria']);
      expect(find.text('Moka agregado al carrito'), findsOneWidget);
    });
  });
}

void main() {
  _escenariosDesdeTarjetas();

  group('#395 Bebidas frías o calientes', () {
    // Escenario: elegir en el detalle
    //   Dado que veo una bebida que se sirve fría o caliente
    //   Cuando elijo «Fría» y toco «Añadir»
    //   Entonces se agrega fría y el carrito la muestra fría
    testWidgets('Escenario: elegir en el detalle', (tester) async {
      final altas = <Map<String, dynamic>>[];
      final api = _backend(altas: altas);
      // Dado que veo una bebida que se sirve fría o caliente
      await _abrirDetalle(tester, api, _moka());
      expect(find.text('¿Cómo la quieres?'), findsOneWidget);

      // Cuando elijo «Fría» y toco «Añadir»
      await tester.ensureVisible(find.text('Fría'));
      await tester.tap(find.text('Fría'));
      await tester.pump();
      await _anadir(tester);
      await tester.pumpAndSettle();

      // Entonces se agrega fría y el carrito la muestra fría
      expect(find.byType(HojaTemperatura), findsNothing);
      expect(altas.single['temperatura'], 'fria');
      expect(
          tester.element(find.byType(_Anfitrion)).read<CartProvider>().items.keys,
          contains('61_chico_fria'));
    });

    // Escenario: añadir sin elegir abre la hoja y marca el selector
    //   Dado que veo una bebida que se sirve fría o caliente
    //   Cuando toco «Añadir» sin elegir y en la hoja elijo «Fría»
    //   Entonces se agrega fría y el selector queda en «Fría»
    testWidgets('Escenario: añadir sin elegir abre la hoja y marca el selector',
        (tester) async {
      final altas = <Map<String, dynamic>>[];
      final api = _backend(altas: altas);
      // Dado que veo una bebida que se sirve fría o caliente
      final vm = await _abrirDetalle(tester, api, _moka());

      // Cuando toco «Añadir» sin elegir y en la hoja elijo «Fría»
      await _anadir(tester);
      await tester.pumpAndSettle();
      expect(find.byType(HojaTemperatura), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(HojaTemperatura), matching: find.text('Fría')));
      await tester.pumpAndSettle();

      // Entonces se agrega fría y el selector queda en «Fría»
      expect(altas.single['temperatura'], 'fria');
      expect(vm.temperatura, Temperatura.fria);
    });

    // Escenario: un producto sin la opción no pregunta
    //   Dado que veo un producto que no se sirve frío ni caliente
    //   Cuando toco «Añadir»
    //   Entonces se agrega sin temperatura y no aparece ninguna pregunta
    testWidgets('Escenario: un producto sin la opción no pregunta',
        (tester) async {
      final altas = <Map<String, dynamic>>[];
      final api = _backend(conOpcion: false, altas: altas);
      // Dado que veo un producto que no se sirve frío ni caliente
      await _abrirDetalle(tester, api, _moka(conOpcion: false));
      expect(find.text('¿Cómo la quieres?'), findsNothing);

      // Cuando toco «Añadir»
      await _anadir(tester);
      await tester.pumpAndSettle();

      // Entonces se agrega sin temperatura y no aparece ninguna pregunta
      expect(find.byType(HojaTemperatura), findsNothing);
      expect(altas.single['temperatura'], isNull);
    });

    // Escenario: el carrito muestra la temperatura
    //   Dado que en mi carrito hay un Moka frío y un Matcha que entró sin
    //   elegir (desde Alexa o una versión vieja de la app)
    //   Cuando abro el carrito
    //   Entonces el Moka dice «Chico · Fría» y el Matcha se marca sin elegir
    testWidgets('Escenario: el carrito muestra la temperatura', (tester) async {
      tester.view
        ..physicalSize = const Size(1440, 3040)
        ..devicePixelRatio = 3.5;
      addTearDown(tester.view.reset);
      // Dado que en mi carrito hay un Moka frío y un Matcha sin elegir
      final api = FakeApiClient(respuestas: {
        ApiConstants.carrito: {
          'success': true,
          'carrito': {
            'items': [
              {
                'producto_id': 61,
                'carrito_item_id': 301,
                'nombre': 'Moka',
                'precio_unitario': '60.00',
                'cantidad': 1,
                'tamano': 'chico',
                'temperatura': 'fria',
                'opcion_temperatura': true,
              },
              {
                'producto_id': 62,
                'carrito_item_id': 302,
                'nombre': 'Matcha',
                'precio_unitario': '60.00',
                'cantidad': 1,
                'tamano': 'chico',
                'temperatura': null,
                'opcion_temperatura': true,
              },
            ],
          },
        },
      });

      // Cuando abro el carrito
      await tester.pumpApp(
        CartScreen(
          viewModel: CartViewModel(
            carrito: CartProvider(repo: CarritoRepositoryRemote(api: api)),
            sesionIniciada: () => true,
          ),
        ),
        api: api,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      // Entonces el Moka dice «Chico · Fría» y el Matcha se marca sin elegir
      expect(find.text('Chico · Fría'), findsOneWidget);
      expect(find.text('Fría o caliente: sin elegir'), findsOneWidget);
    });

    // Escenario: volver a pedir repite la temperatura y pregunta cuando no la hay
    //   Dado un pedido anterior con un Moka frío y un Matcha que llegó sin
    //   elegir
    //   Cuando toco «Reordenar» y en la hoja elijo «Fría» para el Matcha
    //   Entonces se agregan los dos fríos
    testWidgets('Escenario: volver a pedir repite la temperatura y pregunta '
        'cuando no la hay', (tester) async {
      // Ancho de sobra: con la letra de prueba, el título «Historial de
      // Pedidos» no cabe en 411 dp (en el teléfono sí cabe).
      tester.view
        ..physicalSize = const Size(1080, 4200)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Dado un pedido anterior con un Moka frío y un Matcha sin elegir
      final api = FakeApiClient(respuestas: {
        ApiConstants.favoritos: {'success': true, 'favoritos': <Object>[]},
        ApiConstants.misPedidos: {
          'success': true,
          'pedidos': [
            {
              'id': 9,
              'numero': 'PIER-9',
              'estado': 'completado',
              'total': '120',
              'items': [
                {'nombre_producto': 'Moka', 'cantidad': 1},
                {'nombre_producto': 'Matcha', 'cantidad': 1},
              ],
            },
          ],
        },
        ApiConstants.pedidoById('9'): {
          'success': true,
          'items': [
            {'producto_id': 61, 'nombre_producto': 'Moka', 'cantidad': 1, 'tamano': 'chico', 'temperatura': 'fria'},
            {'producto_id': 62, 'nombre_producto': 'Matcha', 'cantidad': 1, 'tamano': 'chico', 'temperatura': 'sin_elegir'},
          ],
        },
        ApiConstants.carrito: (LlamadaApi l) => l.metodo == 'POST-Auth' &&
                l.body?['temperatura'] == null
            ? {
                'success': false,
                'codigo': 'ELIGE_TEMPERATURA',
                'message': '¿Caliente o fría? Elige cómo quieres "Matcha"',
                'temperaturas': [
                  {'temperatura': 'caliente', 'precio': 60},
                  {'temperatura': 'fria', 'precio': 60},
                ],
              }
            : {'success': true, 'carrito': {'items': <Object>[]}},
      });
      await tester.pumpApp(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => ProfileScreen(
                    viewModel: ProfileViewModel(
                      favoritosRepo: FavoritosRepositoryRemote(api: api),
                      pedidosRepo: PedidosRepositoryRemote(api: api),
                    ),
                  ),
                ),
              ),
              child: const Text('Abrir perfil'),
            ),
          ),
        ),
        api: api,
      );
      await tester.tap(find.text('Abrir perfil'));
      await tester.pumpAndSettle();

      // Cuando toco «Reordenar» y en la hoja elijo «Fría» para el Matcha
      // Mientras la hoja espera, «Reordenar» gira su indicador: se avanza
      // con pump en lugar de pumpAndSettle.
      await tester.tap(find.text('Reordenar'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Elige cómo quieres «Matcha».'), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(HojaTemperatura), matching: find.text('Fría')));
      await tester.pumpAndSettle();

      // Entonces se agregan los dos fríos
      final temperaturas = [
        for (final l in api.llamadas)
          if (l.endpoint == ApiConstants.carrito && l.metodo == 'POST-Auth')
            l.body?['temperatura'],
      ];
      expect(temperaturas, ['fria', null, 'fria']);
      expect(find.text('Productos agregados al carrito'), findsOneWidget);
    });

    // Escenario: mientras se agrega, «Añadir» espera
    //   Dado que elegí «Fría» y la conexión va lenta
    //   Cuando toco «Añadir» dos veces seguidas
    //   Entonces el botón muestra que está cargando y solo hay un alta
    testWidgets('Escenario: mientras se agrega, «Añadir» espera',
        (tester) async {
      final altas = <Map<String, dynamic>>[];
      final api = _backend(altas: altas)
        ..demorar(ApiConstants.carrito, const Duration(seconds: 2));
      final vm = await _abrirDetalle(tester, api, _moka());
      // Dado que elegí «Fría» y la conexión va lenta
      vm.elegirTemperatura(Temperatura.fria);
      await tester.pump();

      // Cuando toco «Añadir» dos veces seguidas
      await _anadir(tester);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byType(ElevatedButton), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));

      // Entonces el botón muestra que está cargando y solo hay un alta
      expect(
          find.descendant(
              of: find.byType(ElevatedButton),
              matching: find.byType(CircularProgressIndicator)),
          findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(
          api.llamadas.where(
              (l) => l.endpoint == ApiConstants.carrito && l.metodo == 'POST-Auth'),
          hasLength(1));
      expect(altas, hasLength(1));
    });
  });
}
