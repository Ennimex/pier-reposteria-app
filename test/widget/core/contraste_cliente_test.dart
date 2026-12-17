// test/widget/core/contraste_cliente_test.dart — el contraste de los textos
// de las pantallas del cliente que usan la paleta de temporada (#400), con
// cada una de las 12 paletas: las ofertas de temporada y las sucursales del
// Inicio, «Nuestro Recorrido» de Nosotros, «Más» con sesión (el encabezado y
// «Encuéntranos») y el encabezado de «Mis Quejas». Todo texto normal pide
// 4.5:1 y el grande, 3:1. El catálogo va en catalogo_contraste_test.
//
// Los rellenos de las paletas no cambian (son espejo de la web): lo que se
// ajusta es el color del texto.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/data/repositories/pedidos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/quejas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/info_nosotros.dart';
import 'package:pier_reposteria/domain/models/promociones_inicio.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/home/widgets/home_promociones.dart';
import 'package:pier_reposteria/ui/home/widgets/home_sucursal.dart';
import 'package:pier_reposteria/ui/more/view_model/quejas_view_model.dart';
import 'package:pier_reposteria/ui/more/widgets/more_screen.dart';
import 'package:pier_reposteria/ui/more/widgets/quejas_screen.dart';
import 'package:pier_reposteria/ui/public/widgets/about_us_partes.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/contraste_pantalla.dart';
import '../../helpers/fuentes_reales.dart';
import '../../helpers/pump_app.dart';

/// El backend falso, con [tema] elegido en el panel: sin esto TemaProvider
/// aplicaría el de la fecha y todas las pruebas medirían el mismo.
FakeApiClient _api(TemaPier tema) => FakeApiClient(
  respuestas: {
    ApiConstants.configuracionSeccion('personalizacion'): {
      'success': true,
      'config': {'modo_auto': false, 'tema_activo': tema.id},
    },
    ApiConstants.login: {
      'success': true,
      'token': 'jwt',
      'user': {
        'id': 1,
        'nombre': 'Ana',
        'apellido': 'López',
        'email': 'ana@pier.mx',
        'rol': 'cliente',
      },
    },
    ApiConstants.misPedidos: {'success': true, 'pedidos': <Object>[]},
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
          'created_at': '2026-12-01T12:00:00Z',
        },
      ],
    },
  },
);

/// Cuatro ofertas de temporada: cada tarjeta lleva su propio color.
final PromocionesInicio _ofertas = PromocionesInicio.fromLista([
  for (var i = 1; i <= 4; i++)
    {
      'tipo': 'temporada',
      'producto_id': i,
      'producto_nombre': 'Rosca $i',
      'precio_chico': 300,
      'descuento_porcentaje': 10,
      'nombre_temporada': 'Temporada de rosca',
    },
]);

final List<EtapaRecorrido> _etapas = [
  for (final anio in ['2009', '2015', '2020', '2026'])
    EtapaRecorrido(anio: anio, titulo: 'Etapa $anio'),
];

/// Monta [hijo] con la paleta [tema] y, con [sesion], la de un cliente, y
/// devuelve los textos con poco contraste.
Future<List<TextoConPocoContraste>> _medir(
  WidgetTester tester,
  TemaPier tema,
  Widget hijo, {
  bool sesion = false,
}) async {
  tester.view
    ..physicalSize = const Size(360, 3000)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  AppColors.aplicarPaleta(tema.colores);
  await tester.pumpWidget(
    MultiProvider(
      providers: dependencias(_api(tema)),
      child: appConTema(hijo),
    ),
  );
  if (sesion) await tester.iniciarSesion(find.byWidget(hijo));
  await tester.pump();
  await tester.pump(const Duration(seconds: 2));
  expect(
    AppColors.pierVerde,
    tema.colores.verde,
    reason: 'la paleta que se mide es la de ${tema.nombre}',
  );
  return textosConPocoContraste(tester);
}

Widget _enScaffold(Widget hijo) =>
    Scaffold(body: SingleChildScrollView(child: hijo));

void main() {
  setUpAll(cargarFuentesReales);
  tearDown(() => AppColors.aplicarPaleta(temaNormal.colores));

  for (final tema in [temaNormal, ...catalogoTemas]) {
    group(tema.nombre, () {
      testWidgets('Inicio: ofertas de temporada', (tester) async {
        final malos = await _medir(
          tester,
          tema,
          _enScaffold(HomeOfertasTemporada(promociones: _ofertas)),
        );
        expect(malos, isEmpty, reason: malos.join('\n'));
      });

      testWidgets('Inicio: sucursales', (tester) async {
        final malos = await _medir(
          tester,
          tema,
          _enScaffold(
            const HomeSucursal(
              contacto: {},
              sucursales: [
                {
                  'sucursal': 'Sucursal Aviación',
                  'descripcion': 'Especializada en pasteles',
                  'horario': 'Lun - Dom: 8:00 AM - 9:00 PM',
                },
                {
                  'sucursal': 'Sucursal Tahuizan',
                  'descripcion': 'Café y sodas italianas',
                  'horario': 'Lun - Dom: 9:00 AM - 10:00 PM',
                },
              ],
            ),
          ),
        );
        expect(malos, isEmpty, reason: malos.join('\n'));
      });

      testWidgets('Nosotros: «Nuestro Recorrido»', (tester) async {
        final malos = await _medir(
          tester,
          tema,
          _enScaffold(SeccionRecorrido(etapas: _etapas)),
        );
        expect(malos, isEmpty, reason: malos.join('\n'));
      });

      testWidgets('Más, con sesión', (tester) async {
        final malos = await _medir(
          tester,
          tema,
          const MoreScreen(),
          sesion: true,
        );
        expect(malos, isEmpty, reason: malos.join('\n'));
      });

      testWidgets('Mis Quejas: encabezado', (tester) async {
        final api = _api(tema);
        final malos = await _medir(
          tester,
          tema,
          QuejasScreen(
            viewModel: QuejasViewModel(
              quejasRepo: QuejasRepositoryRemote(api: api),
              pedidosRepo: PedidosRepositoryRemote(api: api),
            ),
          ),
        );
        expect(malos, isEmpty, reason: malos.join('\n'));
      });
    });
  }
}
