// lib/ui/repartidor/widgets/repartidor_ui.dart
//
// Piezas de UI compartidas del módulo Repartidor: formato de montos y horas,
// avisos, chip de estado, avatar, ícono con texto, ícono que se vuelve
// indicador de carga y el switch de disponibilidad.
import 'package:flutter/material.dart';
import 'package:pier_reposteria/domain/models/entrega_model.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';
import 'package:pier_reposteria/ui/core/ui/movimiento/movimiento.dart';
import 'package:pier_reposteria/ui/repartidor/view_model/repartidor_view_model.dart';
import 'package:pier_reposteria/ui/repartidor/widgets/movimiento_repartidor.dart';
import 'package:pier_reposteria/utils/formatters.dart';

/// Formatea un monto a "$1,250 MXN" (sin decimales, con separador de miles).
String formatMoneyMxn(double value) {
  final entero = value.round().toString();
  final buf = StringBuffer();
  for (var i = 0; i < entero.length; i++) {
    if (i > 0 && (entero.length - i) % 3 == 0) buf.write(',');
    buf.write(entero[i]);
  }
  return '\$$buf MXN';
}

/// Formatea una hora local a "10:30 AM".
String formatHora(DateTime dt) {
  final h24 = dt.hour;
  final ampm = h24 < 12 ? 'AM' : 'PM';
  var h = h24 % 12;
  if (h == 0) h = 12;
  final m = dt.minute.toString().padLeft(2, '0');
  return '$h:$m $ampm';
}

/// Formatea el `horario_entrega` del backend (ISO en UTC, p. ej.
/// "2026-07-05T15:00:00.000Z") en la hora de México: "5 jul · 9:00 AM". La
/// app y la web mandan el horario en UTC (#216), así que se convierte como
/// cualquier otra fecha. Si no es una fecha parseable, devuelve el texto tal
/// cual.
String formatHorarioEntrega(String? raw) {
  final t = raw?.trim() ?? '';
  if (t.isEmpty) return 'Sin horario';
  final instante = DateTime.tryParse(t);
  if (instante == null) return t;
  final dt = enHoraDeMexico(instante);
  const meses = [
    'ene', 'feb', 'mar', 'abr', 'may', 'jun',
    'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
  ];
  return '${dt.day} ${meses[dt.month - 1]} · ${formatHora(dt)}';
}

/// Aviso flotante: verde si [ok], rojo si no. Con [reintentar] lleva el
/// botón «Reintentar» y dura el doble (8 s) para dar tiempo de tocarlo; se
/// cierra solo para no tapar la pantalla (un SnackBar con acción se quedaría
/// hasta que lo cierren). Con lector de pantalla sí se queda, con su «x»: en
/// 8 s no siempre se alcanza a llegar al botón. Sale en [avisos] si se da
/// (una pantalla con sus propios avisos); si no, en el más cercano.
void mostrarAviso(
  BuildContext context,
  String mensaje, {
  bool ok = false,
  VoidCallback? reintentar,
  ScaffoldMessengerState? avisos,
}) {
  final esperaAlLector =
      reintentar != null && MediaQuery.accessibleNavigationOf(context);
  (avisos ?? ScaffoldMessenger.of(context)).showSnackBar(
    SnackBar(
      content: Text(mensaje,
          style: TextStyle(
              color: AppColors.textoSobreRelleno(
                  ok ? AppColors.pierVerdeRelleno : AppColors.error))),
      backgroundColor: ok ? AppColors.pierVerdeRelleno : AppColors.error,
      behavior: SnackBarBehavior.floating,
      duration: reintentar == null
          ? const Duration(seconds: 4)
          : const Duration(seconds: 8),
      persist: esperaAlLector,
      showCloseIcon: esperaAlLector,
      action: reintentar == null
          ? null
          : SnackBarAction(
              label: 'Reintentar',
              textColor: Colors.white,
              onPressed: reintentar,
            ),
    ),
  );
}

/// Chip de estado de una entrega, con punto de color. Al cambiar de estado
/// (salir en camino) el fondo y el punto pasan al color nuevo, el ancho se
/// ajusta con suavidad y la etiqueta sube en su lugar.
class EstadoEntregaChip extends StatelessWidget {
  const EstadoEntregaChip({required this.estado, super.key});

  final EstadoEntrega estado;

  @override
  Widget build(BuildContext context) {
    final color = estado.color;
    // Cero si no se ve o con movimiento reducido: el chip ya llega resuelto.
    final duracion =
        conMovimiento(context) ? AppMovimiento.corta : Duration.zero;
    return AnimatedContainer(
      duration: duracion,
      curve: AppMovimiento.curvaEstandar,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(50),
      ),
      child: TamanoSuave(
        alineacion: AlignmentDirectional.centerStart,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: duracion,
              curve: AppMovimiento.curvaEstandar,
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 6),
            // La ventanita de la etiqueta: la que entra y la que sale no se
            // pintan fuera del renglón.
            ClipRect(
              child: CambioEnVista(
                clave: estado,
                tipo: TipoCambio.subir,
                child: Text(
                  estado.label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    // Del estado de destino, nunca de un color a medio
                    // camino. El azul de «En camino» también se oscurece:
                    // daba 3.29 sobre su tinte (#400).
                    color: _legible(color),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [c] oscurecido lo justo para dar 4.5:1 sobre su tinte, contado sobre
  /// el fondo más oscuro de la paleta (#397).
  Color _legible(Color c) => oscurecerHasta(
        c,
        Color.alphaBlend(c.withValues(alpha: 0.12), AppColors.pierArenaOscuro),
      );
}

/// Avatar circular con iniciales.
class InicialesAvatar extends StatelessWidget {
  const InicialesAvatar({
    required this.iniciales,
    required this.background,
    required this.foreground,
    super.key,
    this.size = 48,
  });

  final String iniciales;
  final double size;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: Text(
        iniciales,
        style: TextStyle(
          fontFamily: 'Playfair Display',
          fontSize: size * 0.36,
          fontWeight: FontWeight.bold,
          color: foreground,
        ),
      ),
    );
  }
}

/// Ícono gris seguido de un texto gris (colonia, horario, hora).
class IconoTexto extends StatelessWidget {
  const IconoTexto({
    required this.icono,
    required this.texto,
    super.key,
    this.tamanoIcono = 16,
    this.tamanoTexto = 14,
    this.separacion = 4,
    this.unaLinea = false,
  });

  final IconData icono;
  final String texto;
  final double tamanoIcono;
  final double tamanoTexto;
  final double separacion;

  /// Corta el texto con «…» en una sola línea.
  final bool unaLinea;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icono, size: tamanoIcono, color: AppColors.textSecondary),
        SizedBox(width: separacion),
        Expanded(
          child: Text(
            texto,
            maxLines: unaLinea ? 1 : null,
            overflow: unaLinea ? TextOverflow.ellipsis : null,
            style: TextStyle(
              fontSize: tamanoTexto,
              color: AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

/// [icono] de un botón; mientras [cargando], un indicador del mismo tamaño.
class IconoCargando extends StatelessWidget {
  const IconoCargando({
    required this.icono,
    required this.cargando,
    super.key,
    this.tamano = 18,
    this.color,
  });

  final IconData icono;
  final bool cargando;
  final double tamano;

  /// Color del indicador (el del tema si es null).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    // Ícono e indicador ocupan la misma caja de [tamano] (antes el indicador
    // medía 18 siempre y el botón brincaba 2 px): el cambio es un pop en su
    // lugar.
    return SizedBox.square(
      dimension: tamano,
      child: CambioEnVista(
        clave: cargando,
        tipo: TipoCambio.escalar,
        alineacion: Alignment.center,
        child: cargando
            ? CircularProgressIndicator(strokeWidth: 2, color: color)
            : Icon(icono, size: tamano),
      ),
    );
  }
}

/// Switch de disponibilidad del repartidor; avisa si el backend lo rechaza.
class SwitchDisponible extends StatelessWidget {
  const SwitchDisponible({required this.viewModel, super.key});

  final RepartidorViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Switch(
      value: viewModel.disponible,
      activeThumbColor: Colors.white,
      activeTrackColor: AppColors.pierVerde,
      onChanged: (v) async {
        final ok = await viewModel.cambiarDisponible(valor: v);
        if (!ok && context.mounted) {
          mostrarAviso(context, 'No se pudo cambiar la disponibilidad');
        }
      },
    );
  }
}
