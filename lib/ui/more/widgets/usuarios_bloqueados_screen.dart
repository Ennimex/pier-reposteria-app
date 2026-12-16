// lib/ui/more/widgets/usuarios_bloqueados_screen.dart
//
// «Usuarios bloqueados» (#407), desde Mi Perfil: a quién bloqueó esta cuenta
// en este celular y «Desbloquear». Al desbloquear a alguien, sus reseñas
// vuelven a verse. El bloqueo no sale del celular: el backend no lo conoce.
// MVVM: el estado vive en UsuariosBloqueadosViewModel; esta vista lo pinta.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/domain/models/usuario_bloqueado.dart';
import 'package:pier_reposteria/ui/core/state/auth_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/boton_bloquear.dart';
import 'package:pier_reposteria/ui/more/view_model/usuarios_bloqueados_view_model.dart';
import 'package:provider/provider.dart';

class UsuariosBloqueadosScreen extends StatefulWidget {
  /// [viewModel] solo se pasa en pruebas; en la app la pantalla crea el suyo
  /// con la cuenta que tiene la sesión.
  const UsuariosBloqueadosScreen({super.key, this.viewModel});

  final UsuariosBloqueadosViewModel? viewModel;

  static const titulo = 'Usuarios bloqueados';
  static const vacio = 'No has bloqueado a nadie.';
  static const vacioDetalle =
      'Si bloqueas a alguien desde una reseña, aparecerá aquí y podrás '
      'desbloquearlo.';
  static const explicacion =
      'No ves sus reseñas en este celular. Si desbloqueas a alguien, sus '
      'reseñas vuelven a aparecer.';
  static const desbloquear = 'Desbloquear';

  /// El aviso al desbloquear a [nombre].
  static String avisoDesbloqueado(String nombre) =>
      'Desbloqueaste a ${conPunto(nombre)}';

  /// «Desde el 15/12/2026».
  static String desde(DateTime fecha) {
    String dos(int n) => n.toString().padLeft(2, '0');
    return 'Desde el ${dos(fecha.day)}/${dos(fecha.month)}/${fecha.year}';
  }

  @override
  State<UsuariosBloqueadosScreen> createState() =>
      _UsuariosBloqueadosScreenState();
}

class _UsuariosBloqueadosScreenState extends State<UsuariosBloqueadosScreen> {
  // El State es dueño del ViewModel (lo crea, lo carga y lo libera).
  late final UsuariosBloqueadosViewModel _vm =
      widget.viewModel ??
      UsuariosBloqueadosViewModel(
        repo: context.read(),
        cuentaId:
            context.read<AuthProvider>().currentUser?['id']?.toString() ?? '',
      );

  @override
  void initState() {
    super.initState();
    unawaited(_vm.cargar());
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _desbloquear(UsuarioBloqueado usuario) async {
    final avisos = ScaffoldMessenger.of(context);
    await _vm.desbloquear(usuario);
    avisos
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            UsuariosBloqueadosScreen.avisoDesbloqueado(usuario.nombreVisible),
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    // Observa el tema de temporada: repinta la pantalla si cambia la paleta
    context.watch<TemaProvider>();
    return Scaffold(
      backgroundColor: AppColors.pierArena,
      appBar: AppBar(title: const Text(UsuariosBloqueadosScreen.titulo)),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          if (_vm.cargando) {
            return Center(
              child: CircularProgressIndicator(color: AppColors.pierVerde),
            );
          }
          if (_vm.usuarios.isEmpty) return const _SinBloqueados();
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text(
                UsuariosBloqueadosScreen.explicacion,
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              Material(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (final (i, u) in _vm.usuarios.indexed) ...[
                      if (i > 0) const Divider(height: 1),
                      _Bloqueado(
                        u,
                        alDesbloquear: () => unawaited(_desbloquear(u)),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Un usuario bloqueado: sus iniciales, su nombre, desde cuándo y
/// «Desbloquear».
class _Bloqueado extends StatelessWidget {
  const _Bloqueado(this.usuario, {required this.alDesbloquear});

  final UsuarioBloqueado usuario;
  final VoidCallback alDesbloquear;

  @override
  Widget build(BuildContext context) {
    final nombre = usuario.nombreVisible;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.pierDorado.withValues(alpha: 0.15),
            child: Text(
              nombre.length >= 2
                  ? nombre.substring(0, 2).toUpperCase()
                  : nombre,
              style: TextStyle(
                color: AppColors.pierDoradoOscuro,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nombre,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  UsuariosBloqueadosScreen.desde(usuario.desde),
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: alDesbloquear,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textoVerdeSobre(Colors.white),
            ),
            child: const Text(UsuariosBloqueadosScreen.desbloquear),
          ),
        ],
      ),
    );
  }
}

class _SinBloqueados extends StatelessWidget {
  const _SinBloqueados();

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            LucideIcons.userCheck,
            size: 48,
            color: AppColors.textSecondary.withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          const Text(
            UsuariosBloqueadosScreen.vacio,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            UsuariosBloqueadosScreen.vacioDetalle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
        ],
      ),
    ),
  );
}
