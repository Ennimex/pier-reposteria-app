// test/unitarias/resenas/reporte_resena_test.dart — «Reportar» (#328, dentro
// de la app desde #407) y «Bloquear a este usuario» (#407) en las reseñas:
// en cuáles se ofrecen, qué manda POST /resenas/:id/reportes y qué pasa con
// cada respuesta, y que las reseñas de un bloqueado dejan de verse solo
// para la cuenta que lo bloqueó, en «Opiniones» y en el detalle.
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository_local.dart';
import 'package:pier_reposteria/data/repositories/demanda_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/reporte_contenido.dart';
import 'package:pier_reposteria/domain/models/resena_producto.dart';
import 'package:pier_reposteria/ui/products/view_model/product_detail_view_model.dart';
import 'package:pier_reposteria/ui/reviews/view_model/product_reviews_view_model.dart';
import 'package:pier_reposteria/ui/reviews/view_model/reporte_resena.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';

final String _reporte2 = ApiConstants.reportarResena('2');

/// Una reseña de [autor] (su `usuario_id`), con [estrellas].
Map<String, dynamic> _json(int id, String autor, {int estrellas = 5}) => {
  'id': id,
  'usuario_id': int.parse(autor),
  'rating': estrellas,
  'comentario': 'Reseña $id',
  'autor_nombre': autor == '8' ? 'Luis' : 'Cliente $autor',
  'autor_apellido': autor == '8' ? 'Pérez' : '',
};

/// Cuatro reseñas del producto 36: la 1 es de la cuenta 1, la 2 y la 3 de
/// Luis (8), la 4 de la cuenta 9.
FakeApiClient _backend() => FakeApiClient(
  respuestas: {
    ApiConstants.resenasPorProducto('36'): {
      'success': true,
      'resenas': [
        _json(1, '1'),
        _json(2, '8', estrellas: 1),
        _json(3, '8', estrellas: 1),
        _json(4, '9', estrellas: 4),
      ],
    },
    ApiConstants.misUtiles('36'): {'success': true, 'ids': <int>[]},
    ApiConstants.productoById('36'): {
      'success': true,
      'producto': {'reviews': 4, 'rating_promedio': '2.8'},
      'resenas': [_json(2, '8'), _json(4, '9'), _json(1, '1')],
    },
    ApiConstants.favoritosIds: {'success': true, 'ids': <int>[]},
    ApiConstants.recomendaciones('36'): {
      'success': true,
      'recomendaciones': <Object>[],
    },
  },
);

ProductReviewsViewModel _opiniones(
  FakeApiClient api, {
  BloqueosRepositoryLocal? bloqueos,
}) => ProductReviewsViewModel(
  repo: ResenasRepositoryRemote(api: api),
  productoId: '36',
  bloqueosRepo: bloqueos,
);

final Product _pastel = Product(
  id: '36',
  nombre: 'Fresa Matcha Bliss',
  precio: 320,
  imagenUrl: '',
  descripcion: '',
  categoria: 'Pasteles',
);

ProductDetailViewModel _detalle(
  FakeApiClient api, {
  BloqueosRepositoryLocal? bloqueos,
}) => ProductDetailViewModel(
  producto: _pastel,
  productosRepo: ProductosRepositoryRemote(api: api),
  favoritosRepo: FavoritosRepositoryRemote(api: api),
  resenasRepo: ResenasRepositoryRemote(api: api),
  demandaRepo: DemandaRepositoryRemote(api: api),
  bloqueosRepo: bloqueos,
);

ResenaProducto _de(String autor, {String id = '7'}) =>
    ResenaProducto.fromJson(_json(int.parse(id), autor));

List<String> _ids(List<ResenaProducto> resenas) =>
    resenas.map((r) => r.id).toList();

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('ReporteResena', () {
    test('sin sesión todas son de otros', () {
      expect(
        ReporteResena.esDeOtroCliente(autorId: '', conSesion: false),
        isTrue,
      );
    });

    test('con sesión, solo las de otro autor conocido', () {
      bool deOtro(String autor, String? yo) => ReporteResena.esDeOtroCliente(
        autorId: autor,
        conSesion: true,
        usuarioSesion: yo,
      );

      expect(deOtro('8', '7'), isTrue);
      expect(deOtro('7', '7'), isFalse);
      expect(deOtro('', '7'), isFalse);
      expect(deOtro('8', null), isFalse);
    });

    test('bloquear: solo con sesión y en las de otro autor conocido', () {
      bool bloqueable(String autor, {bool sesion = true}) =>
          ReporteResena.sePuedeBloquear(
            autorId: autor,
            conSesion: sesion,
            usuarioSesion: '7',
          );

      expect(bloqueable('8'), isTrue);
      expect(bloqueable('7'), isFalse);
      expect(bloqueable(''), isFalse);
      expect(bloqueable('8', sesion: false), isFalse);
    });
  });

  group('ResenasRepositoryRemote.reportar', () {
    test('manda el motivo y el detalle, con sesión', () async {
      final api = FakeApiClient()..responder(_reporte2, {'success': true});

      await ResenasRepositoryRemote(api: api).reportar(
        '2',
        motivo: MotivoReporte.ofensivo,
        detalle: ' Insulta al personal ',
      );

      final llamada = api.ultima(_reporte2)!;
      expect(llamada.metodo, 'POST-Auth');
      expect(llamada.endpoint, '/resenas/2/reportes');
      expect(llamada.body, {
        'motivo': 'ofensivo',
        'detalle': 'Insulta al personal',
      });
    });

    test('los cinco motivos van como los espera el backend', () {
      expect(MotivoReporte.values.map((m) => m.valor).toList(), [
        'ofensivo',
        'spam',
        'datos_personales',
        'fuera_de_tema',
        'otro',
      ]);
      expect(cuerpoReporte(MotivoReporte.otro, null), {'motivo': 'otro'});
    });

    test('409 YA_REPORTADO: YaReportadoException', () async {
      final api = FakeApiClient()
        ..responder(_reporte2, {
          'success': false,
          'codigo': 'YA_REPORTADO',
          'message': 'Ya reportaste esta reseña; la estamos revisando.',
        });

      await expectLater(
        ResenasRepositoryRemote(
          api: api,
        ).reportar('2', motivo: MotivoReporte.spam),
        throwsA(isA<YaReportadoException>()),
      );
    });

    test('la cuenta ya no vigente: SesionInvalidaException', () async {
      final api = FakeApiClient()
        ..responder(_reporte2, {
          'success': false,
          'codigo': 'SESION_INVALIDA',
          'message': 'Tu cuenta está desactivada o cambió.',
        });

      await expectLater(
        ResenasRepositoryRemote(
          api: api,
        ).reportar('2', motivo: MotivoReporte.spam),
        throwsA(isA<SesionInvalidaException>()),
      );
    });

    test('otro error: ApiException con el mensaje del backend', () async {
      final api = FakeApiClient()
        ..fallar(_reporte2, 'No puedes reportar tu propia reseña');

      await expectLater(
        ResenasRepositoryRemote(
          api: api,
        ).reportar('2', motivo: MotivoReporte.spam),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'No puedes reportar tu propia reseña',
          ),
        ),
      );
    });
  });

  group('«Opiniones»', () {
    test('sin sesión se ofrece reportar todas y bloquear ninguna', () async {
      final vm = _opiniones(_backend(), bloqueos: BloqueosRepositoryLocal());
      addTearDown(vm.dispose);
      await vm.cargar();

      expect(vm.resenas.map(vm.puedeReportar), everyElement(isTrue));
      expect(vm.resenas.map(vm.puedeBloquear), everyElement(isFalse));
    });

    test('con sesión, ni reportar ni bloquear la propia; ya no pide '
        '/mis-resenas', () async {
      final api = _backend();
      final vm = _opiniones(api, bloqueos: BloqueosRepositoryLocal());
      addTearDown(vm.dispose);
      await vm.cargar(conSesion: true, usuarioId: '1');

      expect(vm.resenas.map(vm.puedeReportar).toList(), [
        false,
        true,
        true,
        true,
      ]);
      expect(vm.resenas.map(vm.puedeBloquear).toList(), [
        false,
        true,
        true,
        true,
      ]);
      expect(api.llamo(ApiConstants.misResenas), isFalse);
    });

    test('sin repositorio de bloqueos no se ofrece bloquear', () async {
      final vm = _opiniones(_backend());
      addTearDown(vm.dispose);
      await vm.cargar(conSesion: true, usuarioId: '1');

      expect(vm.resenas.map(vm.puedeBloquear), everyElement(isFalse));
    });

    test('reporta la reseña por su id', () async {
      final api = _backend()..responder(_reporte2, {'success': true});
      final vm = _opiniones(api);
      addTearDown(vm.dispose);
      await vm.cargar(conSesion: true, usuarioId: '1');

      await vm.reportar(vm.resenas[1], MotivoReporte.spam, null);

      expect(api.ultima(_reporte2)!.body, {'motivo': 'spam'});
    });

    test('bloquear oculta todas las del autor, también del resumen', () async {
      final vm = _opiniones(_backend(), bloqueos: BloqueosRepositoryLocal());
      addTearDown(vm.dispose);
      await vm.cargar(conSesion: true, usuarioId: '1');
      expect(vm.distribucion[1], 2);

      await vm.bloquear(vm.resenas[1]);

      expect(_ids(vm.resenas), ['1', '4']);
      expect(_ids(vm.filtradas), ['1', '4']);
      expect(vm.distribucion[1], 0);
      expect(vm.promedio, 4.5);
    });

    test('lo bloqueado sigue al volver a abrir, solo con esa cuenta', () async {
      final bloqueos = BloqueosRepositoryLocal();
      final primera = _opiniones(_backend(), bloqueos: bloqueos);
      await primera.cargar(conSesion: true, usuarioId: '1');
      await primera.bloquear(primera.resenas[1]);
      primera.dispose();

      final otraVez = _opiniones(_backend(), bloqueos: bloqueos);
      addTearDown(otraVez.dispose);
      await otraVez.cargar(conSesion: true, usuarioId: '1');
      expect(_ids(otraVez.resenas), ['1', '4']);

      final otraCuenta = _opiniones(_backend(), bloqueos: bloqueos);
      addTearDown(otraCuenta.dispose);
      await otraCuenta.cargar(conSesion: true, usuarioId: '9');
      expect(_ids(otraCuenta.resenas), ['1', '2', '3', '4']);

      final sinSesion = _opiniones(_backend(), bloqueos: bloqueos);
      addTearDown(sinSesion.dispose);
      await sinSesion.cargar();
      expect(_ids(sinSesion.resenas), ['1', '2', '3', '4']);
    });

    test('al desbloquear desde otra pantalla vuelven a verse', () async {
      final bloqueos = BloqueosRepositoryLocal();
      final vm = _opiniones(_backend(), bloqueos: bloqueos);
      addTearDown(vm.dispose);
      await vm.cargar(conSesion: true, usuarioId: '1');
      await vm.bloquear(vm.resenas[1]);

      await bloqueos.desbloquear('1', '8');
      await pumpEventQueue();

      expect(_ids(vm.resenas), ['1', '2', '3', '4']);
    });
  });

  group('Detalle del producto', () {
    test('sin sesión se ofrece reportar todas y bloquear ninguna', () async {
      final vm = _detalle(_backend(), bloqueos: BloqueosRepositoryLocal());
      addTearDown(vm.dispose);
      await vm.cargar(autenticado: false);

      expect(vm.puedeReportar(_de('5')), isTrue);
      expect(vm.puedeBloquear(_de('5')), isFalse);
    });

    test('con sesión, no en la propia ni en la de autor desconocido', () async {
      final vm = _detalle(_backend(), bloqueos: BloqueosRepositoryLocal());
      addTearDown(vm.dispose);
      await vm.cargar(autenticado: true, usuarioId: '5');
      final sinAutor = ResenaProducto.fromJson({'id': 3});

      expect(vm.puedeReportar(_de('5')), isFalse);
      expect(vm.puedeReportar(sinAutor), isFalse);
      expect(vm.puedeReportar(_de('6')), isTrue);
      expect(vm.puedeBloquear(_de('5')), isFalse);
      expect(vm.puedeBloquear(sinAutor), isFalse);
      expect(vm.puedeBloquear(_de('6')), isTrue);
    });

    test('bloquear quita sus reseñas de las destacadas', () async {
      final vm = _detalle(_backend(), bloqueos: BloqueosRepositoryLocal());
      addTearDown(vm.dispose);
      await vm.cargar(autenticado: true, usuarioId: '1');
      expect(_ids(vm.resenas), ['2', '4', '1']);

      await vm.bloquear(vm.resenas.first);

      expect(_ids(vm.resenas), ['4', '1']);
    });

    test('lo que bloqueó en «Opiniones» ya no se ve en el detalle', () async {
      final bloqueos = BloqueosRepositoryLocal();
      final detalle = _detalle(_backend(), bloqueos: bloqueos);
      addTearDown(detalle.dispose);
      await detalle.cargar(autenticado: true, usuarioId: '1');
      final opiniones = _opiniones(_backend(), bloqueos: bloqueos);
      addTearDown(opiniones.dispose);
      await opiniones.cargar(conSesion: true, usuarioId: '1');

      await opiniones.bloquear(opiniones.resenas[1]);
      await pumpEventQueue();

      expect(_ids(detalle.resenas), ['4', '1']);
    });
  });

  test('ResenaProducto lee quién la escribió', () {
    final r = ResenaProducto.fromJson({'id': 3, 'usuario_id': 12});

    expect(r.usuarioId, '12');
    expect(r.copyWith(utilCount: 4).usuarioId, '12');
    expect(ResenaProducto.fromJson({'id': 3}).usuarioId, '');
  });
}
