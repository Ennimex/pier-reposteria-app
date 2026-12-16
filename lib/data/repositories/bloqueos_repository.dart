// lib/data/repositories/bloqueos_repository.dart
//
// Única puerta a los usuarios bloqueados (#407). El bloqueo vive solo en el
// celular: el backend no sabe nada de él. Cada cuenta tiene su propia lista,
// así que si dos personas usan el mismo celular, lo que bloquea una no le
// oculta nada a la otra. La implementación es BloqueosRepositoryLocal
// (SharedPreferences), registrada en lib/config/dependencies.dart.
import 'package:pier_reposteria/domain/models/usuario_bloqueado.dart';

abstract class BloqueosRepository {
  /// Los que bloqueó la cuenta [cuentaId], del más reciente al más viejo.
  /// Vacío si no hay o si lo guardado no se puede leer.
  Future<List<UsuarioBloqueado>> bloqueados(String cuentaId);

  /// Agrega [usuario] a la lista de [cuentaId]; si ya estaba, lo deja una
  /// sola vez, con la fecha nueva.
  Future<void> bloquear(String cuentaId, UsuarioBloqueado usuario);

  /// Quita a [usuarioId] de la lista de [cuentaId].
  Future<void> desbloquear(String cuentaId, String usuarioId);

  /// Avisa con el id de la cuenta cuya lista cambió, para que las pantallas
  /// abiertas vuelvan a filtrar.
  Stream<String> get cambios;
}
