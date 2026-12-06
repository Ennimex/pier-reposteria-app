// test/unitarias/carrito_checkout/temperatura_test.dart — bebidas frías o
// calientes (#395): la temperatura en el dominio, el precio de lista igual
// que precioDeLista del backend (utils/temperaturaProducto.js), las
// etiquetas y los campos nuevos de Product y DetalleProducto.
import 'package:flutter_test/flutter_test.dart';
import 'package:pier_reposteria/domain/models/detalle_producto.dart';
import 'package:pier_reposteria/domain/models/product_model.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';

void main() {
  group('temperaturaDeApi', () {
    test('lee caliente y fría', () {
      expect(temperaturaDeApi('caliente'), Temperatura.caliente);
      expect(temperaturaDeApi('fria'), Temperatura.fria);
    });

    test('sin_elegir, null u otro texto no son una temperatura', () {
      expect(temperaturaDeApi('sin_elegir'), isNull);
      expect(temperaturaDeApi(null), isNull);
      expect(temperaturaDeApi('tibia'), isNull);
    });

    test('el name de cada valor es el que manda la API', () {
      expect(Temperatura.caliente.name, 'caliente');
      expect(Temperatura.fria.name, 'fria');
    });
  });

  group('precioDeLista, como el backend', () {
    test('fría chica con precio frío: el frío', () {
      expect(
          precioDeLista(
              chico: 50,
              esGrande: false,
              opcionTemperatura: true,
              frioChico: 55,
              temperatura: Temperatura.fria),
          55);
    });

    test('fría grande sin precio frío grande: el grande de la caliente', () {
      expect(
          precioDeLista(
              chico: 50,
              grande: 80,
              esGrande: true,
              opcionTemperatura: true,
              frioChico: 55,
              temperatura: Temperatura.fria),
          80);
    });

    test('fría grande con precio frío grande: ese', () {
      expect(
          precioDeLista(
              chico: 50,
              grande: 80,
              esGrande: true,
              opcionTemperatura: true,
              frioChico: 55,
              frioGrande: 90,
              temperatura: Temperatura.fria),
          90);
    });

    test('fría en un producto sin la opción: el de siempre', () {
      expect(
          precioDeLista(
              chico: 50,
              esGrande: false,
              opcionTemperatura: false,
              frioChico: 55,
              temperatura: Temperatura.fria),
          50);
    });

    test('caliente: el de siempre aunque haya precio frío', () {
      expect(
          precioDeLista(
              chico: 50,
              esGrande: false,
              opcionTemperatura: true,
              frioChico: 55,
              temperatura: Temperatura.caliente),
          50);
    });

    test('grande sin precio grande: el chico', () {
      expect(
          precioDeLista(chico: 50, esGrande: true, opcionTemperatura: false),
          50);
    });
  });

  group('etiquetaTemperatura', () {
    test('caliente y fría', () {
      expect(etiquetaTemperatura(Temperatura.caliente, sinElegir: false),
          'Caliente');
      expect(etiquetaTemperatura(Temperatura.fria, sinElegir: false), 'Fría');
    });

    test('sin elegir: una para el cliente y otra para el personal', () {
      expect(etiquetaTemperatura(null, sinElegir: true),
          'Fría o caliente: sin elegir');
      expect(etiquetaTemperatura(null, sinElegir: true, paraPersonal: true),
          'Fría o caliente: pregunta al cliente');
    });

    test('un producto sin la opción no lleva etiqueta', () {
      expect(etiquetaTemperatura(null, sinElegir: false), isNull);
    });
  });

  group('Product.fromJson', () {
    test('una respuesta sin los campos nuevos no tiene la opción', () {
      final p = Product.fromJson(
          const {'id': 7, 'nombre': 'Moka', 'precio_chico': '60.00'});

      expect(p.opcionTemperatura, isFalse);
      expect(p.precioFrioChico, isNull);
      expect(p.precioFrioGrande, isNull);
    });

    test('lee la opción y el precio frío', () {
      final p = Product.fromJson(const {
        'id': 7,
        'nombre': 'Moka',
        'precio_chico': '60.00',
        'opcion_temperatura': true,
        'precio_frio_chico': '65.00',
      });

      expect(p.opcionTemperatura, isTrue);
      expect(p.precioFrioChico, 65);
      expect(p.precioFrioGrande, isNull);
    });

    test('opcion_temperatura distinta de true no cuenta', () {
      final p = Product.fromJson(const {
        'id': 7,
        'nombre': 'Moka',
        'precio_chico': '60.00',
        'opcion_temperatura': 'true',
      });

      expect(p.opcionTemperatura, isFalse);
    });
  });

  group('DetalleProducto.fromJson', () {
    test('lee la opción y los precios fríos del producto', () {
      final d = DetalleProducto.fromJson(const {
        'producto': {
          'opcion_temperatura': true,
          'precio_frio_chico': '65.00',
          'precio_frio_grande': null,
        },
      });

      expect(d.opcionTemperatura, isTrue);
      expect(d.precioFrioChico, 65);
      expect(d.precioFrioGrande, isNull);
    });

    test('sin los campos no tiene la opción', () {
      final d = DetalleProducto.fromJson(const {'producto': <String, dynamic>{}});

      expect(d.opcionTemperatura, isFalse);
      expect(d.precioFrioChico, isNull);
    });
  });
}
