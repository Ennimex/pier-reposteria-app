// test/widget/orders/renglon_producto_temperatura_test.dart — el renglón
// del detalle de un pedido dice la temperatura de las bebidas (#395).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/domain/models/order_model.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/orders/widgets/detalle_pedido_partes.dart';

import '../../helpers/pump_app.dart';

Future<void> _montar(WidgetTester tester, OrderItem item) => tester.pumpApp(
      Scaffold(body: RenglonProducto(item: item)),
    );

OrderItem _moka({Temperatura? temperatura, bool sinElegir = false}) =>
    OrderItem(
      nombre: 'Moka',
      cantidad: 1,
      tamano: 'chico',
      precioUnitario: 60,
      subtotal: 60,
      temperatura: temperatura,
      temperaturaSinElegir: sinElegir,
    );

void main() {
  group('RenglonProducto (#395)', () {
    testWidgets('una bebida fría lo dice junto al tamaño', (tester) async {
      await _montar(tester, _moka(temperatura: Temperatura.fria));

      expect(find.textContaining('· chico · Fría'), findsOneWidget);
    });

    testWidgets('una bebida que llegó sin elegir se marca', (tester) async {
      await _montar(tester, _moka(sinElegir: true));

      expect(find.textContaining('· Fría o caliente: sin elegir'),
          findsOneWidget);
    });

    testWidgets('un producto sin la opción no cambia', (tester) async {
      await _montar(tester, _moka());

      expect(find.textContaining('Fría'), findsNothing);
      expect(find.textContaining('Caliente'), findsNothing);
    });
  });
}
