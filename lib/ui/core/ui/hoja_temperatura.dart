// lib/ui/core/ui/hoja_temperatura.dart
//
// «¿Caliente o fría?» (#395): la hoja que pregunta la temperatura de una
// bebida y el ayudante que la abre cuando el servidor la pide al agregar al
// carrito (respuesta ELIGE_TEMPERATURA), como BotonAgregar.tsx en la web,
// con un solo reintento. Mientras el alta tarda, avisa sin cancelarla: el
// servidor pudo haberla recibido.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:pier_reposteria/data/api_exception.dart';
import 'package:pier_reposteria/domain/models/temperatura.dart';
import 'package:pier_reposteria/ui/core/state/cart_provider.dart';
import 'package:pier_reposteria/ui/core/state/compras_provider.dart';
import 'package:pier_reposteria/ui/core/state/tema_provider.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/app_movimiento.dart';
import 'package:provider/provider.dart';

/// Lo que devuelve [agregarConTemperatura] si el cliente cerró la hoja sin
/// elegir: no se agregó nada y no hay que avisar.
const String altaCancelada = '\u0000alta-cancelada';

/// Cuánto se espera la respuesta de un alta antes de avisar que la conexión
/// va lenta.
const Duration esperaAltaLenta = Duration(seconds: 8);

/// true si el resultado de un alta no se le muestra al cliente: cerró la
/// hoja o ya había otra alta del mismo producto en camino.
bool altaSilenciosa(String? resultado) =>
    resultado == altaCancelada || resultado == CartProvider.altaEnCurso;

/// Abre la hoja y devuelve la temperatura elegida, o null si se cerró.
Future<Temperatura?> mostrarHojaTemperatura(
  BuildContext context, {
  required String nombre,
  required List<OpcionTemperatura> opciones,
}) =>
    showModalBottomSheet<Temperatura>(
      context: context,
      showDragHandle: true,
      // Con «reducir movimiento», sin animación, como las demás hojas.
      sheetAnimationStyle: AppMovimiento.estiloHoja(context),
      builder: (_) => HojaTemperatura(nombre: nombre, opciones: opciones),
    );

/// Agrega con [agregar] (normalmente CartProvider.addItem) y, si el servidor
/// pide la temperatura, abre la hoja **una vez** y reintenta con la elegida.
/// Devuelve lo mismo que el alta (null si se agregó, el motivo si no) o
/// [altaCancelada] si se cerró la hoja. [conPromocion] convierte cada
/// precio de lista en el que se cobra; sin él se muestran tal cual.
Future<String?> agregarConTemperatura(
  BuildContext context, {
  required String nombre,
  required Future<String?> Function(Temperatura? temperatura) agregar,
  Temperatura? temperatura,
  double Function(double precioDeLista)? conPromocion,
}) async {
  // Compras bloqueadas (2.6.2): ni alta ni hoja.
  if (context.read<ComprasProvider?>()?.bloqueadas ?? false) {
    return ComprasProvider.avisoCorto;
  }
  try {
    return await _esperarAvisando(context, nombre, agregar(temperatura));
  } on EligeTemperaturaException catch (pedida) {
    if (!context.mounted) return altaCancelada;
    final elegida = await mostrarHojaTemperatura(
      context,
      nombre: nombre,
      opciones: [
        for (final opcion in pedida.opciones)
          OpcionTemperatura(opcion.temperatura,
              conPromocion?.call(opcion.precio) ?? opcion.precio),
      ],
    );
    if (elegida == null || !context.mounted) return altaCancelada;
    try {
      return await _esperarAvisando(context, nombre, agregar(elegida));
    } on EligeTemperaturaException catch (otra) {
      // Sin ciclos: la hoja ya se abrió en este intento.
      return otra.message;
    }
  }
}

/// Espera [alta] y, si tarda más de [esperaAltaLenta], lo avisa.
Future<String?> _esperarAvisando(
  BuildContext context,
  String nombre,
  Future<String?> alta,
) async {
  // El aviso sigue a la vista hasta que se cierra solo o llega la respuesta.
  var avisoVisible = false;
  final reloj = Timer(esperaAltaLenta, () {
    if (!context.mounted) return;
    final aviso = ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(
          'La conexión está lenta: seguimos agregando «$nombre» al carrito.'),
      behavior: SnackBarBehavior.floating,
    ));
    if (aviso == null) return;
    avisoVisible = true;
    aviso.closed.then((_) => avisoVisible = false).ignore();
  });
  try {
    return await alta;
  } finally {
    reloj.cancel();
    // Que el mensaje real (agregado o el motivo) no espere detrás del aviso.
    if (avisoVisible && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
    }
  }
}

/// «¿Caliente o fría?» con un botón grande para cada una. El precio va
/// debajo solo si los dos son distintos.
class HojaTemperatura extends StatefulWidget {
  const HojaTemperatura({
    required this.nombre,
    required this.opciones,
    super.key,
  });

  final String nombre;
  final List<OpcionTemperatura> opciones;

  @override
  State<HojaTemperatura> createState() => _HojaTemperaturaState();
}

class _HojaTemperaturaState extends State<HojaTemperatura> {
  // Un segundo toque mientras la hoja se cierra cerraría la pantalla de
  // abajo: solo cuenta el primero.
  bool _elegida = false;

  void _elegir(Temperatura temperatura) {
    if (_elegida) return;
    _elegida = true;
    Navigator.pop(context, temperatura);
  }

  @override
  Widget build(BuildContext context) {
    // Observa el tema de temporada: los botones usan sus colores.
    context.watch<TemaProvider>();
    final opciones = widget.opciones;
    final preciosDistintos = opciones.map((o) => o.precio).toSet().length > 1;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('¿Caliente o fría?',
                style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary)),
            const SizedBox(height: 4),
            Text('Elige cómo quieres «${widget.nombre}».',
                style: const TextStyle(
                    fontSize: 14, color: AppColors.textSecondary)),
            const SizedBox(height: 16),
            Row(
              children: [
                for (final (i, opcion) in opciones.indexed) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(
                    child: _BotonTemperatura(
                      opcion: opcion,
                      conPrecio: preciosDistintos,
                      alTocar: () => _elegir(opcion.temperatura),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _BotonTemperatura extends StatelessWidget {
  const _BotonTemperatura({
    required this.opcion,
    required this.conPrecio,
    required this.alTocar,
  });

  final OpcionTemperatura opcion;
  final bool conPrecio;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final caliente = opcion.temperatura == Temperatura.caliente;
    final texto = caliente ? 'Caliente' : 'Fría';
    // Mismo formato que el selector del detalle y las tarjetas.
    final precio = '\$${opcion.precio.toStringAsFixed(0)}';
    return Semantics(
      button: true,
      label: conPrecio ? '$texto, $precio' : texto,
      // excludeSemantics quita la acción del InkWell: TalkBack necesita
      // la suya para poder elegir.
      onTap: alTocar,
      excludeSemantics: true,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.pierVerde.withValues(alpha: 0.3)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey<String>('temperatura-${opcion.temperatura.name}'),
          onTap: alTocar,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 88),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(caliente ? LucideIcons.coffee : LucideIcons.snowflake,
                      size: 24, color: AppColors.pierVerde),
                  const SizedBox(height: 6),
                  Text(texto,
                      style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary)),
                  if (conPrecio) ...[
                    const SizedBox(height: 2),
                    Text(precio,
                        style: const TextStyle(
                            fontSize: 14, color: AppColors.textSecondary)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
