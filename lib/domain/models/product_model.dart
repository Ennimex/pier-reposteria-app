import 'dart:convert';
import 'package:pier_reposteria/utils/logger.dart';
// lib/data/models/product_model.dart
class Product {
  final String id;
  final String nombre;
  final String descripcion;
  final double precio;
  final double? precioGrande;
  final String categoria;
  final String imagenUrl;
  final List<String> imagenes;
  final List<String> ingredientes;
  final String? sabor;
  final String? tamano;
  final String? tipo;
  final bool popular;
  final bool esNuevo;
  // null = el endpoint no devolvio stock_online (p.ej. relacionados,
  // pide-de-nuevo) -> se asume disponible. 0 = agotado (regla del backend).
  final int? stockOnline;
  final bool disponible;
  final double rating;
  final int totalResenas;

  /// Bebida que se sirve fría o caliente y el cliente elige (#395). Solo
  /// la traen el catálogo y el detalle; en otras respuestas queda en false.
  final bool opcionTemperatura;

  /// Precio de la fría si es distinto; null = cuesta lo mismo que la
  /// caliente.
  final double? precioFrioChico;
  final double? precioFrioGrande;

  Product({
    required this.id,
    required this.nombre,
    required this.descripcion,
    required this.precio,
    this.precioGrande,
    required this.categoria,
    required this.imagenUrl,
    this.imagenes = const [],
    this.ingredientes = const [],
    this.sabor,
    this.tamano,
    this.tipo,
    this.popular = false,
    this.esNuevo = false,
    this.stockOnline,
    this.disponible = true,
    this.rating = 0.0,
    this.totalResenas = 0,
    this.opcionTemperatura = false,
    this.precioFrioChico,
    this.precioFrioGrande,
  });

  // Método estático — Dart no permite funciones locales tipadas dentro de factories
  static List<String> _parseList(dynamic val) {
    if (val == null) return const [];
    if (val is List) {
      return val.map((e) {
        // Si el elemento es un objeto {url, public_id} extraer url
        if (e is Map) return (e['url'] ?? '').toString();
        return e.toString();
      }).where((s) => s.isNotEmpty).toList();
    }
    // Backend devuelve JSON string desde PostgreSQL
    if (val is String && val.trim().startsWith('[')) {
      try {
        final decoded = jsonDecode(val);
        if (decoded is List) {
          return decoded.map((e) {
            if (e is Map) return (e['url'] ?? '').toString();
            return e.toString();
          }).where((s) => s.isNotEmpty).toList();
        }
      } catch (e) {
        PierLog.error('Error parseando imagen JSON: $e');
      }
    }
    return const [];
  }

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id']?.toString() ?? '',
      nombre: json['nombre'] ?? '',
      descripcion: json['descripcion'] ?? '',
      precio: double.tryParse(json['precio_chico']?.toString() ?? '0') ?? 0.0,
      precioGrande: json['precio_grande'] != null
          ? double.tryParse(json['precio_grande'].toString())
          : null,
      categoria: json['categoria'] ?? '',
      imagenUrl: json['imagen_url'] ?? '',
      imagenes: Product._parseList(json['imagenes']),
      ingredientes: Product._parseList(json['ingredientes']),
      sabor: json['sabor'],
      tamano: json['tamano'],
      tipo: json['tipo'],
      popular: json['popular'] == true || json['popular'] == 1,
      esNuevo: json['es_nuevo'] == true || json['es_nuevo'] == 1,
      stockOnline: json['stock_online'] != null
          ? int.tryParse(json['stock_online'].toString())
          : null,
      disponible: json['activo'] == true || json['activo'] == 1,
      rating: double.tryParse(json['rating']?.toString() ?? '0') ?? 0.0,
      totalResenas: int.tryParse(json['reviews']?.toString() ?? '0') ?? 0,
      opcionTemperatura: json['opcion_temperatura'] == true,
      precioFrioChico: double.tryParse('${json['precio_frio_chico']}'),
      precioFrioGrande: double.tryParse('${json['precio_frio_grande']}'),
    );
  }

  /// El producto con las mismas llaves que lee [Product.fromJson] (las del
  /// backend), para guardarlo en el teléfono (#265):
  /// `Product.fromJson(p.toJson())` reproduce todos sus campos.
  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'descripcion': descripcion,
        'precio_chico': precio,
        'precio_grande': precioGrande,
        'categoria': categoria,
        'imagen_url': imagenUrl,
        'imagenes': imagenes,
        'ingredientes': ingredientes,
        'sabor': sabor,
        'tamano': tamano,
        'tipo': tipo,
        'popular': popular,
        'es_nuevo': esNuevo,
        'stock_online': stockOnline,
        'activo': disponible,
        'rating': rating,
        'reviews': totalResenas,
        'opcion_temperatura': opcionTemperatura,
        'precio_frio_chico': precioFrioChico,
        'precio_frio_grande': precioFrioGrande,
      };

  /// stock_online = 0 significa agotado (el backend rechaza agregarlo al
  /// carrito). null = desconocido, se trata como disponible.
  bool get agotado => stockOnline == 0;

  // Getters de compatibilidad con código existente
  String get name => nombre;
  String get description => descripcion;
  double get price => precio;
  String get imageUrl => imagenUrl;
}
