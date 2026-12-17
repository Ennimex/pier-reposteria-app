// test/widget/home/inicio_letra_grande_test.dart — el carrusel y el buscador
// del Inicio con las fuentes de la app, a 360 dp (los teléfonos más angostos)
// y con la letra del sistema al 100, 130 y 200 % (Android 14 llega a 200 %).
//
// #402: con la letra al 200 % el texto de la diapositiva no cabía en los 220
// de alto fijos: el título perdía su última palabra y el botón «Ver Catálogo»
// quedaba fuera de la tarjeta. Ahora la tarjeta crece con el texto (al 100 %
// sigue midiendo 220) y cada slide se lee completo, con su botón a la vista.
//
// #403: el texto de ayuda del buscador se partía en tres renglones y el
// buscador crecía de 62 a 145. Ahora va en un renglón, con «…» si no cabe.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/home/view_model/home_view_model.dart';
import 'package:pier_reposteria/ui/home/widgets/home_carrusel.dart';
import 'package:pier_reposteria/ui/home/widgets/home_encabezado.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/fuentes_reales.dart';

const List<double> _escalas = [1.0, 1.3, 2.0];

String _porciento(double escala) => '${(escala * 100).round()} %';

/// Monta [hijo] a 360 dp con la letra a [escala] y el tema de la app.
Future<void> _montar(
  WidgetTester tester,
  Widget hijo, {
  required double escala,
}) async {
  tester.view.physicalSize = const Size(360, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    MultiProvider(
      providers: dependencias(FakeApiClient()),
      child: MaterialApp(
        theme: AppTheme.lightTheme,
        builder: (context, contenido) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(escala)),
          child: contenido!,
        ),
        home: Scaffold(
          body: Align(alignment: Alignment.topCenter, child: hijo),
        ),
      ),
    ),
  );
  await tester.pump();
}

/// Los renglones que ocupa el texto de [p].
int _renglones(RenderParagraph p) => {
  for (final caja in p.getBoxesForSelection(
    TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText().length),
  ))
    caja.top.round(),
}.length;

/// [texto] se ve entero: sin «…» de más y sin cortarse por abajo.
void _completo(WidgetTester tester, String texto, String donde) {
  final p = tester.renderObject<RenderParagraph>(find.text(texto));
  expect(p.didExceedMaxLines, isFalse, reason: '$donde: «$texto» lleva «…»');
  expect(
    p.size.height,
    greaterThanOrEqualTo(p.textSize.height),
    reason: '$donde: «$texto» se corta por abajo',
  );
}

void main() {
  setUpAll(cargarFuentesReales);

  group('Carrusel (#402)', () {
    for (final escala in _escalas) {
      for (final slide in HomeViewModel.slidesDeRespaldo) {
        final donde = '«${slide.cta}» al ${_porciento(escala)}';
        testWidgets('$donde: se lee completo y el botón queda en la tarjeta', (
          tester,
        ) async {
          await _montar(
            tester,
            HomeCarrusel(slides: [slide]),
            escala: escala,
          );

          expect(tester.takeException(), isNull, reason: '$donde desborda');
          // La tarjeta, sin los 16 de margen a los lados
          final tarjeta = tester
              .getRect(find.byType(HomeCarrusel))
              .sinOrillas(16);
          if (escala == 1.0) {
            expect(tarjeta.height, 220, reason: 'al 100 % mide lo de hoy');
          }
          for (final texto in [slide.etiqueta, slide.titulo, slide.subtitulo]) {
            _completo(tester, texto, donde);
          }
          _completo(tester, slide.cta, donde);
          final boton = tester.getRect(find.text(slide.cta));
          expect(
            tarjeta.contains(boton.topLeft) &&
                tarjeta.contains(boton.bottomRight - const Offset(1, 1)),
            isTrue,
            reason: '$donde: el botón se sale de la tarjeta ($boton en $tarjeta)',
          );
          expect(find.text(slide.cta).hitTestable(), findsOneWidget);

          // Desmonta para cancelar el temporizador del carrusel
          await tester.pumpWidget(const SizedBox());
        });
      }
    }
  });

  group('Buscador (#403)', () {
    const ayuda = 'Busca tu pastel favorit...';

    for (final escala in _escalas) {
      testWidgets('al ${_porciento(escala)}, la ayuda va en un renglón', (
        tester,
      ) async {
        await _montar(tester, const HomeBuscador(), escala: escala);

        expect(tester.takeException(), isNull);
        final p = tester.renderObject<RenderParagraph>(find.text(ayuda));
        expect(_renglones(p), 1, reason: 'al ${_porciento(escala)}');
        if (escala == 1.0) {
          // Al 100 % se ve igual que hoy: el texto completo, sin «…» de más
          expect(p.didExceedMaxLines, isFalse);
        }
        // El botón «Buscar» se lee completo
        _completo(tester, 'Buscar', 'al ${_porciento(escala)}');
      });
    }
  });
}

extension on Rect {
  /// El rectángulo sin [orilla] de cada lado.
  Rect sinOrillas(double orilla) =>
      Rect.fromLTRB(left + orilla, top, right - orilla, bottom);
}
