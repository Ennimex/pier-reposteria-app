// test/widget/more/quejas_screen_test.dart — la vista de «Mis Quejas» pinta
// lo que expone su ViewModel (MVVM, Fase 3), sin red.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/quejas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/queja.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/more/view_model/quejas_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/quejas_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

Future<void> _montar(WidgetTester tester, FakeApiClient api) async {
  // Pantalla de celular: la hoja del formulario no cabe en 800×600.
  tester.view
    ..physicalSize = const Size(1440, 3040)
    ..devicePixelRatio = 3.5;
  addTearDown(tester.view.reset);
  await tester.pumpApp(
    QuejasScreen(
      viewModel: QuejasViewModel(
        quejasRepo: QuejasRepositoryRemote(api: api),
        pedidosRepo: PedidosRepositoryRemote(api: api),
      ),
    ),
    api: api,
  );
  await tester.pump();
}

final Map<String, dynamic> _sinPedidos = {
  ApiConstants.misPedidos: {'success': true, 'pedidos': <Object>[]},
};

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('QuejasScreen', () {
    testWidgets('con «Pier Clásico», el subtítulo y el contador del '
        'encabezado dan 4.5:1 sobre su verde (#397)', (tester) async {
      final api = FakeApiClient(
        respuestas: {
          ..._sinPedidos,
          ApiConstants.misQuejas: {
            'success': true,
            'quejas': [
              {
                'id': 7,
                'ticket': 'QJ-0007',
                'tipo': 'sugerencia',
                'categoria': 'servicio',
                'asunto': 'Más horarios',
                'descripcion': 'Abran los domingos',
                'estado': 'pendiente',
                'created_at': '2026-10-02T15:00:00',
              },
            ],
          },
          ApiConstants.configuracionSeccion('personalizacion'): {
            'success': true,
            'config': {'modo_auto': false, 'tema_activo': 'normal'},
          },
        },
      );
      await _montar(tester, api);
      await tester.pump();

      final fondo = AppColors.pierVerdeOscuro;
      expect(fondo, temaNormal.colores.verdeOscuro);
      final subtitulo = tester
          .widget<Text>(find.text('Quejas, sugerencias y comentarios'))
          .style!
          .color!;
      expect(contraste(Color.alphaBlend(subtitulo, fondo), fondo),
          greaterThanOrEqualTo(contrasteMinimoTexto));
      // El contador va en una píldora de blanco al 15 % sobre el verde.
      final pildora =
          Color.alphaBlend(Colors.white.withValues(alpha: 0.15), fondo);
      final contador =
          tester.widget<Text>(find.text('1 registro')).style!.color!;
      expect(contraste(Color.alphaBlend(contador, pildora), pildora),
          greaterThanOrEqualTo(contrasteMinimoTexto));
    });

    testWidgets('sin quejas muestra el estado vacío', (tester) async {
      final api = FakeApiClient(
        respuestas: {
          ..._sinPedidos,
          ApiConstants.misQuejas: {'success': true, 'quejas': <Object>[]},
        },
      );
      await _montar(tester, api);

      expect(find.text('Sin quejas registradas'), findsOneWidget);
    });

    testWidgets('pinta la queja y al abrirla muestra detalle y respuesta',
        (tester) async {
      final api = FakeApiClient(
        respuestas: {
          ApiConstants.misPedidos: {
            'success': true,
            'pedidos': [
              {'id': 9, 'numero': 'PIER-9', 'estado': 'entregado', 'total': '640'},
            ],
          },
          ApiConstants.misQuejas: {
            'success': true,
            'quejas': [
              {
                'id': 7,
                'ticket': 'QJ-0007',
                'pedido_id': 9,
                'tipo': 'sugerencia',
                'categoria': 'servicio',
                'asunto': 'Más horarios',
                'descripcion': 'Abran los domingos',
                'estado': 'resuelto',
                'respuesta': 'Desde noviembre abrimos',
                'created_at': '2026-10-02T15:00:00',
              },
            ],
          },
        },
      );
      await _montar(tester, api);

      expect(find.text('1 registro'), findsOneWidget);
      expect(find.text('QJ-0007'), findsOneWidget);
      expect(find.text('Resuelto'), findsOneWidget);
      expect(find.text('Sugerencia'), findsOneWidget);
      expect(find.text('Servicio'), findsOneWidget);
      expect(find.text('2 Oct, 2026'), findsOneWidget);
      expect(find.text('Abran los domingos'), findsNothing);

      await tester.tap(find.text('Más horarios'));
      await tester.pump();

      expect(find.text('Abran los domingos'), findsOneWidget);
      expect(find.text('Pedido #PIER-9'), findsOneWidget);
      expect(find.text('Desde noviembre abrimos'), findsOneWidget);
    });

    testWidgets('la hoja Nueva avisa si faltan campos', (tester) async {
      final api = FakeApiClient(
        respuestas: {
          ..._sinPedidos,
          ApiConstants.misQuejas: {'success': true, 'quejas': <Object>[]},
        },
      );
      await _montar(tester, api);

      await tester.tap(find.text('Nueva'));
      await tester.pumpAndSettle();
      expect(find.text('Nueva queja o sugerencia'), findsOneWidget);

      await tester.tap(find.text('Enviar queja'));
      await tester.pump();

      expect(find.text('Completa todos los campos obligatorios'),
          findsOneWidget);
      expect(api.llamo(ApiConstants.crearQueja), isFalse);
    });

    // #269: el aviso nombra lo que se envió (queja, sugerencia o
    // comentario), con su ticket.
    for (final (tipo, aviso) in [
      (TipoQueja.queja, 'Queja enviada — ticket QJ-0010'),
      (TipoQueja.sugerencia, 'Sugerencia enviada — ticket QJ-0010'),
      (TipoQueja.comentario, 'Comentario enviado — ticket QJ-0010'),
    ]) {
      testWidgets('al enviar el tipo ${tipo.etiqueta} avisa «$aviso»',
          (tester) async {
        final api = FakeApiClient(
          respuestas: {
            ..._sinPedidos,
            ApiConstants.misQuejas: {'success': true, 'quejas': <Object>[]},
            ApiConstants.crearQueja: {
              'success': true,
              'queja': {'id': 10, 'ticket': 'QJ-0010'},
            },
          },
        );
        await _montar(tester, api);

        await tester.tap(find.text('Nueva'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(DropdownButton<TipoQueja>));
        await tester.pumpAndSettle();
        await tester.tap(find.text(tipo.etiqueta).last);
        await tester.pumpAndSettle();
        await tester.enterText(
            find.widgetWithText(TextField, 'Describe brevemente tu queja'),
            'Horarios');
        await tester.enterText(
            find.widgetWithText(TextField, 'Detalla tu queja o sugerencia...'),
            'Abran los domingos');
        final enviar = find.text('Enviar queja');
        await tester.ensureVisible(enviar);
        await tester.pumpAndSettle();
        await tester.tap(enviar);
        await tester.pumpAndSettle();

        expect(api.ultima(ApiConstants.crearQueja)?.body?['tipo'], tipo.name);
        expect(find.text(aviso), findsOneWidget);
      }, tags: 'regresion');
    }
  });
}
