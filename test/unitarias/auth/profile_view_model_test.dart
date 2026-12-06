// test/unitarias/auth/profile_view_model_test.dart — «Mi Perfil» (MVVM, Fase 3) sin
// red: los repositorios tipan favoritos y el detalle del pedido, y el
// ViewModel lleva las dos secciones y «Volver a pedir».
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/more/view_model/profile_view_model.dart';

import '../../fakes/fake_api_client.dart';

const String _favoritos = ApiConstants.favoritos;
const String _pedidos = ApiConstants.misPedidos;
final String _detalle9 = ApiConstants.pedidoById('9');

final Map<String, dynamic> _conDatos = {
  _favoritos: {
    'success': true,
    'favoritos': [
      {'id': 36, 'nombre': 'Fresa Matcha Bliss', 'precio_chico': '320'},
      'basura',
    ],
  },
  _pedidos: {
    'success': true,
    'pedidos': [
      {'id': 9, 'numero': 'PIER-9', 'estado': 'entregado', 'total': '640'},
    ],
  },
};

ProfileViewModel _vm(FakeApiClient api) => ProfileViewModel(
      favoritosRepo: FavoritosRepositoryRemote(api: api),
      pedidosRepo: PedidosRepositoryRemote(api: api),
    );

/// Carrito falso: registra (id, cantidad, tamaño, temperatura), rechaza los
/// productos de [rechazar] y en los de [cerrar] el cliente cierra la hoja
/// (null).
class _Carrito {
  _Carrito({this.rechazar = const {}, this.cerrar = const {}});

  final Set<String> rechazar;
  final Set<String> cerrar;
  final List<(String, int, String, Temperatura?)> lineas = [];

  Future<bool?> agregar(
      Product p, int cantidad, String tamano, Temperatura? temperatura) {
    lineas.add((p.id, cantidad, tamano, temperatura));
    if (cerrar.contains(p.id)) return Future.value();
    return Future.value(!rechazar.contains(p.id));
  }
}

void main() {
  group('Repositorios', () {
    test('listarProductos tipa, marca activos e ignora lo que no es objeto',
        () async {
      final api = FakeApiClient(respuestas: _conDatos);

      final lista = await FavoritosRepositoryRemote(api: api).listarProductos();

      expect(lista.map((p) => p.id), ['36']);
      expect(lista.first.disponible, isTrue);
      expect(api.llamo(_favoritos, metodo: 'GET-Auth'), isTrue);
    });

    test('listarProductos lanza ApiException si el backend falla', () async {
      final api = FakeApiClient()..fallar(_favoritos, 'Token expirado');
      await expectLater(
        FavoritosRepositoryRemote(api: api).listarProductos(),
        throwsA(isA<ApiException>()),
      );
    });

    test('itemsDelPedido lee producto_id e imagen', () async {
      final api = FakeApiClient(
        respuestas: {
          _detalle9: {
            'success': true,
            'items': [
              {
                'producto_id': 36,
                'nombre_producto': 'Fresa Matcha Bliss',
                'cantidad': '2',
                'precio_unitario': '320',
                'imagen_url': 'https://x/fresa.jpg',
              },
            ],
          },
        },
      );

      final items = await PedidosRepositoryRemote(api: api).itemsDelPedido('9');

      expect(items.single.productoId, '36');
      expect(items.single.cantidad, 2);
      expect(items.single.imagenUrl, 'https://x/fresa.jpg');
    });

    test('itemsDelPedido lanza ApiException si el backend falla', () async {
      final api = FakeApiClient()..fallar(_detalle9, 'Pedido no encontrado');
      await expectLater(
        PedidosRepositoryRemote(api: api).itemsDelPedido('9'),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('ProfileViewModel', () {
    test('arranca cargando las dos secciones', () {
      final vm = _vm(FakeApiClient());
      expect(vm.cargandoFavoritos, isTrue);
      expect(vm.cargandoPedidos, isTrue);
    });

    test('carga favoritos y pedidos', () async {
      final vm = _vm(FakeApiClient(respuestas: _conDatos));
      await vm.cargar();

      expect(vm.cargandoFavoritos, isFalse);
      expect(vm.cargandoPedidos, isFalse);
      expect(vm.favoritos.single.nombre, 'Fresa Matcha Bliss');
      expect(vm.pedidos.single.numero, 'PIER-9');
    });

    test('si una sección falla la otra se carga igual', () async {
      final api = FakeApiClient(respuestas: _conDatos)
        ..fallar(_favoritos, 'Sin conexión');
      final vm = _vm(api);
      await vm.cargar();

      expect(vm.favoritos, isEmpty);
      expect(vm.cargandoFavoritos, isFalse);
      expect(vm.pedidos, hasLength(1));
    });

    test('reordenar agrega los productos con producto_id; el que ya no '
        'existe cuenta en el total (#395)', () async {
      final api = FakeApiClient(
        respuestas: {
          _detalle9: {
            'success': true,
            'items': [
              {
                'producto_id': 36,
                'nombre_producto': 'Fresa',
                'cantidad': 2,
                'tamano': 'grande',
                'precio_unitario': '450',
              },
              {'nombre_producto': 'Sin id', 'cantidad': 1},
              {'producto_id': 40, 'nombre_producto': 'Pay', 'precio_unitario': 90},
            ],
          },
        },
      );
      final vm = _vm(api);
      final carrito = _Carrito();
      final durante = <String?>[];
      vm.addListener(() => durante.add(vm.reordenandoId));

      final r = await vm.reordenar('9', agregar: carrito.agregar);

      expect(r.resultado, ResultadoReorden.parcial);
      expect((r.agregados, r.total), (2, 3));
      expect(carrito.lineas, [
        ('36', 2, 'grande', null),
        ('40', 1, 'chico', null),
      ]);
      expect(durante, ['9', null]);
      expect(vm.reordenandoId, isNull);
    });

    test('reordenar sin productos o con error avisa sinProductos', () async {
      final api = FakeApiClient()..fallar(_detalle9, 'Pedido no encontrado');
      final carrito = _Carrito();

      final r = await _vm(api).reordenar('9', agregar: carrito.agregar);

      expect(r.resultado, ResultadoReorden.sinProductos);
      expect(carrito.lineas, isEmpty);
    });

    test('reordenar sin ningún producto_id avisa ningunoAgregado', () async {
      final api = FakeApiClient(
        respuestas: {
          _detalle9: {
            'success': true,
            'items': [
              {'nombre_producto': 'Sin id', 'cantidad': 1},
            ],
          },
        },
      );

      final r = await _vm(api).reordenar('9', agregar: _Carrito().agregar);

      expect(r.resultado, ResultadoReorden.ningunoAgregado);
    });

    test('no reordena dos pedidos a la vez', () async {
      final api = FakeApiClient(
        respuestas: {
          _detalle9: {'success': true, 'items': <Object>[]},
        },
      )..demorar(_detalle9, const Duration(milliseconds: 20));
      final vm = _vm(api);
      final carrito = _Carrito();

      final primero = vm.reordenar('9', agregar: carrito.agregar);
      final segundo = await vm.reordenar('9', agregar: carrito.agregar);
      await primero;

      expect(segundo.resultado, ResultadoReorden.ocupado);
      expect(api.llamadas, hasLength(1));
    });
  });

  group('ProfileViewModel: «Volver a pedir» con bebidas (#395)', () {
    FakeApiClient conItems(List<Map<String, dynamic>> items) =>
        FakeApiClient(respuestas: {
          _detalle9: {'success': true, 'items': items},
        });

    test('repite la temperatura de cada bebida', () async {
      final carrito = _Carrito();
      final r = await _vm(conItems([
        {'producto_id': 61, 'nombre_producto': 'Moka', 'cantidad': 1, 'tamano': 'chico', 'temperatura': 'fria'},
      ])).reordenar('9', agregar: carrito.agregar);

      expect(r.resultado, ResultadoReorden.agregado);
      expect(carrito.lineas, [('61', 1, 'chico', Temperatura.fria)]);
    });

    test('si llegó sin elegir manda null y el servidor pregunta', () async {
      final carrito = _Carrito();
      await _vm(conItems([
        {'producto_id': 61, 'nombre_producto': 'Matcha', 'cantidad': 1, 'tamano': 'chico', 'temperatura': 'sin_elegir'},
      ])).reordenar('9', agregar: carrito.agregar);

      expect(carrito.lineas, [('61', 1, 'chico', null)]);
    });

    test('«X de Y» cuenta productos distintos, no piezas', () async {
      final carrito = _Carrito(rechazar: {'62'});
      final r = await _vm(conItems([
        {'producto_id': 61, 'nombre_producto': 'Moka', 'cantidad': 3, 'tamano': 'chico', 'temperatura': 'fria'},
        {'producto_id': 62, 'nombre_producto': 'Matcha', 'cantidad': 1, 'tamano': 'chico', 'temperatura': 'caliente'},
      ])).reordenar('9', agregar: carrito.agregar);

      // 3 Mokas y 1 Matcha son 2 productos; el Matcha no se agregó.
      expect(r.resultado, ResultadoReorden.parcial);
      expect((r.agregados, r.total), (1, 2));
    });
  });

  group('ProfileViewModel: cerrar la hoja al volver a pedir (#395)', () {
    test('si se cierra la hoja de todas las bebidas no es una falla',
        () async {
      final api = FakeApiClient(respuestas: {
        _detalle9: {
          'success': true,
          'items': [
            {'producto_id': 62, 'nombre_producto': 'Matcha', 'cantidad': 1, 'tamano': 'chico', 'temperatura': 'sin_elegir'},
          ],
        },
      });

      final r = await _vm(api)
          .reordenar('9', agregar: _Carrito(cerrar: {'62'}).agregar);

      expect(r.resultado, ResultadoReorden.cancelado);
    });

    test('si una se cierra y otra falla, sí es una falla', () async {
      final api = FakeApiClient(respuestas: {
        _detalle9: {
          'success': true,
          'items': [
            {'producto_id': 61, 'nombre_producto': 'Moka', 'cantidad': 1},
            {'producto_id': 62, 'nombre_producto': 'Matcha', 'cantidad': 1},
          ],
        },
      });

      final r = await _vm(api).reordenar('9',
          agregar: _Carrito(rechazar: {'61'}, cerrar: {'62'}).agregar);

      expect(r.resultado, ResultadoReorden.ningunoAgregado);
    });
  });
}
