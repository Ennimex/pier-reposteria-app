// lib/ui/core/ui/boton_reportar.dart
//
// «Reportar», discreto, en lo que publican otros clientes: las reseñas y los
// comentarios de Novedades. Desde #407 abre la hoja «Reportar» de la app
// (hoja_reporte.dart) en vez del correo (#328); quien lo pinta decide qué
// pasa al tocarlo.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';

class BotonReportar extends StatelessWidget {
  const BotonReportar({required this.alTocar, super.key});

  final VoidCallback alTocar;

  static const etiqueta = 'Reportar';

  @override
  Widget build(BuildContext context) =>
      BotonDiscreto(etiqueta: etiqueta, icono: LucideIcons.flag, alTocar: alTocar);
}

/// Un botón de texto chico y gris, para acciones sobre lo que publicó otro
/// cliente («Reportar», «Bloquear a este usuario»).
class BotonDiscreto extends StatelessWidget {
  const BotonDiscreto({
    required this.etiqueta,
    required this.icono,
    required this.alTocar,
    super.key,
  });

  final String etiqueta;
  final IconData icono;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.textSecondary.withValues(alpha: 0.7);
    return TextButton.icon(
      onPressed: alTocar,
      icon: Icon(icono, size: 13, color: color),
      label: Text(etiqueta, style: TextStyle(fontSize: 12, color: color)),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textSecondary,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        minimumSize: const Size(0, 32),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
    );
  }
}
