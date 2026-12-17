// test/widget/products/catalogo_contraste_test.dart — el contraste de los
// textos de las tarjetas del catálogo (cuadrícula y lista) con cada paleta
// de temporada (#400): el precio normal y el de descuento, la categoría, las
// insignias («Popular», «-15%», «Temporada», «Flash», la destacada, «Nuevo» y
// «Agotado») y «Avísame». Todo texto normal pide 4.5:1 y el grande, 3:1.
//
// Los rellenos de las paletas (el dorado de «Popular», el de «Avísame») no
// cambian: son espejo de la web. Lo que se ajusta es el color del texto.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/config/api_constants.dart';
import 'package:pier_reposteria/config/dependencies.dart';
import 'package:pier_reposteria/ui/core/state/product_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';
import 'package:pier_reposteria/ui/products/widgets/producto_catalogo_card.dart';
import 'package:pier_reposteria/ui/products/widgets/products_screen.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_api_client.dart';
import '../../helpers/catalogo.dart';
import '../../helpers/contraste_pantalla.dart';
import '../../helpers/fuentes_reales.dart';

/// Un producto por caso. Las fotos no cargan en pruebas: se ve el fondo de
/// respaldo, y las insignias van sobre su propio relleno.
List<Map<String, dynamic>> _productos() => [
  _producto(1, 'Chocoflan'),
  _producto(2, 'Pay de queso', popular: true),
  _producto(3, 'Cheesecake'),
  _producto(4, 'Rosca de reyes'),
  _producto(5, 'Brownie'),
  _producto(6, 'Galletas'),
  _producto(7, 'Concha'),
  _producto(8, 'Pastel de zanahoria', agotado: true),
];

Map<String, dynamic> _producto(
  int id,
  String nombre, {
  bool popular = false,
  bool agotado = false,
}) => {
  'id': id,
  'nombre': nombre,
  'descripcion': 'Pastel artesanal',
  'precio_chico': 300,
  'categoria': 'Pasteles',
  'imagen_url': '',
  'activo': true,
  'rating': 4.5,
  'popular': popular,
  if (agotado) 'stock_online': 0,
};

Map<String, dynamic> _promo(int producto, String tipo, {String? destacado}) => {
  'producto_id': producto,
  'tipo': tipo,
  'descuento_porcentaje': 15,
  'badge_destacado': ?destacado,
};

/// El backend falso, con [tema] elegido en el panel: sin esto TemaProvider
/// aplicaría el de la fecha y todas las pruebas medirían el mismo.
FakeApiClient _api(TemaPier tema) => FakeApiClient(
  respuestas: {
    ApiConstants.configuracionSeccion('personalizacion'): {
      'success': true,
      'config': {'modo_auto': false, 'tema_activo': tema.id},
    },
    ApiConstants.productos: productosQueCoinciden(_productos()),
    ApiConstants.promocionesActivas: {
      'success': true,
      'promociones': [
        _promo(3, 'porcentaje'),
        _promo(4, 'temporada'),
        _promo(5, 'relampago'),
        _promo(6, 'destacado', destacado: 'Del chef'),
        _promo(7, 'nuevo'),
      ],
    },
  },
);

/// Las tarjetas en sus celdas de un celular de 360 de ancho.
Widget _tarjetas({required bool cuadricula}) => Builder(
  builder: (context) {
    final promociones = context.watch<ProductProvider>();
    final ancho = cuadricula ? (360 - 2 * 16 - 12) / 2 : 360 - 2 * 16.0;
    final alto =
        ancho /
        ProductoCatalogoCard.proporcionDeLaCelda(
          enCuadricula: cuadricula,
          letra: MediaQuery.textScalerOf(context),
        );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        for (final p in promociones.productos)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                width: ancho,
                height: alto,
                child: ProductoCatalogoCard(
                  producto: p,
                  promociones: promociones,
                  enCuadricula: cuadricula,
                  esFavorito: false,
                  onTap: () {},
                  onToggleFavorito: () {},
                  onAgregar: (_) {},
                ),
              ),
            ),
          ),
      ],
    );
  },
);

void main() {
  setUpAll(cargarFuentesReales);
  tearDown(() => AppColors.aplicarPaleta(temaNormal.colores));

  for (final tema in [temaNormal, ...catalogoTemas]) {
    for (final cuadricula in [true, false]) {
      final modo = cuadricula ? 'cuadrícula' : 'lista';
      testWidgets('${tema.nombre}, en $modo: cada texto da su contraste', (
        tester,
      ) async {
        tester.view
          ..physicalSize = const Size(360, 4000)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        SharedPreferences.setMockInitialValues({});
        AppColors.aplicarPaleta(tema.colores);
        final api = _api(tema);
        await tester.pumpWidget(
          MultiProvider(
            providers: dependencias(api),
            child: appConTema(
              Scaffold(body: _tarjetas(cuadricula: cuadricula)),
            ),
          ),
        );
        unawaited(
          tester
              .element(find.byType(Scaffold))
              .read<ProductProvider>()
              .cargarProductos(),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ProductoCatalogoCard), findsNWidgets(8));
        expect(
          AppColors.pierVerde,
          tema.colores.verde,
          reason: 'la paleta que se mide es la de ${tema.nombre}',
        );
        final malos = textosConPocoContraste(tester);
        expect(malos, isEmpty, reason: malos.join('\n'));
      });
    }

    testWidgets('${tema.nombre}: la pantalla y la hoja «Ordenar por»', (
      tester,
    ) async {
      tester.view
        ..physicalSize = const Size(360, 1600)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        MultiProvider(
          providers: dependencias(_api(tema)),
          child: appConTema(const ProductsScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        AppColors.pierVerde,
        tema.colores.verde,
        reason: 'la paleta que se mide es la de ${tema.nombre}',
      );
      // «Cuadrícula» en su píldora, el buscador, las categorías y las
      // tarjetas
      final enPantalla = textosConPocoContraste(tester);
      expect(enPantalla, isEmpty, reason: enPantalla.join('\n'));

      await tester.tap(find.byTooltip('Ordenar'));
      await tester.pumpAndSettle();
      expect(find.text('Ordenar por'), findsOneWidget);
      // La opción elegida, en verde sobre su tinte
      final enLaHoja = textosConPocoContraste(tester);
      expect(enLaHoja, isEmpty, reason: enLaHoja.join('\n'));
    });
  }
}
