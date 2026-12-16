// test/widget/feed/reportar_comentario_test.dart — «Reportar» en los
// comentarios de otros clientes de Novedades (#328, dentro de la app desde
// #407): en la hoja de comentarios y en los recientes de la tarjeta, no en
// el propio ni en la respuesta de Pier. Abre la hoja «Reportar» encima y el
// aviso sale donde se ve: dentro de la hoja de comentarios, o sobre el
// feed. Aquí no hay «Bloquear»: los comentarios no dicen quién los escribió
// (#408).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/publicaciones_repository_remote.dart';
import 'package:pier_reposteria/ui/core/ui/boton_bloquear.dart';
import 'package:pier_reposteria/ui/core/ui/boton_reportar.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_reporte.dart';
import 'package:pier_reposteria/ui/core/view_model/reportar_view_model.dart';
import 'package:pier_reposteria/ui/feed/view_model/feed_view_model.dart';
import 'package:pier_reposteria/ui/feed/widgets/comentarios_sheet.dart';
import 'package:pier_reposteria/ui/feed/widgets/feed_sliver.dart';
import 'package:pier_reposteria/ui/feed/widgets/tarjeta_publicacion.dart';

import '../../fakes/fake_api_client.dart';
import '../../fakes/publicaciones_json.dart';
import '../../helpers/pump_app.dart';

const _feed = '/publicaciones/feed?limite=8';
const _deOtro = '¡Se ve delicioso!';
final String _reporte10 = ApiConstants.reportarComentario(10);

/// Una publicación con dos comentarios recientes: el 10 de otro cliente y el
/// 11 del cliente con sesión. En la hoja, además, la respuesta de Pier.
FakeApiClient _backend() => FakeApiClient()
  ..responder(ApiConstants.carrito, {'success': true, 'items': <dynamic>[]})
  ..responder('/publicaciones/promociones', promocionesFeedJson(const []))
  ..responder(
    _feed,
    feedJson([
      publicacionJson(
        totalComentarios: 3,
        comentarios: [
          comentarioJson(id: 10),
          comentarioJson(id: 11, texto: 'Mío', autor: 'Ana G.', tuyo: true),
        ],
      ),
    ]),
  )
  ..responder('/publicaciones/sugerencias?pagina=1', sugerenciasJson(const []))
  ..responder('/publicaciones/1/comentarios?limite=20', {
    'success': true,
    'comentarios': [
      comentarioJson(id: 10),
      comentarioJson(id: 11, texto: 'Mío', autor: 'Ana G.', tuyo: true),
      comentarioJson(
        id: 12,
        texto: '¡Gracias!',
        autor: 'Pier Repostería',
        oficial: true,
      ),
    ],
    'hay_mas': false,
  });

/// Monta solo el feed (como interaccion_screen_test).
Future<FakeApiClient> _montar(WidgetTester tester) async {
  tester.view
    ..physicalSize = const Size(1080, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = _backend();
  final vm = FeedViewModel(repo: PublicacionesRepositoryRemote(api: api));
  addTearDown(vm.dispose);
  await vm.cargar();
  await tester.pumpApp(
    Scaffold(
      body: CustomScrollView(
        slivers: [FeedSliver(viewModel: vm, alAgregar: (_, _) async {})],
      ),
    ),
    api: api,
  );
  await tester.pumpAndSettle();
  return api;
}

Future<void> _abrirComentarios(WidgetTester tester) async {
  await tester.tap(find.text('Ver los 3 comentarios'));
  await tester.pumpAndSettle();
}

/// [buscado] dentro de la hoja de comentarios (atrás sigue la tarjeta).
Finder _enLaHoja(Finder buscado) =>
    find.descendant(of: find.byType(ComentariosSheet), matching: buscado);

/// El «Reportar» del comentario donde está [texto].
Finder _reportarDe(Finder texto) => find.descendant(
  of: find.ancestor(of: texto, matching: find.byType(ComentarioBreve)),
  matching: find.text(BotonReportar.etiqueta),
);

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

/// En la hoja «Reportar»: elige «Contenido ofensivo» y envía.
Future<void> _enviarReporte(WidgetTester tester) async {
  expect(find.text('Reportar comentario'), findsOneWidget);
  await _tocar(tester, find.text('Contenido ofensivo'));
  await _tocar(tester, find.text(HojaReporte.textoEnviar));
}

void main() {
  group('En la hoja de comentarios', () {
    testWidgets('solo en los de otros clientes: no en el propio ni en la '
        'respuesta de Pier; sin «Bloquear»', (tester) async {
      await _montar(tester);

      await _abrirComentarios(tester);

      expect(_enLaHoja(find.text(BotonReportar.etiqueta)), findsOneWidget);
      expect(_reportarDe(_enLaHoja(find.text(_deOtro))), findsOneWidget);
      expect(_reportarDe(_enLaHoja(find.text('Mío'))), findsNothing);
      expect(_reportarDe(_enLaHoja(find.text('¡Gracias!'))), findsNothing);
      expect(find.text(BotonBloquear.etiqueta), findsNothing);
      expect(
        _enLaHoja(find.byTooltip('Eliminar comentario')),
        findsOneWidget,
        reason: 'el propio conserva su bote de basura',
      );
    });

    testWidgets('enviado: las gracias salen dentro de la hoja de '
        'comentarios, que sigue abierta', (tester) async {
      final api = await _montar(tester);
      api.responder(_reporte10, {'success': true});
      await _abrirComentarios(tester);

      await _tocar(tester, _reportarDe(_enLaHoja(find.text(_deOtro))));
      await _enviarReporte(tester);

      expect(api.ultima(_reporte10)!.metodo, 'POST-Auth');
      expect(api.ultima(_reporte10)!.body, {'motivo': 'ofensivo'});
      expect(find.byType(HojaReporte), findsNothing);
      expect(find.byType(ComentariosSheet), findsOneWidget);
      // Se puede tocar: no quedó tapado por la hoja
      expect(
        _enLaHoja(find.text(ReportarViewModel.gracias)).hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('ya reportado: lo dice dentro de la hoja', (tester) async {
      final api = await _montar(tester);
      api.responder(_reporte10, {
        'success': false,
        'codigo': 'YA_REPORTADO',
        'message': 'Ya reportaste este comentario; lo estamos revisando.',
      });
      await _abrirComentarios(tester);

      await _tocar(tester, _reportarDe(_enLaHoja(find.text(_deOtro))));
      await _enviarReporte(tester);

      expect(
        _enLaHoja(find.text(ReportarViewModel.yaReportado)).hitTestable(),
        findsOneWidget,
      );
    });

    testWidgets('el comentario ya no está: el aviso queda en la hoja '
        '«Reportar»', (tester) async {
      const aviso = 'El comentario no existe o ya no está publicado';
      final api = await _montar(tester);
      api.fallar(_reporte10, aviso);
      await _abrirComentarios(tester);

      await _tocar(tester, _reportarDe(_enLaHoja(find.text(_deOtro))));
      await _enviarReporte(tester);

      expect(
        find.descendant(
          of: find.byType(HojaReporte),
          matching: find.text(aviso),
        ),
        findsOneWidget,
      );
    });
  });

  group('En la tarjeta', () {
    testWidgets('solo en el comentario reciente de otro cliente', (
      tester,
    ) async {
      await _montar(tester);

      expect(find.text(BotonReportar.etiqueta), findsOneWidget);
      expect(_reportarDe(find.text(_deOtro)), findsOneWidget);
      expect(_reportarDe(find.text('Mío')), findsNothing);
    });

    testWidgets('enviado: da las gracias sobre el feed', (tester) async {
      final api = await _montar(tester);
      api.responder(_reporte10, {'success': true});

      await _tocar(tester, find.text(BotonReportar.etiqueta));
      await _enviarReporte(tester);

      expect(api.llamo(_reporte10, metodo: 'POST-Auth'), isTrue);
      expect(find.text(ReportarViewModel.gracias), findsOneWidget);
    });
  });
}
