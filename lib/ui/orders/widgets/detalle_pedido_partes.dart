// lib/ui/orders/widgets/detalle_pedido_partes.dart
//
// Piezas del detalle de un pedido: la tarjeta con título, las filas de
// información (ícono + etiqueta + valor), el renglón de cada producto y el
// botón «Cancelar pedido».
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/domain/models/order_model.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';
import 'package:pier_reposteria/ui/orders/widgets/movimiento_pedidos.dart';

/// Tarjeta blanca con [titulo] arriba de [child].
class TarjetaDetalle extends StatelessWidget {
  const TarjetaDetalle({required this.titulo, required this.child, super.key});

  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 3))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(titulo,
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

/// Fila de «Información del pedido»: ícono, etiqueta y valor.
class FilaInfo extends StatelessWidget {
  const FilaInfo({
    required this.icono,
    required this.etiqueta,
    required this.valor,
    super.key,
  });

  final IconData icono;
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 32, height: 32,
          decoration: BoxDecoration(
            color: AppColors.pierVerde.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icono, size: 16, color: AppColors.pierVerde),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(etiqueta,
                  style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
              const SizedBox(height: 2),
              Text(valor,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary)),
            ],
          ),
        ),
      ],
    );
  }
}

/// Separador entre filas de una tarjeta.
class DivisorDetalle extends StatelessWidget {
  const DivisorDetalle({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Divider(height: 1, color: Colors.grey.withValues(alpha: 0.12)),
      );
}

/// Un producto del pedido: «2× $90 c/u · grande» y su subtotal.
class RenglonProducto extends StatelessWidget {
  const RenglonProducto({required this.item, super.key});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    final tamano = item.tamano != null ? ' · ${item.tamano}' : '';
    // Bebida fría o caliente (#395): la elegida o que llegó sin elegir.
    final temperatura = switch (etiquetaTemperatura(item.temperatura,
        sinElegir: item.temperaturaSinElegir)) {
      final etiqueta? => ' · $etiqueta',
      null => '',
    };
    return Row(children: [
      Container(
        width: 44, height: 44,
        decoration: BoxDecoration(
          color: AppColors.pierVerde.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(LucideIcons.cake, color: AppColors.pierVerde, size: 20),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.nombre,
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 2),
            Text(
              '${item.cantidad}× '
              '\$${item.precioUnitario.toStringAsFixed(0)} c/u$tamano'
              '$temperatura',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
      Text(
        '\$${item.subtotal.toStringAsFixed(0)}',
        style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 15,
            color: AppColors.textoSobre(AppColors.pierDoradoOscuro, Colors.white)),
      ),
    ]);
  }
}

/// «Cancelar pedido» con su nota; mientras [cancelando] muestra un spinner.
/// El ícono pasa a spinner (y de regreso) con un pequeño rebote y la
/// etiqueta cambia con un fundido mientras el contenido ajusta su ancho.
class BotonCancelarPedido extends StatelessWidget {
  const BotonCancelarPedido({
    required this.cancelando,
    required this.onCancelar,
    super.key,
  });

  final bool cancelando;
  final VoidCallback onCancelar;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: cancelando ? null : onCancelar,
          icon: CambioAnimado(
            tipo: TipoCambio.escalar,
            alineacion: Alignment.center,
            child: cancelando
                ? const SizedBox(
                    key: ValueKey('cancelando'),
                    width: 16, height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: AppColors.error))
                : const Icon(LucideIcons.circleX,
                    key: ValueKey('cancelar'),
                    size: 18, color: AppColors.error),
          ),
          label: TamanoSuave(
            alineacion: Alignment.center,
            child: CambioAnimado(
              alineacion: Alignment.center,
              child: Text(cancelando ? 'Cancelando…' : 'Cancelar pedido',
                  key: ValueKey<bool>(cancelando),
                  style: TextStyle(
                      color: AppColors.textoSobre(AppColors.error, AppColors.pierArena),
                       fontWeight: FontWeight.bold)),
            ),
          ),
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: AppColors.error.withValues(alpha: 0.5)),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ),
      const SizedBox(height: 6),
      const Text('Disponible mientras tu pedido no haya sido tomado',
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
    ]);
  }
}
