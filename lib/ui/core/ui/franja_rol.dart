// lib/ui/core/ui/franja_rol.dart
//
// El nombre del rol bajo la barra del personal (#397): el color del panel no
// es lo único que dice de quién es la sesión.
import 'package:flutter/material.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';

/// Franja con el nombre del rol para el `bottom` de un AppBar, en el tono
/// del menú del panel (el verdeOscuro de su paleta). Crece con la letra del
/// sistema ([escala]).
class FranjaRol extends StatelessWidget implements PreferredSizeWidget {
  const FranjaRol({
    required this.nombre,
    this.escala = TextScaler.noScaling,
    super.key,
  });

  final String nombre;
  final TextScaler escala;

  static const double _letra = 13;
  static const double _interlineado = 1.3;

  @override
  Size get preferredSize =>
      Size.fromHeight(escala.scale(_letra) * _interlineado + 10);

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        height: preferredSize.height,
        color: AppColors.pierVerdeOscuro,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Text(
          nombre,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: _letra,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
            height: _interlineado,
          ),
        ),
      );
}
