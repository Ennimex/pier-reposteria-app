// test/widget/core/contraste_personal_test.dart — el contraste de los textos
// de las pantallas del personal y del repartidor que cita #400, con la
// paleta de su rol: el detalle de una entrega asignada y en camino («Salir
// en camino», «Cómo llegar», «Llegué al domicilio», «Reportar»), el perfil
// del repartidor («Cerrar sesión») y los avisos de comandas. Todo texto
// normal pide 4.5:1 y el grande, 3:1.
//
// Los rellenos (el azul de «En camino», la terracota de los avisos de error)
// no cambian: lo que se ajusta es el color del texto.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/data/repositories/entregas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/entrega_model.dart';
import 'package:pier_reposteria/ui/comandas/widgets/agenda_comandas_partes.dart';
import 'package:pier_reposteria/ui/comandas/widgets/agenda_comandas_screen.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/colores_rol.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/repartidor/view_model/repartidor_view_model.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/entrega_detail_screen.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/perfil_repartidor_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/comandas_json.dart';
import '../../fakes/fake_api_client.dart';
import '../../helpers/contraste_pantalla.dart';
import '../../helpers/fuentes_reales.dart';
import '../../helpers/pump_app.dart';

FakeApiClient _api(String rol, {Map<String, dynamic> extra = const {}}) =>
    FakeApiClient(
  respuestas: {
    ...extra,
    ApiConstants.login: {
      'success': true,
      'token': 'jwt',
      'user': {
        'id': 3,
        'nombre': 'Luis',
        'apellido': 'Pérez',
        'email': 'luis@pier.mx',
        'rol': rol,
      },
    },
  },
);

EntregaRepartidor _entrega(String estado) => EntregaRepartidor.fromJson({
  'id': 9,
  'estado': estado,
  'numero': 'PIER-0041',
  'total': 330,
  'costo_envio': 30,
  'metodo_pago': 'efectivo',
  'cliente_nombre': 'Ana',
  'cliente_apellido': 'López',
  'cliente_telefono': '7719998888',
  'direccion_entrega': {
    'alias': 'Casa',
    'calle_numero': 'Juárez 12',
    'colonia': 'Centro',
    'telefono_contacto': '7711234567',
  },
});

/// Monta [hijo] con la sesión de un [rol] (su paleta) y devuelve los textos
/// con poco contraste.
Future<List<TextoConPocoContraste>> _medir(
  WidgetTester tester,
  String rol,
  Widget Function(BuildContext context) hijo, {
  Map<String, dynamic> extra = const {},
}) async {
  tester.view
    ..physicalSize = const Size(412, 2400)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    MultiProvider(
      providers: dependencias(_api(rol, extra: extra)),
      child: appConTema(Builder(builder: hijo)),
    ),
  );
  await tester.iniciarSesion(find.byType(Builder).last);
  await tester.pumpAndSettle();
  expect(
    AppColors.pierVerde,
    paletaDeRol(rol)!.verde,
    reason: 'la paleta que se mide es la de $rol',
  );
  return textosConPocoContraste(tester);
}

void main() {
  setUpAll(cargarFuentesReales);
  tearDown(() => AppColors.aplicarPaleta(temaNormal.colores));

  group('Repartidor', () {
    for (final estado in ['asignada', 'en_camino']) {
      testWidgets('detalle de una entrega $estado', (tester) async {
        final malos = await _medir(
          tester,
          'repartidor',
          (_) => EntregaDetailScreen(
            entrega: _entrega(estado),
            alCambiar: () async {},
          ),
        );
        expect(malos, isEmpty, reason: malos.join('\n'));
      });
    }

    testWidgets('perfil', (tester) async {
      final malos = await _medir(
        tester,
        'repartidor',
        // Es el cuerpo de una pestaña del panel: va dentro de su Scaffold
        (context) => Scaffold(
          body: PerfilRepartidorScreen(
            viewModel: RepartidorViewModel(
              repo: EntregasRepositoryRemote(api: _api('repartidor')),
            ),
          ),
        ),
      );
      expect(malos, isEmpty, reason: malos.join('\n'));
    });
  });

  for (final rol in ['empleado', 'gerencia', 'direccion_general', 'hornos', 'decoracion']) {
    testWidgets('aviso de error de comandas ($rol)', (tester) async {
      final malos = await _medir(
        tester,
        rol,
        (context) => Scaffold(
          body: Center(
            child: TextButton(
              onPressed: () => avisoComandas(context, 'No se pudo guardar'),
              child: const Text('Probar'),
            ),
          ),
        ),
      );
      expect(malos, isEmpty, reason: malos.join('\n'));
      await tester.tap(find.text('Probar'));
      // El primer cuadro solo arranca la animación de entrada del aviso
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('No se pudo guardar'), findsOneWidget);
      final enElAviso = textosConPocoContraste(tester);
      expect(enElAviso, isEmpty, reason: enElAviso.join('\n'));
    });
  }

  const roles = [
    'empleado',
    'gerencia',
    'direccion_general',
    'hornos',
    'decoracion',
  ];
  for (final rol in roles) {
    group('Agenda ($rol)', () {
      testWidgets('con una comanda vencida', (tester) async {
        final agenda = agendaJson([
          comandaJson(fecha: '2026-10-11', dias: -1, semaforo: 'rojo'),
          comandaJson(id: 2, folio: 5002, cliente: 'Juan Ruiz'),
        ]);
        final malos = await _medir(
          tester,
          rol,
          (_) => const AgendaComandasScreen(),
          extra: {
            '/comandas?vista=proximas': agenda,
            '/comandas?vista=activas': agenda,
          },
        );
        expect(malos, isEmpty, reason: malos.join('\n'));
      });

      testWidgets('si no carga, «Reintentar»', (tester) async {
        final malos = await _medir(
          tester,
          rol,
          (_) => const AgendaComandasScreen(),
          extra: {
            '/comandas?vista=proximas': {
              'success': false,
              'message': 'Sin conexión',
            },
            '/comandas?vista=activas': {
              'success': false,
              'message': 'Sin conexión',
            },
          },
        );
        expect(find.text('Reintentar'), findsOneWidget);
        expect(malos, isEmpty, reason: malos.join('\n'));
      });

      testWidgets('un diálogo con «Volver» sin color propio', (tester) async {
        await _medir(
          tester,
          rol,
          (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showDialog<void>(
                  context: context,
                  builder: (dialogo) => AlertDialog(
                    title: const Text('¿Confirmas?'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialogo),
                        child: const Text('Volver'),
                      ),
                    ],
                  ),
                ),
                child: const Text('Abrir'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();
        expect(find.text('Volver'), findsOneWidget);
        final malos = textosConPocoContraste(tester);
        expect(malos, isEmpty, reason: malos.join('\n'));
      });
    });
  }
}
