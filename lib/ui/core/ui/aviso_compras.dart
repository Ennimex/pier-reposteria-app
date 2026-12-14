// lib/ui/core/ui/aviso_compras.dart
//
// Nota que acompaña a los botones bloqueados del detalle de producto, del
// carrito y del checkout mientras las compras están cerradas
// (ComprasProvider, 2.6.2): dice qué hacer mientras tanto y abre WhatsApp
// con el mismo enlace que usa Contacto.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/ui/core/state/compras_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/whatsapp.dart';
import 'package:provider/provider.dart';

class AvisoComprasProximamente extends StatelessWidget {
  const AvisoComprasProximamente({this.margen = EdgeInsets.zero, super.key});

  /// Texto del botón que abre WhatsApp.
  static const String textoWhatsApp = 'Escríbenos por WhatsApp';

  final EdgeInsetsGeometry margen;

  @override
  Widget build(BuildContext context) {
    // Observa el tema de temporada: repinta si cambia la paleta.
    context.watch<TemaProvider?>();
    return Container(
      margin: margen,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.pierArena,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.pierVerde.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.store, size: 20, color: AppColors.pierVerde),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  ComprasProvider.aviso,
                  style: TextStyle(
                      fontSize: 13, height: 1.4, color: AppColors.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: OutlinedButton.icon(
              onPressed: () => abrirWhatsApp(context,
                  mensaje: ComprasProvider.mensajeWhatsApp),
              icon: const Icon(LucideIcons.messageSquare, size: 16),
              label: const Text(textoWhatsApp),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.pierVerdeOscuro,
                side: BorderSide(color: AppColors.pierVerde),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
