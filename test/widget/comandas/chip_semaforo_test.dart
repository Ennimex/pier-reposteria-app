// test/widget/comandas/chip_semaforo_test.dart — la urgencia de una comanda
// con los colores de la web (ESTILO_SEMAFORO en src/comandas/utilidades.ts):
// fondo claro, texto oscuro con 4.5:1 o más y un punto, así no depende solo
// del color; tampoco cambia con la temporada ni con el color del rol (#397).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/domain/models/comanda.dart';
import 'package:pier_reposteria/ui/comandas/widgets/agenda_comandas_partes.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';

void main() {
  group('Semaforo', () {
    for (final s in Semaforo.values) {
      test('${s.etiqueta}: el texto da 4.5:1 o más sobre su fondo', () {
        expect(contraste(s.texto, s.fondo),
            greaterThanOrEqualTo(contrasteMinimoTexto));
      });
    }

    test('los colores de la web', () {
      expect(
        [
          for (final s in Semaforo.values)
            [s.etiqueta, s.fondo, s.texto, s.franja],
        ],
        [
          ['Vencida', const Color(0xFF1C1917), Colors.white,
              const Color(0xFF1C1917)],
          ['Urgente', const Color(0xFFFEE2E2), const Color(0xFFB91C1C),
              const Color(0xFFEF4444)],
          ['Muy pronto', const Color(0xFFFFEDD5), const Color(0xFFC2410C),
              const Color(0xFFF97316)],
          ['Esta semana', const Color(0xFFFEF3C7), const Color(0xFF92400E),
              const Color(0xFFFBBF24)],
          ['Con tiempo', const Color(0xFFEBEFE1), const Color(0xFF556332),
              const Color(0xFF889E52)],
        ],
      );
    });
  });

  testWidgets('ChipSemaforo: etiqueta y punto en el color del texto, sobre '
      'su fondo', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: Center(child: ChipSemaforo(Semaforo.naranja))),
    ));

    final texto = tester.widget<Text>(find.text('Muy pronto'));
    expect(texto.style!.color, Semaforo.naranja.texto);
    final punto = tester.widget<Container>(
        find.byKey(const ValueKey('punto-semaforo')));
    expect((punto.decoration! as BoxDecoration).color, Semaforo.naranja.texto);
    final chip = tester.widget<Container>(find
        .ancestor(of: find.text('Muy pronto'), matching: find.byType(Container))
        .last);
    expect((chip.decoration! as BoxDecoration).color, Semaforo.naranja.fondo);
  });
}
