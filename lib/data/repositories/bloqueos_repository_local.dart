// lib/data/repositories/bloqueos_repository_local.dart
//
// BloqueosRepository en SharedPreferences: una lista JSON por cuenta, en la
// llave `pierreposteria_bloqueados_<id de la cuenta>`. No es un dato secreto
// (ids y nombres cortos que ya se ven en las reseñas públicas), como las
// preferencias de PreferenciasService. Si lo guardado no se puede leer, la
// lista se toma vacía: nada se rompe, solo se vuelven a ver las reseñas.
import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository.dart';
import 'package:pier_reposteria/domain/models/usuario_bloqueado.dart';
import 'package:pier_reposteria/utils/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BloqueosRepositoryLocal implements BloqueosRepository {
  /// La llave de la lista de [cuentaId].
  @visibleForTesting
  static String llave(String cuentaId) =>
      'pierreposteria_bloqueados_${cuentaId.trim()}';

  final _cambios = StreamController<String>.broadcast();

  @override
  Stream<String> get cambios => _cambios.stream;

  @override
  Future<List<UsuarioBloqueado>> bloqueados(String cuentaId) async {
    if (cuentaId.trim().isEmpty) return const [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final texto = prefs.getString(llave(cuentaId));
      if (texto == null) return const [];
      final datos = jsonDecode(texto);
      if (datos is! List) return const [];
      final lista =
          datos
              .whereType<Map<dynamic, dynamic>>()
              .map((j) => UsuarioBloqueado.fromJson(Map.from(j)))
              .whereType<UsuarioBloqueado>()
              .toList()
            ..sort((a, b) => b.desde.compareTo(a.desde));
      return lista;
    } on Object catch (e) {
      PierLog.error('No se pudo leer la lista de bloqueados: $e');
      return const [];
    }
  }

  @override
  Future<void> bloquear(String cuentaId, UsuarioBloqueado usuario) async {
    final lista = await bloqueados(cuentaId);
    await _guardar(cuentaId, [
      usuario,
      ...lista.where((u) => u.id != usuario.id),
    ]);
  }

  @override
  Future<void> desbloquear(String cuentaId, String usuarioId) async {
    final lista = await bloqueados(cuentaId);
    await _guardar(cuentaId, lista.where((u) => u.id != usuarioId).toList());
  }

  Future<void> _guardar(String cuentaId, List<UsuarioBloqueado> lista) async {
    if (cuentaId.trim().isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    if (lista.isEmpty) {
      await prefs.remove(llave(cuentaId));
    } else {
      await prefs.setString(
        llave(cuentaId),
        jsonEncode([for (final u in lista) u.toJson()]),
      );
    }
    _cambios.add(cuentaId);
  }
}
