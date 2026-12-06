// test/widget/home/frase_inicio_letra_grande_test.dart — el renglón bajo el
// saludo del Inicio con cada frase de lib/config/frases_inicio.dart, con las
// fuentes de la app y a 360 dp (el ancho de los teléfonos más angostos), con
// sesión (la campana le quita espacio). A 100 % cabe en un renglón; con la
// letra del sistema más grande (Android 12 llega a 130 % y Android 14 a
// 200 %) baja a un segundo renglón entero: nunca termina en «…», no se corta
// por abajo y el encabezado no se desborda.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/config/frases_inicio.dart';
import 'package:pier_reposteria/ui/core/state/auth_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/home/widgets/home_encabezado.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/fuentes_reales.dart';
import '../../helpers/pump_app.dart';

/// Todas las frases del archivo.
final List<String> _frases = [
  ...frasesManana,
  ...frasesTarde,
  ...frasesNoche,
  for (final frases in frasesPorTemporada.values) ...frases,
  for (final fecha in fechasEspeciales) ...fecha.frases,
];

FakeApiClient _backend() => FakeApiClient(respuestas: {
      ApiConstants.login: {
        'success': true,
        'token': 'jwt',
        'user': {'id': 1, 'nombre': 'Ana', 'email': 'ana@pier.mx'},
      },
      ApiConstants.notificaciones: {
        'success': true,
        'notificaciones': <dynamic>[],
      },
    });

/// Los renglones que ocupa el texto de [p].
int _renglones(RenderParagraph p) => {
      for (final caja in p.getBoxesForSelection(TextSelection(
        baseOffset: 0,
        extentOffset: p.text.toPlainText().length,
      )))
        caja.top.round(),
    }.length;

void main() {
  setUpAll(cargarFuentesReales);

  for (final escala in [1.0, 1.3, 1.5, 2.0]) {
    testWidgets('con la letra al ${(escala * 100).round()} % y sesión, cada '
        'frase se lee completa a 360 dp', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      final proveedores = dependencias(_backend());

      Widget app(String frase) => MultiProvider(
            providers: proveedores,
            child: MaterialApp(
              theme: AppTheme.lightTheme,
              builder: (context, hijo) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(escala)),
                child: hijo!,
              ),
              home: Scaffold(
                body: Align(
                  alignment: Alignment.topCenter,
                  child: Builder(
                    // Cada frase con su propio encabezado: sin el cruce
                    // animado de la anterior.
                    builder: (context) => KeyedSubtree(
                      key: ValueKey(frase),
                      child: HomeEncabezado(
                        auth: context.watch<AuthProvider>(),
                        frase: frase,
                        onVolverDeNotificaciones: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

      await tester.pumpWidget(app(_frases.first));
      await tester.iniciarSesion(find.byType(HomeEncabezado));
      await tester.pump();
      expect(find.text('Hola, Ana'), findsOneWidget);

      for (final frase in _frases) {
        await tester.pumpWidget(app(frase));
        expect(tester.takeException(), isNull, reason: '«$frase» desborda');
        final p = tester.renderObject<RenderParagraph>(find.text(frase));
        expect(p.didExceedMaxLines, isFalse, reason: '«$frase» termina en «…»');
        expect(p.size.height, greaterThanOrEqualTo(p.textSize.height),
            reason: '«$frase» se corta por abajo');
        expect(_renglones(p), escala == 1.0 ? 1 : lessThanOrEqualTo(2),
            reason: '«$frase» a ${(escala * 100).round()} %');
      }
    });
  }
}
