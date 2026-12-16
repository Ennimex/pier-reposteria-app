// test/aceptacion/resenas/reportar_bloquear_resenas_test.dart — escenarios
// Gherkin de reportar la reseña de otro cliente desde la app y de bloquear y
// desbloquear a su autor (#407), sin red.
//
// Como consultar_editar_resenas_test: desde una página anfitriona se abre
// el detalle de Chocoflan, sus opiniones o «Usuarios bloqueados» y se tocan
// los mismos botones que el cliente. El backend es BackendResenas
// (test/fakes/resenas_json.dart); la lista de bloqueados vive en las
// preferencias del celular simuladas.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository_local.dart';
import 'package:pier_reposteria/ui/core/ui/boton_bloquear.dart';
import 'package:pier_reposteria/ui/core/ui/boton_reportar.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_reporte.dart';
import 'package:pier_reposteria/ui/core/view_model/reportar_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/usuarios_bloqueados_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/product_detail_screen.dart';

import '../../fakes/resenas_json.dart';
import '../../helpers/pump_app.dart';

const _deLuis = 'El mejor flan que he probado';
const _deCarla = 'Muy rico, aunque algo dulce';

/// Página de partida: abre el detalle de Chocoflan, como el catálogo, o
/// «Usuarios bloqueados», como Mi Perfil.
class _Tienda extends StatelessWidget {
  const _Tienda();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ProductDetailScreen(product: chocoflan),
            ),
          ),
          child: const Text('Ver Chocoflan'),
        ),
        TextButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const UsuariosBloqueadosScreen(),
            ),
          ),
          child: const Text('Ir a bloqueados'),
        ),
      ],
    ),
  );
}

/// Monta la tienda a 1080 de ancho (como las demás pruebas del detalle) con
/// [preferencias] ya guardadas y, con [conSesion], la sesión de Ana.
Future<void> _abrirTienda(
  WidgetTester tester,
  BackendResenas backend, {
  bool conSesion = true,
  Map<String, Object> preferencias = const {},
}) async {
  tester.view
    ..physicalSize = const Size(1080, 4200)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpApp(
    const _Tienda(),
    api: backend.api,
    preferencias: preferencias,
  );
  if (conSesion) {
    await tester.iniciarSesion(find.byType(_Tienda));
    await tester.pump();
  }
}

Future<void> _tocar(WidgetTester tester, Finder boton) async {
  await tester.ensureVisible(boton);
  await tester.pumpAndSettle();
  await tester.tap(boton);
  await tester.pumpAndSettle();
}

void main() {
  group('#407 Reportar y bloquear en las reseñas', () {
    // Escenario: reportar la reseña de otro cliente
    //   Dado que veo un producto con la reseña de otro cliente
    //   Cuando la reporto por «Datos personales»
    //   Entonces le llega al equipo y la app me da las gracias
    testWidgets('Escenario: reportar la reseña de otro cliente', (
      tester,
    ) async {
      final backend = BackendResenas(opinionesDeOtros());
      final reporte = ApiConstants.reportarResena('1');
      backend.api.responder(reporte, {'success': true});
      await _abrirTienda(tester, backend);
      await _tocar(tester, find.text('Ver Chocoflan'));

      await _tocar(tester, find.text(BotonReportar.etiqueta).first);
      await _tocar(tester, find.text('Datos personales'));
      await _tocar(tester, find.text(HojaReporte.textoEnviar));

      expect(backend.api.ultima(reporte)!.body, {
        'motivo': 'datos_personales',
      });
      expect(find.text(ReportarViewModel.gracias), findsOneWidget);
    });

    // Escenario: sin sesión no se reporta ni se bloquea
    //   Dado que veo un producto sin haber iniciado sesión
    //   Cuando toco «Reportar» en una reseña
    //   Entonces la app me pide iniciar sesión y no hay «Bloquear»
    testWidgets('Escenario: sin sesión pide iniciarla', (tester) async {
      final backend = BackendResenas(opinionesDeOtros());
      await _abrirTienda(tester, backend, conSesion: false);
      await _tocar(tester, find.text('Ver Chocoflan'));

      expect(find.text(BotonBloquear.etiqueta), findsNothing);
      await _tocar(tester, find.text(BotonReportar.etiqueta).first);

      expect(find.text(ReportarViewModel.pideSesion), findsOneWidget);
      expect(find.byType(HojaReporte), findsNothing);

      // Y al decir «Ahora no» no queda nada encima del detalle
      await _tocar(tester, find.text('Ahora no'));
      expect(find.text(ReportarViewModel.pideSesion), findsNothing);
      expect(find.byType(SnackBar), findsNothing);
    });

    // Escenario: bloquear al autor de una reseña
    //   Dado que veo un producto con reseñas de Luis y de Carla
    //   Cuando bloqueo a Luis y lo confirmo
    //   Entonces ya no veo su reseña en el detalle ni en las opiniones
    testWidgets('Escenario: bloquear al autor de una reseña', (tester) async {
      final backend = BackendResenas(opinionesDeOtros());
      await _abrirTienda(tester, backend);
      await _tocar(tester, find.text('Ver Chocoflan'));
      expect(find.text(_deLuis), findsOneWidget);

      await _tocar(tester, find.text(BotonBloquear.etiqueta).first);
      await _tocar(tester, find.text('Bloquear'));

      expect(find.text(_deLuis), findsNothing);
      expect(find.text(_deCarla), findsOneWidget);
      await _tocar(tester, find.textContaining('Ver las '));
      expect(find.text(_deCarla), findsOneWidget);
      expect(find.text(_deLuis), findsNothing);
    });

    // Escenario: desbloquear desde «Usuarios bloqueados»
    //   Dado que bloqueé a Luis
    //   Cuando lo desbloqueo en «Usuarios bloqueados»
    //   Entonces vuelvo a ver su reseña
    testWidgets('Escenario: desbloquear desde «Usuarios bloqueados»', (
      tester,
    ) async {
      final backend = BackendResenas(opinionesDeOtros());
      await _abrirTienda(
        tester,
        backend,
        preferencias: {
          BloqueosRepositoryLocal.llave('$idCliente'): jsonEncode([
            {'id': '101', 'nombre': 'Luis P.', 'desde': '2026-12-14T18:00:00Z'},
          ]),
        },
      );

      await _tocar(tester, find.text('Ir a bloqueados'));
      expect(find.text('Luis P.'), findsOneWidget);
      await _tocar(tester, find.text(UsuariosBloqueadosScreen.desbloquear));
      expect(find.text(UsuariosBloqueadosScreen.vacio), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await _tocar(tester, find.text('Ver Chocoflan'));
      expect(find.text(_deLuis), findsOneWidget);
    });

    // Escenario: el bloqueo es de cada cuenta
    //   Dado que otra cuenta bloqueó a Luis en este celular
    //   Cuando veo el producto con mi cuenta
    //   Entonces sí veo su reseña
    testWidgets('Escenario: el bloqueo de otra cuenta no me oculta nada', (
      tester,
    ) async {
      final backend = BackendResenas(opinionesDeOtros());
      await _abrirTienda(
        tester,
        backend,
        preferencias: {
          BloqueosRepositoryLocal.llave('55'): jsonEncode([
            {'id': '101', 'nombre': 'Luis P.', 'desde': '2026-12-14T18:00:00Z'},
          ]),
        },
      );

      await _tocar(tester, find.text('Ver Chocoflan'));

      expect(find.text(_deLuis), findsOneWidget);
    });
  });
}
