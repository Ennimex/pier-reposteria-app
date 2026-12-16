// lib/ui/more/view_model/usuarios_bloqueados_view_model.dart
//
// Estado de «Usuarios bloqueados» (#407): la lista de la cuenta con sesión
// en este celular, del más reciente al más viejo, y desbloquear. Al
// desbloquear, el repositorio avisa y las pantallas de reseñas abiertas los
// vuelven a mostrar.
import 'package:flutter/foundation.dart';
import 'package:pier_reposteria/data/repositories/bloqueos_repository.dart';
import 'package:pier_reposteria/domain/models/usuario_bloqueado.dart';

class UsuariosBloqueadosViewModel extends ChangeNotifier {
  UsuariosBloqueadosViewModel({
    required BloqueosRepository repo,
    required String cuentaId,
  }) : _repo = repo,
       _cuentaId = cuentaId;

  final BloqueosRepository _repo;
  final String _cuentaId;

  List<UsuarioBloqueado> _usuarios = const [];
  bool _cargando = true;
  bool _cerrado = false;

  List<UsuarioBloqueado> get usuarios => _usuarios;
  bool get cargando => _cargando;

  Future<void> cargar() async {
    final usuarios = await _repo.bloqueados(_cuentaId);
    if (_cerrado) return;
    _usuarios = usuarios;
    _cargando = false;
    notifyListeners();
  }

  /// Quita a [usuario] de la lista: sus reseñas vuelven a verse.
  Future<void> desbloquear(UsuarioBloqueado usuario) async {
    _usuarios = _usuarios.where((u) => u.id != usuario.id).toList();
    notifyListeners();
    await _repo.desbloquear(_cuentaId, usuario.id);
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }
}
