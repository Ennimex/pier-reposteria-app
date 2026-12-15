// test/unitarias/carrito_checkout/compras_provider_test.dart — el bloqueo del
// pago: en producción decide con la llave pública de Stripe que da
// GET /pagos/config (pk_live_ abre; pk_test_, vacía o sin respuesta bloquea),
// al abrir la app y al volver a primer plano; en dev y staging no bloquea ni
// pregunta. Desde la 2.6.3 solo bloquea el pago: CartProvider agrega al
// carrito aunque la llave sea de prueba.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/carrito_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/pagos_repository.dart';
import 'package:pier_reposteria/data/repositories/pagos_repository_remote.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/state/compras_provider.dart';

import '../../fakes/fake_api_client.dart';

/// Un backend al que no se llega (sin red).
class _PagosSinRed implements PagosRepository {
  @override
  Future<Map<String, dynamic>> config() async => throw Exception('sin red');

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

Map<String, dynamic> _llave(String llave) =>
    {'success': true, 'publishableKey': llave};

ComprasProvider _enProduccion(FakeApiClient api) => ComprasProvider(
      pagos: PagosRepositoryRemote(api: api),
      ambiente: Ambiente.prod,
    );

int _peticiones(FakeApiClient api) =>
    api.llamadas.where((l) => l.endpoint == ApiConstants.stripeConfig).length;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ComprasProvider en producción', () {
    test('empieza con el pago bloqueado y una llave pk_live_ lo abre',
        () async {
      final api = FakeApiClient(); // por omisión responde pk_live_prueba
      final compras = _enProduccion(api);
      var avisos = 0;
      compras.addListener(() => avisos++);
      expect(compras.pagoBloqueado, isTrue);

      await compras.revisar();

      expect(compras.pagoBloqueado, isFalse);
      expect(avisos, 1);
      expect(_peticiones(api), 1);
    });

    test('una llave pk_test_ lo deja bloqueado', () async {
      final api = FakeApiClient()
        ..responder(ApiConstants.stripeConfig, _llave('pk_test_abc'));
      final compras = _enProduccion(api);
      var avisos = 0;
      compras.addListener(() => avisos++);

      await compras.revisar();

      expect(compras.pagoBloqueado, isTrue);
      expect(avisos, 0, reason: 'no cambió: no avisa');
    });

    test('sin llave en la respuesta, bloqueado', () async {
      final api = FakeApiClient()
        ..responder(ApiConstants.stripeConfig, {'success': true});
      final compras = _enProduccion(api);
      await compras.revisar();
      expect(compras.pagoBloqueado, isTrue);
    });

    test('si el servidor rechaza la llamada, bloqueado', () async {
      final api = FakeApiClient()
        ..fallar(ApiConstants.stripeConfig, 'Servidor caído');
      final compras = _enProduccion(api);
      await compras.revisar();
      expect(compras.pagoBloqueado, isTrue);
    });

    test('sin red (la petición lanza), bloqueado y sin lanzar', () async {
      final compras =
          ComprasProvider(pagos: _PagosSinRed(), ambiente: Ambiente.prod);
      await compras.revisar();
      expect(compras.pagoBloqueado, isTrue);
    });

    test('se vuelve a bloquear si la llave deja de ser real', () async {
      final api = FakeApiClient();
      final compras = _enProduccion(api);
      var avisos = 0;
      compras.addListener(() => avisos++);
      await compras.revisar();
      expect(compras.pagoBloqueado, isFalse);

      api.responder(ApiConstants.stripeConfig, _llave('pk_test_abc'));
      await compras.revisar();

      expect(compras.pagoBloqueado, isTrue);
      expect(avisos, 2);
    });

    test('dos revisiones a la vez hacen una sola petición', () async {
      final api = FakeApiClient()
        ..demorar(ApiConstants.stripeConfig, const Duration(milliseconds: 30));
      final compras = _enProduccion(api);

      await Future.wait([compras.revisar(), compras.revisar()]);

      expect(_peticiones(api), 1);
      expect(compras.pagoBloqueado, isFalse);
    });

    test('la nota termina en punto (#406)', () {
      expect(ComprasProvider.aviso, endsWith('WhatsApp.'));
      expect(ComprasProvider.aviso, startsWith('Pronto podrás pagar'));
    });
  });

  group('ComprasProvider fuera de producción', () {
    for (final ambiente in [Ambiente.dev, Ambiente.staging]) {
      test('en ${ambiente.name} no bloquea ni pregunta, aunque la llave sea '
          'de prueba', () async {
        final api = FakeApiClient()
          ..responder(ApiConstants.stripeConfig, _llave('pk_test_abc'));
        final compras = ComprasProvider(
          pagos: PagosRepositoryRemote(api: api),
          ambiente: ambiente,
        )..iniciar();

        await compras.revisar();

        expect(compras.enProduccion, isFalse);
        expect(compras.pagoBloqueado, isFalse);
        expect(_peticiones(api), 0);
        compras.dispose();
      });
    }
  });

  testWidgets('al abrir pregunta una vez y al volver a primer plano vuelve a '
      'preguntar', (tester) async {
    final api = FakeApiClient()
      ..responder(ApiConstants.stripeConfig, _llave('pk_test_abc'));
    final compras = _enProduccion(api)..iniciar();
    await tester.pump();
    expect(_peticiones(api), 1);
    expect(compras.pagoBloqueado, isTrue);

    // Pedro puso la llave real; el cliente regresa a la app.
    api.responder(ApiConstants.stripeConfig, _llave('pk_live_real'));
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    expect(_peticiones(api), 2);
    expect(compras.pagoBloqueado, isFalse);
    compras.dispose();
  });

  group('CartProvider con el pago bloqueado (desde la 2.6.3 sí agrega)', () {
    final producto = Product(
      id: '61',
      nombre: 'Moka',
      descripcion: '',
      precio: 60,
      categoria: 'Cafetería',
      imagenUrl: '',
    );

    for (final (caso, api) in [
      (
        'con la llave de prueba',
        FakeApiClient()
          ..responder(ApiConstants.stripeConfig, _llave('pk_test_abc')),
      ),
      (
        'sin respuesta de /pagos/config',
        FakeApiClient()..fallar(ApiConstants.stripeConfig, 'Servidor caído'),
      ),
    ]) {
      test('$caso, addItem manda el alta al servidor', () async {
        api.responder(ApiConstants.carrito, {
          'success': true,
          'carrito': {'items': <Object>[]},
        });
        final compras = _enProduccion(api);
        await compras.revisar();
        expect(compras.pagoBloqueado, isTrue);
        final cart = CartProvider(repo: CarritoRepositoryRemote(api: api));

        final resultado = await cart.addItem(producto);

        expect(resultado, isNull);
        expect(api.llamo(ApiConstants.carrito, metodo: 'POST-Auth'), isTrue);
        expect(cart.agregando('61'), isFalse);
      });
    }
  });
}
