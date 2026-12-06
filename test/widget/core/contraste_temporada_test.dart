// test/widget/core/contraste_temporada_test.dart — con Primavera y Verano
// (verdes de 3.30:1 y 3.74:1 con blanco), las barras y los botones rellenos
// usan el verdeOscuro del tema; la paleta sigue siendo la de la web (#397).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/domain/models/info_nosotros.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/promociones_inicio.dart';
import 'package:pier_reposteria/ui/core/state/product_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/app_theme.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/home/widgets/home_promociones.dart';
import 'package:pier_reposteria/ui/products/widgets/producto_catalogo_card.dart';
import 'package:pier_reposteria/ui/products/widgets/products_screen.dart';
import 'package:pier_reposteria/ui/public/widgets/about_us_partes.dart';
import 'package:provider/provider.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/pump_app.dart';

final PaletaPier _primavera = temaPorId('primavera')!.colores;
final PaletaPier _navidad = temaPorId('navidad')!.colores;

/// El texto blanco [texto] (las insignias del Inicio repiten la palabra en
/// otro color).
Finder _blanco(String texto) => find.byWidgetPredicate(
    (w) => w is Text && w.data == texto && w.style?.color == Colors.white);

/// Monta lo que arma [hijo] con Primavera, como la elige Dirección en el
/// panel, y devuelve el relleno del Container más cercano a [texto].
Future<Color?> _rellenoBajo(
    WidgetTester tester, Finder texto, Widget Function() hijo) async {
  final api = FakeApiClient()
    ..responder(ApiConstants.configuracionSeccion('personalizacion'), {
      'success': true,
      'config': {'modo_auto': false, 'tema_activo': 'primavera'},
    });
  await tester.pumpApp(
    Builder(
      builder: (context) {
        // Como las pantallas: se repinta cuando cambia la paleta.
        context.watch<TemaProvider>();
        return Scaffold(body: SingleChildScrollView(child: hijo()));
      },
    ),
    api: api,
  );
  await tester.pump(const Duration(seconds: 1));
  final caja = tester.widget<Container>(
      find.ancestor(of: texto, matching: find.byType(Container)).first);
  return (caja.decoration! as BoxDecoration).color;
}

Color? _fondo(ButtonStyle? estilo) => estilo?.backgroundColor?.resolve({});

void main() {
  tearDown(() => AppColors.aplicarPaleta(temaNormal.colores));

  group('tema de la app', () {
    test('con Primavera, la barra y los botones rellenos van en verdeOscuro',
        () {
      AppColors.aplicarPaleta(_primavera);
      final tema = AppTheme.lightTheme;

      expect(tema.appBarTheme.backgroundColor, _primavera.verdeOscuro);
      expect(_fondo(tema.elevatedButtonTheme.style), _primavera.verdeOscuro);
      expect(_fondo(tema.filledButtonTheme.style), _primavera.verdeOscuro);
      // El verde de la paleta no cambia (texto, íconos, tintes).
      expect(tema.colorScheme.primary, _primavera.verde);
    });

    test('con Navidad, cuyo verde ya pasa, todo sigue en su verde', () {
      AppColors.aplicarPaleta(_navidad);
      final tema = AppTheme.lightTheme;

      expect(tema.appBarTheme.backgroundColor, _navidad.verde);
      expect(_fondo(tema.elevatedButtonTheme.style), _navidad.verde);
      expect(_fondo(tema.filledButtonTheme.style), _navidad.verde);
    });
  });

  testWidgets('la categoría elegida del catálogo, con Primavera, va en su '
      'verdeOscuro (#397)', (tester) async {
    // Como products_screen_test: ancha, para la fuente de pruebas.
    tester.view
      ..physicalSize = const Size(1080, 4000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final api = FakeApiClient(respuestas: {
      ApiConstants.productos: {'success': true, 'productos': <Object>[]},
      ApiConstants.categorias: {
        'success': true,
        'categorias': [
          {'id': 1, 'nombre': 'Pasteles'},
        ],
      },
      ApiConstants.promocionesActivas: {
        'success': true,
        'promociones': <Object>[],
      },
      ApiConstants.configuracionSeccion('personalizacion'): {
        'success': true,
        'config': {'modo_auto': false, 'tema_activo': 'primavera'},
      },
    });
    await tester.pumpApp(const ProductsScreen(), api: api);
    await tester.pumpAndSettle();

    final pildora = tester.widget<AnimatedContainer>(find
        .ancestor(
            of: find.text('Todos'), matching: find.byType(AnimatedContainer))
        .first);
    expect((pildora.decoration! as BoxDecoration).color, _primavera.verdeOscuro);
  });

  testWidgets('el «+» de una tarjeta del catálogo, con Primavera, va en su '
      'verdeOscuro', (tester) async {
    // Dirección eligió Primavera en el panel.
    final api = FakeApiClient()
      ..responder(ApiConstants.configuracionSeccion('personalizacion'), {
        'success': true,
        'config': {'modo_auto': false, 'tema_activo': 'primavera'},
      });
    final producto = Product.fromJson({
      'id': 7,
      'nombre': 'Chocoflan',
      'precio_chico': 350,
      'categoria': 'Pasteles',
      'imagen_url': '',
      'activo': true,
    });
    await tester.pumpApp(
      Builder(
        builder: (context) {
          // Como las pantallas: se repinta cuando cambia la paleta.
          context.watch<TemaProvider>();
          return Scaffold(
            body: Center(
              child: SizedBox(
                width: 170,
                height: 300,
                child: ProductoCatalogoCard(
                  producto: producto,
                  promociones: context.read<ProductProvider>(),
                  enCuadricula: true,
                  esFavorito: false,
                  onTap: () {},
                  onToggleFavorito: () {},
                  onAgregar: (_) {},
                ),
              ),
            ),
          );
        },
      ),
      api: api,
    );
    await tester.pump(const Duration(milliseconds: 500));

    final boton = tester.widget<AnimatedContainer>(find.ancestor(
      of: find.byIcon(LucideIcons.plus),
      matching: find.byType(AnimatedContainer),
    ));
    expect((boton.decoration! as BoxDecoration).color, _primavera.verdeOscuro);
  });

  // El verde les llega por una variable o un parámetro, no escrito en el
  // relleno, y el barrido no los vio.
  group('rellenos verdes con texto blanco, con Primavera', () {
    testWidgets('la insignia «Temporada» de las ofertas del Inicio',
        (tester) async {
      final relleno = await _rellenoBajo(
        tester,
        _blanco('Temporada'),
        () => HomeOfertasTemporada(
          promociones: PromocionesInicio.fromLista([
            {
              'tipo': 'temporada',
              'producto_id': 1,
              'producto_nombre': 'Rosca',
              'precio_chico': 300,
              'descuento_porcentaje': 10,
              'nombre_temporada': 'Temporada de rosca',
            },
          ]),
        ),
      );

      expect(relleno, _primavera.verdeOscuro);
    });

    testWidgets('el año de «Nuestro Recorrido»', (tester) async {
      // Como en la pantalla, las etapas llegan de la configuración.
      final etapas = [
        for (final anio in ['2015'])
          EtapaRecorrido(anio: anio, titulo: 'El primer horno'),
      ];
      final relleno = await _rellenoBajo(
        tester,
        _blanco('2015'),
        () => SeccionRecorrido(etapas: etapas),
      );

      expect(relleno, _primavera.verdeOscuro);
    });
  });
}
