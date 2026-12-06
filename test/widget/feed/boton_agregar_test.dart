// test/widget/feed/boton_agregar_test.dart — el «Agregar» de Novedades
// también espera el alta del carrito de ese producto (#395): si el mismo
// producto está en dos tarjetas y una ya lo está agregando, la otra muestra
// la carga y no acepta el toque.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/feed/widgets/feed_sliver.dart';
import 'package:provider/provider.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

void main() {
  testWidgets('mientras el carrito agrega ese producto, espera (#395)',
      (tester) async {
    final api = FakeApiClient(respuestas: {
      ApiConstants.carrito: {
        'success': true,
        'carrito': {'items': <Object>[]},
      },
    })
      ..demorar(ApiConstants.carrito, const Duration(seconds: 2));
    var toques = 0;
    await tester.pumpApp(
      Scaffold(
        body: BotonAgregar(
          productoId: '61',
          alTocar: () async => toques++,
        ),
      ),
      api: api,
    );
    final cart = tester.element(find.byType(BotonAgregar)).read<CartProvider>();

    unawaited(cart.addItem(Product(
      id: '61',
      nombre: 'Moka',
      descripcion: '',
      precio: 60,
      categoria: 'Cafetería',
      imagenUrl: '',
    )));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    expect(toques, 0);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Agregar'), findsOneWidget);
  });
}
