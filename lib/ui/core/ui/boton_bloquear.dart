// lib/ui/core/ui/boton_bloquear.dart
//
// «Bloquear a este usuario» (#407), junto a «Reportar» en las reseñas de
// otros clientes: pide confirmarlo y, desde ese momento, sus reseñas ya no
// se ven en este celular con esta cuenta. Se desbloquea en Mi Perfil,
// «Usuarios bloqueados».
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/boton_reportar.dart';

class BotonBloquear extends StatelessWidget {
  const BotonBloquear({required this.alTocar, super.key});

  final VoidCallback alTocar;

  static const etiqueta = 'Bloquear a este usuario';

  @override
  Widget build(BuildContext context) => BotonDiscreto(
    etiqueta: etiqueta,
    icono: LucideIcons.userX,
    alTocar: alTocar,
  );
}

/// Cómo se nombra a quien se bloquea: su nombre visible o «este usuario».
String quienSeBloquea(String nombre) =>
    nombre.trim().isEmpty ? 'este usuario' : nombre.trim();

/// Pide confirmar el bloqueo de [nombre] («Ana G.»); true si lo confirmó.
Future<bool> confirmarBloqueo(
  BuildContext context, {
  required String nombre,
}) async {
  final si = await showDialog<bool>(
    context: context,
    builder: (contexto) => AlertDialog(
      title: Text('¿Bloquear a ${quienSeBloquea(nombre)}?'),
      content: const Text(
        'Ya no verás sus reseñas en este celular. Puedes desbloquearlo '
        'cuando quieras en Mi Perfil, en «Usuarios bloqueados».',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(contexto, false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(contexto, true),
          // Se puede deshacer: el verde de siempre, con texto blanco a 4.5:1
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.pierVerdeRelleno,
          ),
          child: const Text('Bloquear'),
        ),
      ],
    ),
  );
  return si ?? false;
}

/// [texto] terminado en punto, sin repetirlo: «Ana G.» ya lo trae (en el
/// Samsung salía «Bloqueaste a Alexander H.. Ya no…»).
String conPunto(String texto) => texto.endsWith('.') ? texto : '$texto.';

/// El aviso después de bloquear a [nombre].
String avisoBloqueado(String nombre) =>
    'Bloqueaste a ${conPunto(quienSeBloquea(nombre))} Ya no verás sus reseñas.';
