// test/unitarias/carrito_checkout/carrito_repository_test.dart — #395: el
// alta al carrito manda la temperatura y siempre exige elegirla, y la
// respuesta ELIGE_TEMPERATURA se vuelve EligeTemperaturaException. Sin red:
// el backend es un FakeApiClient.
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/carrito_repository_remote.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';

import '../../fakes/fake_api_client.dart';

const String _mensaje = '¿Caliente o fría? Elige cómo quieres "Moka"';

/// La respuesta 400 del backend cuando la bebida pide la temperatura.
Map<String, dynamic> _pideElegir(Object? temperaturas) => {
      'success': false,
      'codigo': 'ELIGE_TEMPERATURA',
      'message': _mensaje,
      'temperaturas': temperaturas,
    };

Future<void> _agregar(FakeApiClient api, {Temperatura? temperatura}) =>
    CarritoRepositoryRemote(api: api).agregar(
      productoId: 7,
      cantidad: 1,
      tamano: 'chico',
      temperatura: temperatura,
    );

void main() {
  group('CarritoRepositoryRemote.agregar (#395)', () {
    test('manda la temperatura elegida y exige elegirla', () async {
      final api = FakeApiClient()
        ..responder(ApiConstants.carrito, {'success': true});

      await _agregar(api, temperatura: Temperatura.fria);

      expect(api.ultima(ApiConstants.carrito)!.body, {
        'producto_id': 7,
        'cantidad': 1,
        'tamano': 'chico',
        'temperatura': 'fria',
        'exigir_temperatura': true,
      });
    });

    test('sin temperatura la manda en null y también exige elegirla',
        () async {
      final api = FakeApiClient()
        ..responder(ApiConstants.carrito, {'success': true});

      await _agregar(api);

      final cuerpo = api.ultima(ApiConstants.carrito)!.body!;
      expect(cuerpo.containsKey('temperatura'), isTrue);
      expect(cuerpo['temperatura'], isNull);
      expect(cuerpo['exigir_temperatura'], isTrue);
    });

    test('ELIGE_TEMPERATURA con sus dos opciones lanza '
        'EligeTemperaturaException', () async {
      final api = FakeApiClient()
        ..responder(
            ApiConstants.carrito,
            _pideElegir([
              {'temperatura': 'caliente', 'precio': 50},
              {'temperatura': 'fria', 'precio': '55.00'},
            ]));

      await expectLater(
        _agregar(api),
        throwsA(isA<EligeTemperaturaException>()
            .having((e) => e.message, 'message', _mensaje)
            .having((e) => e.codigo, 'codigo', 'ELIGE_TEMPERATURA')
            .having(
                (e) => [for (final o in e.opciones) (o.temperatura, o.precio)],
                'opciones',
                [(Temperatura.caliente, 50.0), (Temperatura.fria, 55.0)])),
      );
    });

    final malFormados = <(String, Object?)>[
      ('sin temperaturas', null),
      (
        'con una sola opción',
        [
          {'temperatura': 'caliente', 'precio': 50},
        ],
      ),
      (
        'con un precio que no es número',
        [
          {'temperatura': 'caliente', 'precio': 'abc'},
          {'temperatura': 'fria', 'precio': 55},
        ],
      ),
      (
        'con la misma temperatura dos veces',
        [
          {'temperatura': 'caliente', 'precio': 50},
          {'temperatura': 'caliente', 'precio': 50},
        ],
      ),
    ];
    for (final (caso, temperaturas) in malFormados) {
      test('ELIGE_TEMPERATURA $caso es un error común con el mensaje del '
          'servidor', () async {
        final api = FakeApiClient()
          ..responder(ApiConstants.carrito, _pideElegir(temperaturas));

        await expectLater(
          _agregar(api),
          throwsA(isA<ApiException>()
              .having((e) => e, 'tipo', isNot(isA<EligeTemperaturaException>()))
              .having((e) => e.message, 'message', _mensaje)),
        );
      });
    }

    test('los demás rechazos siguen siendo ApiException con su mensaje',
        () async {
      final api = FakeApiClient()
        ..fallar(ApiConstants.carrito, '"Moka" está agotado');

      await expectLater(
        _agregar(api),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', '"Moka" está agotado')),
      );
    });
  });
}
