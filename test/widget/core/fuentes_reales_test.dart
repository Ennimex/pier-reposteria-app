// test/widget/core/fuentes_reales_test.dart — con las fuentes de la app, no
// con la de pruebas (#398). La línea de Poppins mide 1.5 veces la letra y la
// de Roboto 1.17: sin un alto de línea propio, la etiqueta de un botón de alto
// fijo se cortaba por abajo. Los chips también escriben en Poppins.
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/core/themes/text_styles.dart';

import '../../helpers/fuentes_reales.dart';

Future<void> _montar(WidgetTester tester, Widget hijo) =>
    tester.pumpWidget(MaterialApp(
      theme: AppTheme.lightTheme,
      home: Scaffold(body: Center(child: hijo)),
    ));

RenderParagraph _parrafo(WidgetTester tester, String texto) =>
    tester.renderObject<RenderParagraph>(find.text(texto));

/// Distancia de la parte de arriba del párrafo a la línea base del texto.
double _lineaBase(RenderParagraph p) => (TextPainter(
      text: p.text,
      textDirection: TextDirection.ltr,
      textScaler: p.textScaler,
    )..layout(maxWidth: p.size.width))
        .computeDistanceToActualBaseline(TextBaseline.alphabetic);

final Map<String, Widget Function(Widget etiqueta)> _botones = {
  'ElevatedButton': (e) => ElevatedButton(onPressed: () {}, child: e),
  'OutlinedButton': (e) => OutlinedButton(onPressed: () {}, child: e),
};

void main() {
  setUpAll(cargarFuentesReales);

  group('botones de alto fijo, con 16 de relleno arriba y abajo', () {
    // Como en la app: «Aplicar filtros» (catalogo_sheets, 50 de alto, 15
    // w600) e «Ir al Login» (reset_password_screen, 52, 16 en negrita).
    final casos = [
      (50.0, 'Aplicar filtros', FontWeight.w600, 15.0),
      (52.0, 'Ir al Login', FontWeight.bold, 16.0),
    ];
    for (final MapEntry(key: tipo, value: boton) in _botones.entries) {
      for (final (alto, texto, peso, tamano) in casos) {
        testWidgets('$tipo de $alto: «$texto» se ve completo', (tester) async {
          await _montar(
            tester,
            SizedBox(
              width: 300,
              height: alto,
              child: boton(Text(
                texto,
                style: TextStyle(fontSize: tamano, fontWeight: peso),
              )),
            ),
          );

          final p = _parrafo(tester, texto);
          expect(p.size.height, greaterThanOrEqualTo(p.textSize.height),
              reason: 'el texto mide ${p.textSize.height} y le dejan '
                  '${p.size.height}');
        });
      }

      testWidgets('$tipo de 48: las letras de «Iniciar Sesión» quedan '
          'dentro del botón', (tester) async {
        // more_screen: 48 de alto, así que al texto le quedan 16.
        await _montar(
          tester,
          SizedBox(
            width: 300,
            height: 48,
            child: boton(const Text('Iniciar Sesión')),
          ),
        );

        final p = _parrafo(tester, 'Iniciar Sesión');
        expect(_lineaBase(p), lessThanOrEqualTo(p.size.height));
      });
    }
  });

  testWidgets('los ChoiceChip escriben en Poppins', (tester) async {
    await _montar(
      tester,
      ChoiceChip(
        label: const Text('Hoy y vencidos'),
        selected: true,
        onSelected: (_) {},
      ),
    );

    expect(_parrafo(tester, 'Hoy y vencidos').text.style?.fontFamily,
        AppTextStyles.sans);
  });
}
