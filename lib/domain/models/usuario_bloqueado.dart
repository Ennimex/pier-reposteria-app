// lib/domain/models/usuario_bloqueado.dart
//
// Un cliente que la cuenta con sesión bloqueó en este celular (#407): ya no
// se ven sus reseñas. Se guarda el nombre como se veía al bloquearlo («Ana
// G.»), para mostrarlo en «Usuarios bloqueados» sin pedir nada al servidor.

class UsuarioBloqueado {
  const UsuarioBloqueado({
    required this.id,
    required this.nombre,
    required this.desde,
  });

  /// null si el dato guardado no sirve (sin id).
  static UsuarioBloqueado? fromJson(Map<String, dynamic> json) {
    final id = json['id']?.toString().trim() ?? '';
    if (id.isEmpty) return null;
    return UsuarioBloqueado(
      id: id,
      nombre: json['nombre']?.toString() ?? '',
      desde:
          DateTime.tryParse(json['desde']?.toString() ?? '')?.toLocal() ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  /// El id del usuario en el backend (`usuario_id` de la reseña).
  final String id;

  /// Como se veía al bloquearlo; puede venir vacío.
  final String nombre;

  /// Cuándo se bloqueó.
  final DateTime desde;

  /// El nombre para mostrar; «Usuario sin nombre» si no había.
  String get nombreVisible =>
      nombre.trim().isEmpty ? 'Usuario sin nombre' : nombre.trim();

  Map<String, dynamic> toJson() => {
    'id': id,
    'nombre': nombre,
    'desde': desde.toUtc().toIso8601String(),
  };
}
