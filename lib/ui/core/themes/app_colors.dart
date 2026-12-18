//app/lib/core/constants/app_colors.dart
import 'package:flutter/material.dart';
import 'package:pier_reposteria/ui/core/themes/colores_rol.dart';
import 'package:pier_reposteria/ui/core/themes/contraste.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';

/// Fachada de color de la app. Los tokens de MARCA ya no son const: leen la
/// paleta ACTIVA del tema de temporada, que TemaProvider aplica con
/// [aplicarPaleta] — mismo modelo que las variables CSS --pier-* de la web.
/// Por eso ninguna expresión `const` puede referenciarlos; las pantallas
/// observan TemaProvider para repintarse cuando el tema cambia.
class AppColors {
  AppColors._();

  static PaletaPier _paleta = temaNormal.colores;
  static void aplicarPaleta(PaletaPier paleta) => _paleta = paleta;

  // Paleta Oficial de Pier Repostería (dinámica por tema de temporada)
  static Color get pierVerde => _paleta.verde;
  static Color get pierVerdeOscuro => _paleta.verdeOscuro;
  static Color get pierVerdeClaro => _paleta.verdeClaro;
  static Color get pierDorado => _paleta.dorado;
  static Color get pierDoradoOscuro => _paleta.doradoOscuro;
  static Color get pierDoradoClaro => _paleta.doradoClaro;
  static Color get pierArena => _paleta.arena;
  static Color get pierArenaOscuro => _paleta.arenaOscuro;

  /// Verde de las superficies con texto o íconos blancos: el del tema si
  /// da 4.5:1 con el blanco y, si no, su verdeOscuro (#397).
  static Color get pierVerdeRelleno => _paleta.verdeRelleno;

  /// true si la paleta que se ve es la de un rol del personal o del
  /// repartidor (#397).
  static bool get colorDeRol => paletasDeRol.contains(_paleta);

  /// [pierVerde] como texto sobre [fondo], oscurecido lo justo para dar
  /// 4.5:1: el rosa de decoración y el naranja de hornos sobre sus tintes
  /// (#397) y, desde #400, también el verde de Primavera y Verano. Si ya
  /// cumple, queda igual.
  static Color textoVerdeSobre(Color fondo) => textoSobre(pierVerde, fondo);

  /// [color] como texto sobre [fondo], oscurecido lo justo para dar 4.5:1
  /// (#400); si ya cumple, queda igual. El fondo no cambia.
  static Color textoSobre(Color color, Color fondo) =>
      oscurecerHasta(color, fondo);

  /// El texto sobre el relleno [relleno], que no cambia (las paletas de
  /// temporada son espejo de la web): blanco si da 4.5:1; si no, oscuro
  /// (#400).
  static Color textoSobreRelleno(Color relleno) => textoLegibleSobre(relleno);

  /// El texto de los avisos de error y los botones de peligro, sobre
  /// [error]: blanco. La terracota se oscureció lo justo para que el
  /// blanco dé 4.5:1 (#400).
  static Color get textoSobreError => textoSobreRelleno(error);

  /// El texto tenue sobre [relleno] (dirección, horario): el de
  /// [textoSobreRelleno] con [alfa], o más opaco si así no da 4.5:1 (#400).
  static Color tenueSobreRelleno(Color relleno, {double alfa = 0.85}) =>
      tenueLegibleSobre(relleno, alfa: alfa);

  /// El texto sobre una píldora blanca al [velo] encima de [fondo] (el
  /// contador de «Mis Quejas», «Enviar mensaje» de «Más»): blanco si da
  /// 4.5:1 y, si no (Primavera, Verano), oscuro. La píldora no cambia
  /// (#400).
  static Color textoSobreVelo(Color fondo, {double velo = 0.15}) =>
      textoSobreRelleno(
          Color.alphaBlend(Colors.white.withValues(alpha: velo), fondo));

  /// [color] como texto sobre su propio tinte (el chip de un estado, una
  /// etiqueta de categoría): [color] al [alfa] encima del arena de la
  /// temporada, el fondo más oscuro donde van; sobre una tarjeta blanca
  /// también cumple. El tinte no cambia (#400).
  static Color textoSobreTinte(Color color, {double alfa = 0.1}) => textoSobre(
      color, Color.alphaBlend(color.withValues(alpha: alfa), pierArena));

  // Colores de texto de apoyo (fijos: no cambian con el tema)
  static const Color textPrimary = Color(0xFF222222);
  // #757575 daba 4.10:1 sobre el arena de la temporada: #666666 da 5.1 o
  // más sobre cualquier arena y 5.7 sobre blanco (#400).
  static const Color textSecondary = Color(0xFF666666);

  // Semánticos derivados (estado de pedido / feedback): los que apuntan a la
  // paleta siguen al tema activo; error/cancelado son terracota fija.
  static Color get estadoPendiente => pierDorado; // espera (cálido)
  static Color get estadoPreparacion => pierDoradoOscuro; // en proceso
  static Color get estadoListo => _paleta.verdePositivo; // listo / go
  static const Color estadoCompletado = textSecondary; // cerrado
  static const Color estadoCancelado = Color(0xFFC1665A); // terracota Pier
  static Color get exito => _paleta.verdePositivo;
  static Color get aviso => pierDoradoOscuro;
  // Terracota de error: la de Pier (#C1665A, 3.95 con el blanco) oscurecida
  // lo justo para que el texto blanco dé 4.5:1 (#400).
  static const Color error = Color(0xFFBB584B);

  // Rojo de las insignias de descuento y de los contadores (notificaciones,
  // carrito): el rojo 500 de Material (#F44336, 3.68 con el blanco)
  // oscurecido lo justo para que el texto blanco dé 4.5:1 (#400).
  static const Color rojoInsignia = Color(0xFFE91C0D);

  // Estados de entrega a domicilio (repartidor). Azul apizarrado fijo para
  // "en camino" (tránsito), distinguible del verde de "entregada".
  static Color get estadoAsignada => pierDorado; // por iniciar (cálido)
  // En tránsito. Era #5B7BA5 (4.36 con el blanco): oscurecido lo justo para
  // que el texto blanco dé 4.5:1 (#400).
  static const Color estadoEnCamino = Color(0xFF5978A2);
  static Color get estadoEntregada => _paleta.verdePositivo; // entregada OK
  static const Color estadoFallida = error; // fallo (terracota)
}
