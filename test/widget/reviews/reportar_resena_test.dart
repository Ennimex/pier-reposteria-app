// test/widget/reviews/reportar_resena_test.dart — «Reportar» (#328, dentro
// de la app desde #407) y «Bloquear a este usuario» (#407) en las reseñas
// de otros clientes: en «Opiniones» y en las opiniones destacadas del
// detalle. Sin sesión, «Reportar» pide iniciarla; con sesión abre la hoja
// con los motivos y avisa si se envió, si ya lo había reportado o si falló.
// Bloquear pide confirmar y quita sus reseñas de la lista.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository_local.dart';
import 'package:pier_reposteria/data/repositories/resenas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/resena_producto.dart';
import 'package:pier_reposteria/ui/auth/widgets/login_screen.dart';
import 'package:pier_reposteria/ui/core/ui/boton_bloquear.dart';
import 'package:pier_reposteria/ui/core/ui/boton_reportar.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_reporte.dart';
import 'package:pier_reposteria/ui/core/view_model/reportar_view_model.dart';
import 'package:pier_reposteria/ui/products/widgets/detalle_resenas.dart';
import 'package:pier_reposteria/ui/reviews/view_model/product_reviews_view_model.dart';
import 'package:pier_reposteria/ui/reviews/widgets/product_reviews_screen.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

final _producto = Product(
  id: '36',
  nombre: 'Fresa Matcha Bliss',
  precio: 320,
  imagenUrl: '',
  descripcion: '',
  categoria: 'Pasteles',
);

const _ofensiva = 'Texto ofensivo';
final String _reporteDeLuis = ApiConstants.reportarResena('2');

/// Tres opiniones: la 1 es de la cuenta con sesión (1), la 2 de Luis (8) y
/// la 3 de Marta (9).
FakeApiClient _api() => FakeApiClient(
  respuestas: {
    ApiConstants.login: {
      'success': true,
      'token': 'jwt',
      'user': {
        'id': 1,
        'nombre': 'Ana',
        'email': 'ana@pier.mx',
        'rol': 'cliente',
      },
    },
    ApiConstants.resenasPorProducto('36'): {
      'success': true,
      'resenas': [
        {
          'id': 1,
          'usuario_id': 1,
          'rating': 5,
          'comentario': 'La mía',
          'autor_nombre': 'Ana',
        },
        {
          'id': 2,
          'usuario_id': 8,
          'rating': 1,
          'comentario': _ofensiva,
          'autor_nombre': 'Luis',
          'autor_apellido': 'Pérez',
        },
        {
          'id': 3,
          'usuario_id': 9,
          'rating': 4,
          'comentario': 'Muy rico',
          'autor_nombre': 'Marta',
          'autor_apellido': 'Ruiz',
        },
      ],
    },
    ApiConstants.misUtiles('36'): {'success': true, 'ids': <int>[]},
  },
);

/// Monta «Opiniones»; con [conSesion] inicia sesión como la cuenta 1 y
/// vuelve a cargar, como al abrirla con la sesión abierta.
Future<FakeApiClient> _montar(
  WidgetTester tester, {
  bool conSesion = false,
}) async {
  tester.view
    ..physicalSize = const Size(1080, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final api = _api();
  final vm = ProductReviewsViewModel(
    repo: ResenasRepositoryRemote(api: api),
    productoId: _producto.id,
    bloqueosRepo: BloqueosRepositoryLocal(),
  );
  await tester.pumpApp(
    ProductReviewsScreen(product: _producto, viewModel: vm),
    api: api,
  );
  await tester.pumpAndSettle();
  if (conSesion) {
    await tester.iniciarSesion(find.byType(ProductReviewsScreen));
    await vm.cargar(conSesion: true, usuarioId: '1');
    await tester.pumpAndSettle();
  }
  return api;
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

/// Abre «Reportar» de la reseña de Luis (la primera de otro cliente).
Future<void> _reportarLaDeLuis(WidgetTester tester) =>
    _tocar(tester, find.text(BotonReportar.etiqueta).first);

/// Elige el motivo y toca «Enviar reporte».
Future<void> _enviar(
  WidgetTester tester, {
  String motivo = 'Spam o publicidad',
  String? detalle,
}) async {
  await _tocar(tester, find.text(motivo));
  if (detalle != null) {
    await tester.enterText(
      find.descendant(
        of: find.byType(HojaReporte),
        matching: find.byType(TextField),
      ),
      detalle,
    );
  }
  await _tocar(tester, find.text(HojaReporte.textoEnviar));
}

void main() {
  group('«Opiniones» sin sesión', () {
    testWidgets('«Reportar» en todas y «Bloquear» en ninguna', (tester) async {
      await _montar(tester);

      expect(find.text(BotonReportar.etiqueta), findsNWidgets(3));
      expect(find.text(BotonBloquear.etiqueta), findsNothing);
    });

    testWidgets('«Reportar» pide iniciar sesión y no manda nada', (
      tester,
    ) async {
      final api = await _montar(tester);

      await _reportarLaDeLuis(tester);

      expect(find.byType(HojaReporte), findsNothing);
      expect(find.text(ReportarViewModel.tituloSesion), findsOneWidget);
      expect(find.text(ReportarViewModel.pideSesion), findsOneWidget);
      expect(api.llamo(_reporteDeLuis), isFalse);

      await _tocar(tester, find.text(ReportarViewModel.iniciarSesion));
      expect(find.byType(LoginScreen), findsOneWidget);
      // Nada queda pegado encima del login (antes era un SnackBar con
      // botón, que desde Flutter 3.38 no se cierra solo)
      expect(find.text(ReportarViewModel.pideSesion), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('«Ahora no» cierra el diálogo sin abrir el login ni dejar '
        'avisos', (tester) async {
      await _montar(tester);

      await _reportarLaDeLuis(tester);
      await _tocar(tester, find.text('Ahora no'));
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();

      expect(find.text(ReportarViewModel.pideSesion), findsNothing);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
      expect(find.byType(ProductReviewsScreen), findsOneWidget);
    });
  });

  group('«Opiniones» con sesión', () {
    testWidgets('ni «Reportar» ni «Bloquear» en la propia', (tester) async {
      await _montar(tester, conSesion: true);

      expect(find.text(BotonReportar.etiqueta), findsNWidgets(2));
      expect(find.text(BotonBloquear.etiqueta), findsNWidgets(2));
    });

    testWidgets('sin motivo no se puede enviar', (tester) async {
      await _montar(tester, conSesion: true);

      await _reportarLaDeLuis(tester);

      expect(find.text('Reportar reseña'), findsOneWidget);
      final enviar = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text(HojaReporte.textoEnviar),
          matching: find.byType(FilledButton),
        ),
      );
      expect(enviar.onPressed, isNull);
    });

    testWidgets('enviado: cierra la hoja y da las gracias', (tester) async {
      final api = await _montar(tester, conSesion: true);
      api.responder(_reporteDeLuis, {'success': true});

      await _reportarLaDeLuis(tester);
      await _enviar(tester, detalle: '  Vende otra cosa ');

      expect(api.ultima(_reporteDeLuis)!.metodo, 'POST-Auth');
      expect(api.ultima(_reporteDeLuis)!.body, {
        'motivo': 'spam',
        'detalle': 'Vende otra cosa',
      });
      expect(find.byType(HojaReporte), findsNothing);
      expect(find.text(ReportarViewModel.gracias), findsOneWidget);
    });

    testWidgets('ya reportado: cierra la hoja y lo dice', (tester) async {
      final api = await _montar(tester, conSesion: true);
      api.responder(_reporteDeLuis, {
        'success': false,
        'codigo': 'YA_REPORTADO',
        'message': 'Ya reportaste esta reseña; la estamos revisando.',
      });

      await _reportarLaDeLuis(tester);
      await _enviar(tester, motivo: 'Contenido ofensivo');

      expect(find.byType(HojaReporte), findsNothing);
      expect(find.text(ReportarViewModel.yaReportado), findsOneWidget);
    });

    testWidgets('error: el aviso queda en la hoja para intentarlo de nuevo', (
      tester,
    ) async {
      const aviso =
          'Enviaste muchos reportes seguidos. Intenta de nuevo más tarde.';
      final api = await _montar(tester, conSesion: true);
      api.fallar(_reporteDeLuis, aviso);

      await _reportarLaDeLuis(tester);
      await _enviar(tester);

      expect(find.byType(HojaReporte), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(HojaReporte),
          matching: find.text(aviso),
        ),
        findsOneWidget,
      );
      expect(find.text(ReportarViewModel.gracias), findsNothing);

      api.responder(_reporteDeLuis, {'success': true});
      await _tocar(tester, find.text(HojaReporte.textoEnviar));
      expect(find.byType(HojaReporte), findsNothing);
      expect(find.text(ReportarViewModel.gracias), findsOneWidget);
    });

    testWidgets('«Bloquear» pide confirmar; al cancelar no pasa nada', (
      tester,
    ) async {
      await _montar(tester, conSesion: true);

      await _tocar(tester, find.text(BotonBloquear.etiqueta).first);
      expect(find.text('¿Bloquear a Luis P.?'), findsOneWidget);
      await _tocar(tester, find.text('Cancelar'));

      expect(find.text(_ofensiva), findsOneWidget);
      expect(await BloqueosRepositoryLocal().bloqueados('1'), isEmpty);
    });

    testWidgets('al confirmar, sus reseñas desaparecen y queda guardado', (
      tester,
    ) async {
      await _montar(tester, conSesion: true);

      await _tocar(tester, find.text(BotonBloquear.etiqueta).first);
      await _tocar(tester, find.text('Bloquear'));

      expect(find.text(_ofensiva), findsNothing);
      expect(find.text('Muy rico'), findsOneWidget);
      expect(find.text(avisoBloqueado('Luis P.')), findsOneWidget);
      final guardados = await BloqueosRepositoryLocal().bloqueados('1');
      expect(guardados.single.id, '8');
      expect(guardados.single.nombre, 'Luis P.');
    });
  });

  group('Opiniones destacadas del detalle', () {
    final resena = ResenaProducto.fromJson({
      'id': 4,
      'rating': 2,
      'comentario': 'No me gustó',
      'autor_nombre': 'Luis',
      'usuario_id': 8,
    });

    testWidgets('sin acciones no aparece ningún botón', (tester) async {
      await tester.pumpApp(
        Scaffold(
          body: ResenaDestacadaItem(resena: resena, onUtil: () {}),
        ),
      );

      expect(find.text(BotonReportar.etiqueta), findsNothing);
      expect(find.text(BotonBloquear.etiqueta), findsNothing);
    });

    testWidgets('cada botón llama a su acción', (tester) async {
      final tocados = <String>[];
      await tester.pumpApp(
        Scaffold(
          body: ResenaDestacadaItem(
            resena: resena,
            onUtil: () {},
            alReportar: () => tocados.add('reportar'),
            alBloquear: () => tocados.add('bloquear'),
          ),
        ),
      );

      await tester.tap(find.text(BotonReportar.etiqueta));
      await tester.tap(find.text(BotonBloquear.etiqueta));

      expect(tocados, ['reportar', 'bloquear']);
    });
  });
}
