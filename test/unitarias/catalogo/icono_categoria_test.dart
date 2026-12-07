// test/unitarias/catalogo/icono_categoria_test.dart — el ícono de cada
// categoría sale de su nombre, sin importar mayúsculas ni acentos: las que
// manda hoy el servidor tienen el suyo, las de respaldo de la app conservan
// el que tenían y las que no se reconocen llevan el genérico.
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/ui/core/ui/icono_categoria.dart';
import 'package:pier_reposteria/ui/favorites/view_model/favorites_view_model.dart';
import 'package:pier_reposteria/ui/home/view_model/home_view_model.dart';
import 'package:pier_reposteria/ui/products/view_model/products_view_model.dart';

void main() {
  group('iconoDeCategoria', () {
    test('las que manda hoy el servidor tienen cada una su ícono', () {
      const esperados = {
        'Repostería': LucideIcons.cake,
        'Porciones individuales': LucideIcons.cakeSlice,
        'Galletas y panadería': LucideIcons.cookie,
        'Cafetería': LucideIcons.coffee,
        'Productos de temporada': LucideIcons.calendarHeart,
      };
      for (final MapEntry(key: nombre, value: icono) in esperados.entries) {
        expect(iconoDeCategoria(nombre), icono, reason: nombre);
      }
    });

    test('no importan las mayúsculas, los acentos ni los espacios', () {
      expect(iconoDeCategoria('REPOSTERÍA'), LucideIcons.cake);
      expect(iconoDeCategoria('reposteria'), LucideIcons.cake);
      expect(iconoDeCategoria('Cafeteria'), LucideIcons.coffee);
      expect(iconoDeCategoria('PORCIÓN INDIVIDUAL'), LucideIcons.cakeSlice);
      expect(iconoDeCategoria('  galletas  y  PANADERÍA '), LucideIcons.cookie);
    });

    test('las de respaldo de la app conservan su ícono', () {
      final respaldo = {
        ...HomeViewModel.categoriasDeRespaldo,
        ...ProductsViewModel.categoriasDeRespaldo,
        ...FavoritesViewModel.categoriasDeRespaldo,
      };
      expect({for (final nombre in respaldo) nombre: iconoDeCategoria(nombre)},
          {
            ProductsViewModel.todas: LucideIcons.layoutGrid,
            'Pasteles': LucideIcons.cake,
            'Roscas': LucideIcons.donut,
            'Pays': LucideIcons.chartPie,
            'Postres': LucideIcons.cookie,
            'Cafetería': LucideIcons.coffee,
          });
      expect(iconoDeCategoria('Bebidas'), LucideIcons.cupSoda);
      expect(iconoDeCategoria('Panes'), LucideIcons.croissant);
    });

    test('«Todos» es solo el chip del catálogo, no una palabra del nombre', () {
      expect(iconoDeCategoria(ProductsViewModel.todas), LucideIcons.layoutGrid);
      for (final nombre in [
        'Todos Santos',
        'Especial de Todos Santos',
        'Para todos',
      ]) {
        expect(iconoDeCategoria(nombre), iconoGenericoDeCategoria,
            reason: '«$nombre»');
      }
    });

    test('las que no reconoce llevan el genérico', () {
      for (final nombre in ['Promociones', 'Especiales', 'Otros', '']) {
        expect(iconoDeCategoria(nombre), iconoGenericoDeCategoria,
            reason: '«$nombre»');
      }
    });
  });
}
