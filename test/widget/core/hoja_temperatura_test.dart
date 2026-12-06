// test/widget/core/hoja_temperatura_test.dart — «¿Caliente o fría?» (#395):
// la hoja (dos botones de al menos 48 dp, precios solo si difieren, un
// solo resultado aunque se toque dos veces) y agregarConTemperatura (un solo
// reintento, cerrar no agrega, agotado no abre la hoja, precio con su propia
// promoción, aviso si el alta tarda). Sin red: el alta es una función falsa.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/ui/hoja_temperatura.dart';

import '../../helpers/movimiento.dart';
import '../../helpers/pump_app.dart';

const String _pide = '¿Caliente o fría? Elige cómo quieres "Moka"';

EligeTemperaturaException _eligeTemperatura({double fria = 55}) =>
    EligeTemperaturaException(_pide, opciones: [
      const OpcionTemperatura(Temperatura.caliente, 50),
      OpcionTemperatura(Temperatura.fria, fria),
    ]);

/// Alta falsa: cada llamada toma la siguiente respuesta de [guion] (un
/// String?, una excepción para lanzar o un Future) y anota la temperatura.
class _AltaFalsa {
  _AltaFalsa(this.guion);

  final List<Object?> guion;
  final List<Temperatura?> pedidas = [];

  Future<String?> call(Temperatura? temperatura) async {
    pedidas.add(temperatura);
    final paso = guion.removeAt(0);
    if (paso is Exception) throw paso;
    if (paso is Future<String?>) return paso;
    return paso as String?;
  }
}

/// Pantalla con un botón que agrega con [agregarConTemperatura] y guarda lo
/// que devolvió en [resultados].
Future<void> _montar(
  WidgetTester tester,
  _AltaFalsa alta, {
  required List<String?> resultados,
  double Function(double)? conPromocion,
}) =>
    tester.pumpApp(
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async {
                resultados.add(await agregarConTemperatura(
                  context,
                  nombre: 'Moka',
                  agregar: alta.call,
                  conPromocion: conPromocion,
                ));
              },
              child: const Text('Agregar'),
            ),
          ),
        ),
      ),
    );

/// Pantalla con un botón que abre solo la hoja y guarda lo elegido.
Future<void> _montarHoja(
  WidgetTester tester,
  List<Temperatura?> elegidas, {
  double fria = 55,
}) =>
    tester.pumpApp(
      Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async {
                elegidas.add(await mostrarHojaTemperatura(
                  context,
                  nombre: 'Moka',
                  opciones: [
                    const OpcionTemperatura(Temperatura.caliente, 50),
                    OpcionTemperatura(Temperatura.fria, fria),
                  ],
                ));
              },
              child: const Text('Abrir'),
            ),
          ),
        ),
      ),
    );

void main() {
  group('HojaTemperatura (#395)', () {
    testWidgets('dos botones de al menos 48 dp con su título', (tester) async {
      await _montarHoja(tester, []);
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.text('¿Caliente o fría?'), findsOneWidget);
      expect(find.text('Elige cómo quieres «Moka».'), findsOneWidget);
      for (final llave in ['temperatura-caliente', 'temperatura-fria']) {
        final tamano = tester.getSize(find.byKey(ValueKey<String>(llave)));
        expect(tamano.width, greaterThanOrEqualTo(48), reason: llave);
        expect(tamano.height, greaterThanOrEqualTo(48), reason: llave);
      }
    });

    testWidgets('con precios distintos los muestra y TalkBack los dice',
        (tester) async {
      await _montarHoja(tester, []);
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.text(r'$50'), findsOneWidget);
      expect(find.text(r'$55'), findsOneWidget);
      expect(find.bySemanticsLabel(r'Fría, $55'), findsOneWidget);
    });

    testWidgets('con el mismo precio no muestra ninguno', (tester) async {
      await _montarHoja(tester, [], fria: 50);
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      expect(find.textContaining(r'$'), findsNothing);
      expect(find.bySemanticsLabel('Fría'), findsOneWidget);
    });

    testWidgets('tocar «Fría» la cierra con fría', (tester) async {
      final elegidas = <Temperatura?>[];
      await _montarHoja(tester, elegidas);
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Fría'));
      await tester.pumpAndSettle();

      expect(elegidas, [Temperatura.fria]);
      expect(find.byType(HojaTemperatura), findsNothing);
    });

    testWidgets('con TalkBack, «Fría» se puede activar', (tester) async {
      final elegidas = <Temperatura?>[];
      await _montarHoja(tester, elegidas);
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      tester.semantics.tap(find.semantics.byLabel(RegExp('^Fría')));
      await tester.pumpAndSettle();

      expect(elegidas, [Temperatura.fria]);
    });

    testWidgets('con movimiento reducido aparece sin animación',
        (tester) async {
      await tester.pumpApp(
        Scaffold(
          body: ConMovimientoReducido(
            child: Builder(
              builder: (context) => TextButton(
                onPressed: () => mostrarHojaTemperatura(context,
                    nombre: 'Moka',
                    opciones: const [
                      OpcionTemperatura(Temperatura.caliente, 50),
                      OpcionTemperatura(Temperatura.fria, 55),
                    ]),
                child: const Text('Abrir'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abrir'));
      await tester.pump();

      final ruta = ModalRoute.of(tester.element(find.byType(HojaTemperatura)))!;
      expect(ruta.animation!.status, AnimationStatus.completed);
    });

    testWidgets('dos toques rápidos dan un solo resultado y no cierran la '
        'pantalla de abajo', (tester) async {
      final elegidas = <Temperatura?>[];
      await _montarHoja(tester, elegidas);
      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      // Dos activaciones en el mismo cuadro (dos toques que llegan juntos):
      // la segunda no debe cerrar también la pantalla de abajo.
      final fria = tester.widget<InkWell>(
          find.byKey(const ValueKey<String>('temperatura-fria')));
      fria.onTap!();
      fria.onTap!();
      await tester.pumpAndSettle();

      expect(elegidas, [Temperatura.fria]);
      expect(find.text('Abrir'), findsOneWidget);
    });
  });

  group('agregarConTemperatura (#395)', () {
    testWidgets('si el servidor acepta a la primera, no abre la hoja',
        (tester) async {
      final alta = _AltaFalsa([null]);
      final resultados = <String?>[];
      await _montar(tester, alta, resultados: resultados);

      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();

      expect(resultados, [null]);
      expect(alta.pedidas, [null]);
      expect(find.byType(HojaTemperatura), findsNothing);
    });

    testWidgets('si pide la temperatura, abre la hoja y reintenta con la '
        'elegida', (tester) async {
      final alta = _AltaFalsa([_eligeTemperatura(), null]);
      final resultados = <String?>[];
      await _montar(tester, alta, resultados: resultados);

      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fría'));
      await tester.pumpAndSettle();

      expect(alta.pedidas, [null, Temperatura.fria]);
      expect(resultados, [null]);
    });

    testWidgets('cerrar la hoja no agrega nada y no es un error',
        (tester) async {
      final alta = _AltaFalsa([_eligeTemperatura()]);
      final resultados = <String?>[];
      await _montar(tester, alta, resultados: resultados);

      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(alta.pedidas, [null]);
      expect(resultados, [altaCancelada]);
      expect(altaSilenciosa(resultados.single), isTrue);
    });

    testWidgets('sin ciclos: si vuelve a pedirla, da su mensaje y no abre '
        'otra hoja', (tester) async {
      final alta = _AltaFalsa([_eligeTemperatura(), _eligeTemperatura()]);
      final resultados = <String?>[];
      await _montar(tester, alta, resultados: resultados);

      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fría'));
      await tester.pumpAndSettle();

      expect(alta.pedidas, [null, Temperatura.fria]);
      expect(resultados, [_pide]);
      expect(find.byType(HojaTemperatura), findsNothing);
    });

    testWidgets('una bebida agotada da su mensaje y no abre la hoja',
        (tester) async {
      final alta = _AltaFalsa(['"Moka" está agotado']);
      final resultados = <String?>[];
      await _montar(tester, alta, resultados: resultados);

      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();

      expect(resultados, ['"Moka" está agotado']);
      expect(find.byType(HojaTemperatura), findsNothing);
    });

    testWidgets('cada precio lleva su propia promoción, redondeada como la '
        'API', (tester) async {
      final alta = _AltaFalsa([_eligeTemperatura()]);
      await _montar(tester, alta,
          resultados: [],
          // 10 % con Math.round a pesos: 50 → 45 y 55 → 49.5 → 50.
          conPromocion: (precio) => (precio * 0.9).roundToDouble());

      await tester.tap(find.text('Agregar'));
      await tester.pumpAndSettle();

      expect(find.text(r'$45'), findsOneWidget);
      expect(find.text(r'$50'), findsOneWidget);
    });

    testWidgets('si la pantalla se cierra mientras espera, no hay error ni '
        'hoja', (tester) async {
      final respuesta = Completer<String?>();
      final alta = _AltaFalsa([respuesta.future]);
      await _montar(tester, alta, resultados: []);

      await tester.tap(find.text('Agregar'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      respuesta.completeError(_eligeTemperatura());
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(HojaTemperatura), findsNothing);
    });

    testWidgets('si el alta tarda más de 8 s avisa que la conexión va lenta',
        (tester) async {
      final respuesta = Completer<String?>();
      final alta = _AltaFalsa([respuesta.future]);
      await _montar(tester, alta, resultados: []);

      await tester.tap(find.text('Agregar'));
      await tester.pump(const Duration(seconds: 7));
      expect(find.textContaining('La conexión está lenta'), findsNothing);

      await tester.pump(const Duration(seconds: 2));
      expect(
          find.text('La conexión está lenta: seguimos agregando «Moka» al '
              'carrito.'),
          findsOneWidget);

      // Al llegar la respuesta el aviso se quita: no tapa el mensaje real.
      respuesta.complete(null);
      await tester.pumpAndSettle();
      expect(find.textContaining('La conexión está lenta'), findsNothing);
    });

    testWidgets('si responde antes de 8 s no avisa', (tester) async {
      final respuesta = Completer<String?>();
      final alta = _AltaFalsa([respuesta.future]);
      await _montar(tester, alta, resultados: []);

      await tester.tap(find.text('Agregar'));
      await tester.pump(const Duration(seconds: 2));
      respuesta.complete(null);
      await tester.pump(const Duration(seconds: 10));

      expect(find.textContaining('La conexión está lenta'), findsNothing);
    });

    test('altaSilenciosa: la hoja cerrada y el alta en curso no se avisan',
        () {
      expect(altaSilenciosa(altaCancelada), isTrue);
      expect(altaSilenciosa(CartProvider.altaEnCurso), isTrue);
      expect(altaSilenciosa(null), isFalse);
      expect(altaSilenciosa('"Moka" está agotado'), isFalse);
    });
  });
}
