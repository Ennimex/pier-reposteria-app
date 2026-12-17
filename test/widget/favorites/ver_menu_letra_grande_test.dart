// test/widget/favorites/ver_menu_letra_grande_test.dart — «Ver Menú» en
// Favoritos sin favoritos, con las fuentes de la app, a 360 dp y con la
// letra del sistema al 100, 130 y 200 % (#403). El botón medía 52 de alto
// fijo: con la letra al 200 % el texto necesitaba más de lo que le dejaba el
// relleno y se veía poco más de la mitad de arriba. Ahora el botón crece con
// la letra; al 100 % sigue midiendo 52.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/data/repositories/favoritos_repository_remote.dart';
import 'package:pier_reposteria/data/repositories/productos_repository_remote.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/favorites/view_model/favorites_view_model.dart';
import 'package:pier_reposteria/ui/favorites/widgets/favorites_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/fuentes_reales.dart';

Future<void> _abrir(WidgetTester tester, {required double escala}) async {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final api = FakeApiClient(
    respuestas: {
      ApiConstants.favoritos: {'success': true, 'favoritos': <Object>[]},
      ApiConstants.categorias: {'success': true, 'categorias': <Object>[]},
    },
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: dependencias(api),
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, contenido) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(escala)),
          child: contenido!,
        ),
        home: FavoritesScreen(
          viewModel: FavoritesViewModel(
            favoritosRepo: FavoritosRepositoryRemote(api: api),
            productosRepo: ProductosRepositoryRemote(api: api),
            registrarInteres: (_) {},
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(cargarFuentesReales);

  for (final escala in [1.0, 1.3, 2.0]) {
    final porciento = '${(escala * 100).round()} %';
    testWidgets('al $porciento, «Ver Menú» se lee completo dentro del botón', (
      tester,
    ) async {
      await _abrir(tester, escala: escala);

      expect(tester.takeException(), isNull, reason: 'desborda al $porciento');
      final texto = find.text('Ver Menú');
      await tester.ensureVisible(texto);
      await tester.pumpAndSettle();
      final boton = find.ancestor(
        of: texto,
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      final p = tester.renderObject<RenderParagraph>(texto);
      expect(
        p.size.height,
        greaterThanOrEqualTo(p.textSize.height),
        reason: 'al $porciento el texto se corta por abajo',
      );
      final rectoBoton = tester.getRect(boton);
      final rectoTexto = tester.getRect(texto);
      expect(
        rectoBoton.top <= rectoTexto.top && rectoTexto.bottom <= rectoBoton.bottom,
        isTrue,
        reason: 'al $porciento el texto se sale del botón',
      );
      if (escala == 1.0) {
        expect(rectoBoton.height, 52, reason: 'al 100 % mide lo de hoy');
      }
      expect(texto.hitTestable(), findsOneWidget);
    });
  }
}
