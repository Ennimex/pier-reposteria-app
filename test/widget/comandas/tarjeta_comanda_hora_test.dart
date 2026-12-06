// test/widget/comandas/tarjeta_comanda_hora_test.dart — la hora de la
// tarjeta de comanda, con las fuentes de la app, a 360 dp y con la letra del
// sistema más grande (Android 12 llega a 130 % y Android 14 a 200 %). Nunca
// termina en «…» ni se parte a la mitad, y la tarjeta no se desborda (#398).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/domain/models/comanda.dart';
import 'package:pier_reposteria/ui/comandas/widgets/agenda_comandas_partes.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/utils/formatters.dart';

import '../../fakes/comandas_json.dart';
import '../../helpers/fuentes_reales.dart';

/// «Esta semana», el chip más ancho, para dejarle a la hora lo menos.
final ResumenComanda _comanda = ResumenComanda.fromJson(
    comandaJson(folio: 5004, dias: 5, hora: '16:00', semaforo: 'amarillo'));

final String _dia = sinCortes('Faltan 5 días');

/// «4:00 p. m.», con espacios normales o que no se parten.
final RegExp _hora = RegExp('4:00[  ]p\\.[  ]m\\.');

// La tarjeta a 360 dp: la lista deja 16 por lado y el recuadro de las
// pendientes, 13 más.
const double _anchoPendiente = 302;
const double _anchoPorDia = 328;

Future<RenderParagraph> _montar(
  WidgetTester tester, {
  required bool mostrarDia,
  required double escala,
}) async {
  await tester.pumpWidget(MaterialApp(
    theme: AppTheme.lightTheme,
    builder: (context, hijo) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(escala)),
      child: hijo!,
    ),
    home: Scaffold(
      body: ListView(
        children: [
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: mostrarDia ? _anchoPendiente : _anchoPorDia,
              child: TarjetaComanda(_comanda, mostrarDia: mostrarDia),
            ),
          ),
        ],
      ),
    ),
  ));
  return tester.renderObject<RenderParagraph>(find.textContaining(_hora));
}

/// Los renglones (por su altura) que ocupa [parte] dentro de [p].
Set<int> _renglones(RenderParagraph p, Pattern parte) {
  final texto = p.text.toPlainText();
  final encontrada = parte.allMatches(texto).firstOrNull;
  expect(encontrada, isNotNull, reason: '«$parte» en «$texto»');
  return {
    for (final caja in p.getBoxesForSelection(TextSelection(
      baseOffset: encontrada!.start,
      extentOffset: encontrada.end,
    )))
      caja.top.round(),
  };
}

String _porciento(double escala) => '${(escala * 100).round()} %';

void main() {
  setUpAll(cargarFuentesReales);

  group('pendientes de confirmar', () {
    testWidgets('con la letra normal, el día y la hora caben en un renglón',
        (tester) async {
      final p = await _montar(tester, mostrarDia: true, escala: 1);

      expect(_renglones(p, p.text.toPlainText()), hasLength(1));
    });

    for (final escala in [1.0, 1.15, 1.3, 1.5, 2.0]) {
      testWidgets('con la letra al ${_porciento(escala)}, ni el día ni la '
          'hora se parten', (tester) async {
        final p = await _montar(tester, mostrarDia: true, escala: escala);

        expect(p.didExceedMaxLines, isFalse, reason: 'termina en «…»');
        expect(_renglones(p, _dia), hasLength(1), reason: 'el día');
        expect(_renglones(p, _hora), hasLength(1), reason: 'la hora');
      });
    }
  });

  group('lista por día', () {
    for (final escala in [1.0, 1.3, 1.5]) {
      testWidgets('con la letra al ${_porciento(escala)}, la hora se lee '
          'completa', (tester) async {
        final p = await _montar(tester, mostrarDia: false, escala: escala);

        expect(p.didExceedMaxLines, isFalse, reason: 'termina en «…»');
        expect(_renglones(p, _hora), hasLength(1));
      });
    }

    testWidgets('con la letra al 200 %, la tarjeta no se desborda ni corta la '
        'hora con «…»', (tester) async {
      final p = await _montar(tester, mostrarDia: false, escala: 2);

      expect(p.didExceedMaxLines, isFalse);
    });
  });
}
