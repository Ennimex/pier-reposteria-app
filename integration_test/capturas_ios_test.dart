// integration_test/capturas_ios_test.dart — capturas de la app en un
// simulador de iPhone (ios.yml, trabajo «Simulador de iPhone»): el Inicio, el
// catálogo y el detalle del primer producto, sin iniciar sesión, con el
// servidor real (producción, solo lectura). Las guarda el lado de la
// computadora (test_driver/capturas_driver.dart) en
// build/resultados/capturas_ios/, y el flujo las deja en Artifacts
// (docs/APP_STORE.md).
//
//   flutter drive --driver=test_driver/capturas_driver.dart \
//     --target=integration_test/capturas_ios_test.dart -d <simulador>
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:pier_reposteria/routing/app_routes.dart';
import 'package:pier_reposteria/ui/home/widgets/home_screen.dart';
import 'package:pier_reposteria/ui/products/widgets/producto_catalogo_card.dart';

import 'ayudas/servidor_real.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Inicio, catálogo y detalle del primer producto', (tester) async {
    await abrirLaApp(tester, initialLocation: AppRoutes.splash);

    // Del splash al Inicio; las secciones llegan del servidor, y la primera
    // petición puede tardar porque el servidor gratuito se duerme.
    await esperar(
      tester,
      find.byType(HomeScreen),
      limite: esperaDelServidor,
      motivo: 'el Inicio no abrió',
    );
    await esperar(tester, pestana('Catálogo'), limite: esperaDelServidor);
    await _asentar(tester);
    await binding.takeScreenshot('01_inicio');

    await tester.tap(pestana('Catálogo'));
    final tarjeta = find.byType(ProductoCatalogoCard);
    await esperar(
      tester,
      tarjeta,
      limite: esperaDelServidor,
      motivo: 'el catálogo no mostró productos',
    );
    await _asentar(tester);
    await binding.takeScreenshot('02_catalogo');

    await tester.tap(tarjeta.first);
    await esperar(
      tester,
      find.widgetWithText(ElevatedButton, 'Añadir'),
      limite: esperaDelServidor,
      motivo: 'el detalle del producto no abrió',
    );
    await _asentar(tester);
    await binding.takeScreenshot('03_detalle');
  });
}

/// Deja pasar unos segundos para que terminen las animaciones de entrada y
/// lleguen las imágenes de red. No se usa pumpAndSettle: los esqueletos de
/// carga animan sin parar y nunca se asentaría.
Future<void> _asentar(WidgetTester tester) async {
  for (var cuadro = 0; cuadro < 40; cuadro++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
