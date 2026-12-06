// test/widget/comandas/agenda_comandas_screen_test.dart — agenda de comandas
// de producción (#127) sin red: agrupada por día y sin montos, pendientes
// del área, vistas, búsqueda, estados vacío y de error, actualización al
// volver a la app, cierre de sesión (manual o porque la cuenta cambió) y que
// regresar de lo que se abre desde la agenda no le devuelve el foco al
// buscador (#280).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/domain/models/comanda.dart';
import 'package:pier_reposteria/ui/comandas/widgets/agenda_comandas_screen.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';
import 'package:pier_reposteria/ui/core/ui/franja_rol.dart';

import '../../fakes/comandas_json.dart';
import '../../fakes/fake_api_client.dart';
import '../../helpers/foco.dart';
import '../../helpers/montar_comandas.dart';

const _proximas = '/comandas?vista=proximas';
const _activas = '/comandas?vista=activas';

final Map<String, dynamic> _firmada = firmaJson(
  vigente: true,
  version: 1,
  usuario: 'Rosa Pérez',
);

FakeApiClient _backend() => FakeApiClient()
  ..responder(
    _proximas,
    agendaJson([
      comandaJson(
        fecha: '2026-10-12',
        dias: 0,
        hora: '16:00',
        semaforo: 'rojo',
        imagenes: 2,
      ),
      comandaJson(
        id: 2,
        folio: 5002,
        cliente: 'Juan Ruiz',
        hornos: _firmada,
        decoracion: firmaJson(version: 1, usuario: 'Leo'),
      ),
    ]),
  )
  ..responder(
    _activas,
    agendaJson([
      comandaJson(fecha: '2026-10-12', dias: 0, cliente: 'Ana'),
      comandaJson(id: 2, folio: 5002, hornos: _firmada, cliente: 'Beto'),
      comandaJson(id: 3, folio: 5003, dias: 5, cliente: 'Carla'),
      comandaJson(id: 4, folio: 5004, dias: 6, cliente: 'Dora'),
      comandaJson(id: 5, folio: 5005, dias: 7, cliente: 'Eva'),
    ]),
  )
  ..responder('/auth/logout', {'success': true});

/// El nombre del rol en la franja bajo la barra (#397).
Finder _rolEnEncabezado(String rol) =>
    find.descendant(of: find.byType(FranjaRol), matching: find.text(rol));

/// Monta la agenda con sesión de [rol].
Future<void> _montar(
  WidgetTester tester,
  FakeApiClient api, {
  String rol = 'hornos',
}) => montarComandas(
  tester,
  api,
  pantalla: const AgendaComandasScreen(),
  rol: rol,
);

void main() {
  group('AgendaComandasScreen', () {
    testWidgets(
      'agrupa por día con folio, hora, urgencia y firmas, sin montos',
      (tester) async {
        await _montar(tester, _backend());

        expect(find.text('Comandas'), findsOneWidget);
        expect(_rolEnEncabezado('Hornos'), findsOneWidget);
        expect(find.text('Hoy · lunes 12 de octubre'), findsOneWidget);
        expect(find.text('Miércoles 14 de octubre'), findsOneWidget);
        expect(find.text('#5001'), findsWidgets);
        expect(find.text('4:00 p. m.'), findsOneWidget);
        expect(find.text('Urgente'), findsOneWidget);
        expect(find.text('María López'), findsOneWidget);
        expect(find.text('Hornos: confirmó'), findsOneWidget);
        expect(find.text('Decoración: falta re-confirmar'), findsOneWidget);
        expect(find.text('2 fotos'), findsOneWidget);
        expect(find.textContaining(r'$'), findsNothing);
      },
    );

    testWidgets('pendientes de mi área: las 3 más urgentes y «Ver las N»', (
      tester,
    ) async {
      await _montar(tester, _backend());

      expect(find.text('Pendientes de tu confirmación (4)'), findsOneWidget);
      expect(find.text('#5005'), findsNothing);
      await tester.tap(find.text('Ver las 4 pendientes'));
      await tester.pumpAndSettle();
      expect(find.text('#5005'), findsOneWidget);
      // Si la hora pasa al segundo renglón, las tarjetas crecen.
      await tester.ensureVisible(find.text('Ver menos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver menos'));
      await tester.pumpAndSettle();
      expect(find.text('#5005'), findsNothing);
    });

    testWidgets('mi área al día: lo dice en lugar de la lista', (tester) async {
      final api = _backend()
        ..responder(_activas, agendaJson([comandaJson(hornos: _firmada)]));
      await _montar(tester, api);

      expect(find.text('Tu área está al día'), findsOneWidget);
    });

    testWidgets('cambiar de vista consulta esa vista', (tester) async {
      final api = _backend()
        ..responder(
          '/comandas?vista=canceladas',
          agendaJson([
            comandaJson(
              folio: 5009,
              estado: 'cancelada',
              semaforo: null,
              canceladaAt: '2026-10-11T20:00:00.000Z',
            ),
          ]),
        );
      await _montar(tester, api);

      await tester.ensureVisible(find.text('Canceladas'));
      await tester.tap(find.text('Canceladas'));
      await tester.pumpAndSettle();

      expect(api.llamo('/comandas?vista=canceladas'), isTrue);
      expect(find.text('#5009'), findsOneWidget);
      expect(find.text('Cancelada'), findsOneWidget);
    });

    testWidgets('buscar espera a que termine de escribir', (tester) async {
      final api = _backend()
        ..responder(
          '/comandas?vista=proximas&busqueda=Juan',
          agendaJson([comandaJson(folio: 5002, cliente: 'Juan Ruiz')]),
        );
      await _montar(tester, api);

      await tester.enterText(find.byType(TextField), 'Juan');
      await tester.pump(const Duration(milliseconds: 100));
      expect(api.llamo('/comandas?vista=proximas&busqueda=Juan'), isFalse);
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      expect(api.llamo('/comandas?vista=proximas&busqueda=Juan'), isTrue);
      expect(find.text('María López'), findsNothing);
    });

    testWidgets('sin resultados de la búsqueda', (tester) async {
      final api = _backend()
        ..responder(
          '/comandas?vista=proximas&busqueda=Zoe',
          agendaJson(const []),
        );
      await _montar(tester, api);

      await tester.enterText(find.byType(TextField), 'Zoe');
      await tester.pumpAndSettle(const Duration(milliseconds: 500));

      expect(find.text('Sin resultados para «Zoe»'), findsOneWidget);
    });

    testWidgets('vista vacía', (tester) async {
      final api = _backend()..responder(_proximas, agendaJson(const []));
      await _montar(tester, api);

      expect(find.text('No hay comandas en esta vista'), findsOneWidget);
    });

    testWidgets('error al cargar: mensaje y Reintentar', (tester) async {
      final api = _backend()
        ..fallar(_proximas, 'Error al obtener las comandas');
      await _montar(tester, api);

      expect(find.text('No pudimos cargar las comandas'), findsOneWidget);
      expect(find.text('Error al obtener las comandas'), findsOneWidget);

      api.responder(_proximas, agendaJson([comandaJson(folio: 5007)]));
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('#5007'), findsWidgets);
    });

    testWidgets('si falla al actualizar conserva la lista y avisa', (
      tester,
    ) async {
      final api = _backend();
      await _montar(tester, api);
      api
        ..fallar(_proximas, 'Sin conexión')
        ..llamadas.clear();

      // Jalar hacia abajo (largo: la pantalla de prueba es muy alta).
      await tester.drag(find.byType(ListView), const Offset(0, 1200));
      await tester.pumpAndSettle();

      expect(api.llamo(_proximas), isTrue);

      expect(find.text('María López'), findsOneWidget);
      expect(find.text('No se pudo actualizar: Sin conexión'), findsOneWidget);
    });

    testWidgets('al volver a la app vuelve a consultar', (tester) async {
      final api = _backend();
      await _montar(tester, api);
      api.llamadas.clear();

      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(api.llamo(_proximas), isTrue);
    });

    testWidgets('cuenta desactivada: cierra la sesión y vuelve al login', (
      tester,
    ) async {
      final api = _backend()
        ..responder(_proximas, {
          'success': false,
          'codigo': 'SESION_INVALIDA',
          'message': 'Tu cuenta está desactivada o cambió.',
        });
      await _montar(tester, api);

      expect(find.text('LOGIN'), findsOneWidget);
      expect(find.text('Tu cuenta está desactivada o cambió.'), findsOneWidget);
      expect(api.llamo('/auth/logout'), isTrue);
    });

    testWidgets('cerrar sesión desde el menú', (tester) async {
      final api = _backend();
      await _montar(tester, api);

      await tester.tap(find.byTooltip('Más opciones'));
      await tester.pumpAndSettle();
      expect(find.text('Abrir panel web'), findsOneWidget);
      await tester.tap(find.text('Cerrar sesión'));
      await tester.pumpAndSettle();

      expect(find.text('LOGIN'), findsOneWidget);
      expect(api.llamo('/auth/logout'), isTrue);
    });

    // Que la hora no se parta lo revisa tarjeta_comanda_hora_test.dart con las
    // fuentes de la app: con la de pruebas cada letra mide un em y no cabe lo
    // que en el celular sí.
    testWidgets('a 360 dp ninguna hora termina en «…» (#398)', (tester) async {
      await _montar(tester, _backend());

      final horas = find.textContaining(RegExp(r'\d:\d\d'));
      expect(horas, findsWidgets);
      expect(
        [
          for (final p in tester.renderObjectList<RenderParagraph>(horas))
            if (p.didExceedMaxLines) p.text.toPlainText(),
        ],
        isEmpty,
        reason: 'ninguna hora termina en «…»',
      );
    });

    testWidgets('decoración: los chips de vista y «Ver las N pendientes» '
        'dan 4.5:1 sobre su fondo (#397)', (tester) async {
      await _montar(tester, _backend(), rol: 'decoracion');
      // El color que la pantalla configura (las pruebas montan la app sin
      // su tema, así que lo pintado sería el de Material).
      Color colorDe(String texto) {
        final chip = find.ancestor(
            of: find.text(texto), matching: find.byType(ChoiceChip));
        if (chip.evaluate().isNotEmpty) {
          return tester.widget<ChoiceChip>(chip.first).labelStyle!.color!;
        }
        return tester
            .widget<TextButton>(find.ancestor(
                of: find.text(texto), matching: find.byType(TextButton)))
            .style!
            .foregroundColor!
            .resolve({})!;
      }
      Color tinte(Color c, double alfa) =>
          Color.alphaBlend(c.withValues(alpha: alfa), AppColors.pierArena);

      expect(
          contraste(colorDe('Próximos 15 días'), tinte(AppColors.pierVerde, .18)),
          greaterThanOrEqualTo(contrasteMinimoTexto));
      expect(
          contraste(colorDe('Todas las activas'), tinte(AppColors.pierVerde, .08)),
          greaterThanOrEqualTo(contrasteMinimoTexto));
      expect(
          contraste(colorDe('Ver las 5 pendientes'),
              tinte(AreaProduccion.decoracion.relleno, .06)),
          greaterThanOrEqualTo(contrasteMinimoTexto));
    });

    testWidgets('decoración ve su rol bajo la barra', (tester) async {
      await _montar(tester, _backend(), rol: 'decoracion');

      expect(find.text('Comandas'), findsOneWidget);
      expect(_rolEnEncabezado('Decoración'), findsOneWidget);
      expect(find.text('Pendientes de tu confirmación (5)'), findsOneWidget);
    });

    // Regresión de #280: como en el catálogo, con el buscador enfocado el
    // teclado se volvía a abrir solo al regresar de lo que se abre desde la
    // agenda (gerencia ve todos los botones).
    for (final (accion, boton) in [
      ('regresar del detalle', find.text('Juan Ruiz')),
      ('regresar de «Nueva comanda»', find.text('Nueva comanda')),
      ('regresar de las notificaciones', find.byTooltip('Notificaciones')),
      ('regresar de los pedidos del día', find.byTooltip('Pedidos del día')),
      (
        'regresar de la atención a clientes',
        find.byTooltip('Atención a clientes'),
      ),
      ('cerrar el menú', find.byTooltip('Más opciones')),
    ]) {
      testWidgets('$accion no le devuelve el foco al buscador', (
        tester,
      ) async {
        await _montar(tester, _backend(), rol: 'gerencia');
        await tester.enfocarSinTeclado(find.byType(TextField));

        await tester.abrirYCerrarSinTeclado(boton);
      }, tags: 'regresion');
    }

    // «Actividad del equipo» se abre desde el menú ⋮ (#397).
    testWidgets('regresar de la actividad del equipo no le devuelve el foco '
        'al buscador', (tester) async {
      await _montar(tester, _backend(), rol: 'gerencia');
      await tester.enfocarSinTeclado(find.byType(TextField));
      final agenda = ModalRoute.of(tester.element(find.byType(TextField)))!;

      await tester.tap(find.byTooltip('Más opciones'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Actividad del equipo'));
      await tester.pumpAndSettle();
      expect(agenda.isCurrent, isFalse, reason: 'se abrió la actividad');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(agenda.isCurrent, isTrue);
      expect(tester.algunCampoConFoco, isFalse);
      expect(tester.testTextInput.isVisible, isFalse);
    }, tags: 'regresion');
  });
}
