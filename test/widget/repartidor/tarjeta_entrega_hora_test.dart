// test/widget/repartidor/tarjeta_entrega_hora_test.dart — la hora de una
// entrega «En curso», con las fuentes de la app, a 360 dp y con la letra del
// sistema más grande (Android 12 llega a 130 % y Android 14 a 200 %). Nunca
// termina en «…» ni se parte, y la tarjeta no se desborda (#398).
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/data/repositories/entregas_repository_remote.dart';
import 'package:pier_reposteria/domain/models/entrega_model.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/repartidor/view_model/repartidor_view_model.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/entregas_tarjetas.dart';

import '../../fakes/entregas_json.dart';
import '../../fakes/fake_api_client.dart';
import '../../helpers/fuentes_reales.dart';

/// En efectivo y de $1,250: el pago y el total más anchos de las pruebas.
final EntregaRepartidor _entrega = EntregaRepartidor.fromJson({
  ...entregaJson(1, 2, total: 1250),
  'metodo_pago': 'efectivo',
  'horario_entrega': '2026-10-10T17:00:00.000Z', // 11:00 AM en México
});

/// «11:00 AM», con espacio normal o que no se parte.
final RegExp _hora = RegExp('11:00[  ]AM');

/// La tarjeta a 360 dp: la lista deja 16 por lado.
const double _ancho = 328;

void main() {
  setUpAll(cargarFuentesReales);

  for (final escala in [1.0, 1.15, 1.3, 1.5, 2.0]) {
    testWidgets('con la letra al ${(escala * 100).round()} %, la hora no se '
        'corta ni se parte', (tester) async {
      final vm = RepartidorViewModel(
          repo: EntregasRepositoryRemote(api: FakeApiClient()));
      addTearDown(vm.dispose);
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
                  width: _ancho,
                  child: EntregaCard(entrega: _entrega, viewModel: vm),
                ),
              ),
            ],
          ),
        ),
      ));

      final p =
          tester.renderObject<RenderParagraph>(find.textContaining(_hora));
      expect(p.didExceedMaxLines, isFalse, reason: 'termina en «…»');
      final hora = _hora.firstMatch(p.text.toPlainText())!;
      final renglones = {
        for (final caja in p.getBoxesForSelection(TextSelection(
          baseOffset: hora.start,
          extentOffset: hora.end,
        )))
          caja.top.round(),
      };
      expect(renglones, hasLength(1), reason: 'la hora se parte');
    });
  }
}
