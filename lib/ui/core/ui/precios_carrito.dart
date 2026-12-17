// lib/ui/core/ui/precios_carrito.dart
//
// Precios con descuento que comparten el carrito y el resumen del checkout:
// el precio unitario de una línea (con el de lista tachado) y el par
// «Subtotal tachado / Descuentos» antes del total. Los dos montos del par
// cuentan hasta su nuevo valor cuando cambia el carrito (nunca al montarse),
// al mismo ritmo que el total que va debajo.
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/domain/models/cart_item_model.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';

/// «$90 c/u» y, si la línea tiene descuento, el precio de lista tachado.
class PrecioUnitario extends StatelessWidget {
  const PrecioUnitario({required this.linea, super.key});

  final CartItem linea;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          '\$${linea.precio.toStringAsFixed(0)} c/u',
          style: TextStyle(
              fontSize: 12,
              color: AppColors.textoVerdeSobre(Colors.white),
              fontWeight: FontWeight.w600),
        ),
        if (linea.tieneDescuento) ...[
          const SizedBox(width: 6),
          Text(
            '\$${linea.precioOriginal.toStringAsFixed(0)}',
            style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
                decoration: TextDecoration.lineThrough),
          ),
        ],
      ],
    );
  }
}

/// Subtotal sin descuentos (tachado) y el ahorro, con [sufijo] tras cada
/// monto (p. ej. « MXN»).
class ResumenDescuentos extends StatelessWidget {
  const ResumenDescuentos({
    required this.subtotal,
    required this.ahorro,
    this.etiqueta = 'Descuentos',
    this.sufijo = '',
    super.key,
  });

  final double subtotal;
  final double ahorro;
  final String etiqueta;
  final String sufijo;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text('Subtotal',
                style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
            MontoAnimado(
              valor: subtotal,
              formato: (v) => '\$${v.toStringAsFixed(0)}$sufijo',
              estilo: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textSecondary,
                  decoration: TextDecoration.lineThrough),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Icon(LucideIcons.tag, size: 14, color: AppColors.pierVerde),
              const SizedBox(width: 6),
              Text(etiqueta,
                  style: TextStyle(
                      fontSize: 14,
                      color: AppColors.textoVerdeSobre(Colors.white),
                      fontWeight: FontWeight.w600)),
            ]),
            MontoAnimado(
              valor: ahorro,
              formato: (v) => '-\$${v.toStringAsFixed(0)}$sufijo',
              estilo: TextStyle(
                  fontSize: 14,
                  color: AppColors.textoVerdeSobre(Colors.white),
                  fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ],
    );
  }
}
