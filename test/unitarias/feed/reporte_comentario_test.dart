// test/unitarias/feed/reporte_comentario_test.dart — «Reportar» el
// comentario de otro cliente en Novedades (#328), dentro de la app desde
// #407: en cuáles se ofrece, qué manda a POST
// /publicaciones/comentarios/:id/reportes y qué pasa con cada respuesta, en
// la tarjeta (FeedViewModel) y en la hoja de comentarios
// (ComentariosViewModel).
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/data/repositories/publicaciones_repository_remote.dart';
import 'package:pier_reposteria/data/services/api_service.dart';
import 'package:pier_reposteria/domain/models/publicacion.dart';
import 'package:pier_reposteria/domain/models/reporte_contenido.dart';
import 'package:pier_reposteria/ui/feed/view_model/comentarios_view_model.dart';
import 'package:pier_reposteria/ui/feed/view_model/feed_view_model.dart';
import 'package:pier_reposteria/ui/feed/view_model/reporte_comentario.dart';

import '../../fakes/fake_api_client.dart';
import '../../fakes/publicaciones_json.dart';

final String _reporte10 = ApiConstants.reportarComentario(10);

ComentarioPublicacion _comentario({
  int id = 10,
  bool oficial = false,
  bool tuyo = false,
}) => ComentarioPublicacion.fromJson(
  comentarioJson(id: id, oficial: oficial, tuyo: tuyo),
);

void main() {
  group('ReporteComentario.esDeOtroCliente', () {
    test('el de otro cliente sí', () {
      expect(ReporteComentario.esDeOtroCliente(_comentario()), isTrue);
    });

    test('el propio no', () {
      expect(
        ReporteComentario.esDeOtroCliente(_comentario(tuyo: true)),
        isFalse,
      );
    });

    test('la respuesta de Pier no: es de la marca, como la publicación', () {
      expect(
        ReporteComentario.esDeOtroCliente(_comentario(oficial: true)),
        isFalse,
      );
    });

    test('si se puede borrar no (lo borra en lugar de reportarlo)', () {
      final json = comentarioJson()..['puede_borrar'] = true;

      expect(
        ReporteComentario.esDeOtroCliente(ComentarioPublicacion.fromJson(json)),
        isFalse,
      );
    });

    test('si no se sabe de quién es, no se ofrece', () {
      final sinAutor = ComentarioPublicacion.fromJson({'id': 3, 'texto': 'x'});
      final sinDueno = ComentarioPublicacion.fromJson({
        'id': 4,
        'texto': 'x',
        'autor': {'nombre': 'Carla C.'},
      });

      expect(ReporteComentario.esDeOtroCliente(sinAutor), isFalse);
      expect(ReporteComentario.esDeOtroCliente(sinDueno), isFalse);
    });
  });

  group('PublicacionesRepositoryRemote.reportarComentario', () {
    test('manda el motivo y el detalle, con sesión', () async {
      final api = FakeApiClient()
        ..responder(_reporte10, {'success': true, 'message': 'Gracias'});

      await PublicacionesRepositoryRemote(api: api).reportarComentario(
        10,
        motivo: MotivoReporte.fueraDeTema,
        detalle: '  Habla de otra cosa  ',
      );

      final llamada = api.ultima(_reporte10)!;
      expect(llamada.metodo, 'POST-Auth');
      expect(llamada.endpoint, '/publicaciones/comentarios/10/reportes');
      expect(llamada.body, {
        'motivo': 'fuera_de_tema',
        'detalle': 'Habla de otra cosa',
      });
    });

    test('sin detalle no manda la llave', () async {
      final api = FakeApiClient()..responder(_reporte10, {'success': true});

      await PublicacionesRepositoryRemote(
        api: api,
      ).reportarComentario(10, motivo: MotivoReporte.spam, detalle: '   ');

      expect(api.ultima(_reporte10)!.body, {'motivo': 'spam'});
    });

    test('409 YA_REPORTADO: YaReportadoException', () async {
      final api = FakeApiClient()
        ..responder(_reporte10, {
          'success': false,
          'codigo': 'YA_REPORTADO',
          'message': 'Ya reportaste este comentario; lo estamos revisando.',
        });

      await expectLater(
        PublicacionesRepositoryRemote(
          api: api,
        ).reportarComentario(10, motivo: MotivoReporte.ofensivo),
        throwsA(isA<YaReportadoException>()),
      );
    });

    test('otro error: ApiException con el mensaje del backend', () async {
      final api = FakeApiClient()
        ..fallar(_reporte10, 'El comentario no existe o ya no está publicado');

      await expectLater(
        PublicacionesRepositoryRemote(
          api: api,
        ).reportarComentario(10, motivo: MotivoReporte.otro),
        throwsA(
          isA<ApiException>()
              .having((e) => e, 'tipo', isNot(isA<YaReportadoException>()))
              .having(
                (e) => e.message,
                'message',
                'El comentario no existe o ya no está publicado',
              ),
        ),
      );
    });
  });

  group('ComentariosViewModel: «Reportar»', () {
    late FakeApiClient api;

    setUp(() {
      api = FakeApiClient()
        ..responder('/publicaciones/1/comentarios?limite=20', {
          'success': true,
          'comentarios': [
            comentarioJson(id: 10),
            comentarioJson(id: 11, texto: 'Mío', tuyo: true),
            comentarioJson(id: 12, autor: 'Pier Repostería', oficial: true),
          ],
          'hay_mas': false,
        })
        ..responder(_reporte10, {'success': true});
    });

    ComentariosViewModel hoja() => ComentariosViewModel(
      repo: PublicacionesRepositoryRemote(api: api),
      publicacionId: 1,
    );

    test('solo en los de otros clientes', () async {
      final vm = hoja();
      addTearDown(vm.dispose);
      await vm.cargar();

      expect(vm.comentarios.map(vm.puedeReportar).toList(), [
        true,
        false,
        false,
      ]);
    });

    test('reporta el comentario por su id', () async {
      final vm = hoja();
      addTearDown(vm.dispose);
      await vm.cargar();

      await vm.reportar(vm.comentarios.first, MotivoReporte.spam, null);

      expect(api.llamo(_reporte10, metodo: 'POST-Auth'), isTrue);
    });
  });

  group('FeedViewModel: «Reportar»', () {
    late FakeApiClient api;

    setUp(() {
      api = FakeApiClient()
        ..responder('/publicaciones/promociones', promocionesFeedJson(const []))
        ..responder(
          '/publicaciones/feed?limite=8',
          feedJson([
            publicacionJson(
              totalComentarios: 2,
              comentarios: [
                comentarioJson(id: 10),
                comentarioJson(id: 11, texto: 'Mío', tuyo: true),
              ],
            ),
          ]),
        );
    });

    test('solo en los comentarios recientes de otros clientes', () async {
      final vm = FeedViewModel(repo: PublicacionesRepositoryRemote(api: api));
      addTearDown(vm.dispose);
      await vm.cargar();

      final recientes = vm.recientes.single.comentariosRecientes;
      expect(recientes.map(vm.puedeReportar).toList(), [true, false]);
    });

    test('reporta el comentario reciente; sin red, el aviso de siempre', () async {
      api.responder(_reporte10, {
        'success': false,
        'message': ApiService.mensajeSinConexion,
      });
      final vm = FeedViewModel(repo: PublicacionesRepositoryRemote(api: api));
      addTearDown(vm.dispose);
      await vm.cargar();
      final comentario = vm.recientes.single.comentariosRecientes.first;

      await expectLater(
        vm.reportarComentario(comentario, MotivoReporte.datosPersonales, 'x'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            ApiService.mensajeSinConexion,
          ),
        ),
      );
      expect(api.ultima(_reporte10)!.body, {
        'motivo': 'datos_personales',
        'detalle': 'x',
      });
    });
  });
}
