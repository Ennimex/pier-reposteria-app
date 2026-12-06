// test/aceptacion/carrito_checkout/bebidas_temperatura_test.dart —
// escenarios Gherkin de las bebidas frías o calientes (#395), sin red. El
// backend falso se porta como el real: con exigir_temperatura y sin
// temperatura responde ELIGE_TEMPERATURA con los dos precios, y GET /carrito
// devuelve el renglón con la temperatura que se mandó.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/demanda_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_temperatura.dart';
import 'package:pier_reposteria/ui/products/view_model/product_detail_view_model.dart';
import 'package:pier_reposteria/ui/products/widgets/product_detail_screen.dart';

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

void main() {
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
