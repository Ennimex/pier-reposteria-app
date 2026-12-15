// test/widget/favorites/favorito_tarjeta_desborde_test.dart — la tarjeta de
// «Mis Favoritos» cabe en su celda en pantallas angostas y con la letra del
// sistema grande (#405). La celda mide lo que le da la pantalla (su ancho
// entre 0.72); el texto de abajo toma lo que necesita y la foto cede el resto,
// como en el catálogo (#362). Antes el texto tenía una parte fija del alto y
// en un celular de 360 de ancho, con Poppins, desbordaba 4.4 px por abajo.
// Con la fuente de prueba no se notaba: por eso va con las fuentes reales.
@Tags(['regresion'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/favorites/view_model/favorites_view_model.dart';
import 'package:pier_reposteria/ui/favorites/widgets/favorites_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/fuentes_reales.dart';
import '../../helpers/pump_app.dart';

/// Dos favoritos sin precio, como llegan del backend en la lista.
FakeApiClient _api() => FakeApiClient(respuestas: {
      ApiConstants.favoritos: {
        'success': true,
        'favoritos': [
          {'id': 36, 'nombre': 'Fresa Matcha Bliss', 'categoria': 'Pasteles'},
          {'id': 40, 'nombre': 'Pay de queso', 'categoria': 'Pays'},
        ],
      },
    });

/// Monta Favoritos en un celular de [pantalla] de ancho con la letra del
/// sistema a [letra], con el tema de la app (de ahí sale el interlineado).
Future<void> _montar(
  WidgetTester tester, {
  required double pantalla,
  double letra = 1,
}) async {
  tester.view
    ..physicalSize = Size(pantalla * 2, 1600)
    ..devicePixelRatio = 2;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = letra;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

  final api = _api();
  await tester.pumpApp(
    Theme(
      data: AppTheme.lightTheme,
      child: FavoritesScreen(
        viewModel: FavoritesViewModel(
          favoritosRepo: FavoritosRepositoryRemote(api: api),
          productosRepo: ProductosRepositoryRemote(api: api),
          registrarInteres: (_) {},
        ),
      ),
    ),
    api: api,
  );
  await tester.pumpAndSettle();
}

/// Pantallas (ancho) con la letra del sistema agrandada.
const List<(double, double)> _conLetraGrande = [
  (320, 1.3),
  (360, 1.3),
  (411, 1.3),
  (411, 2),
];

void main() {
  setUpAll(cargarFuentesReales);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('La tarjeta de Favoritos cabe en su celda (#405)', () {
    for (final pantalla in <double>[320, 360, 384, 411]) {
      testWidgets('en un celular de ${pantalla.round()} de ancho',
          (tester) async {
        await _montar(tester, pantalla: pantalla);

        expect(find.text('Fresa Matcha Bliss'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    for (final (pantalla, letra) in _conLetraGrande) {
      testWidgets('en un celular de ${pantalla.round()} de ancho con la letra '
          'del sistema al ${(letra * 100).round()} %', (tester) async {
        await _montar(tester, pantalla: pantalla, letra: letra);

        expect(find.text('Fresa Matcha Bliss'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
