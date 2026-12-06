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

  /// [pierVerde] como texto sobre [fondo]: con la paleta de un rol se
  /// oscurece lo justo para dar 4.5:1 (el rosa de decoración y el naranja
  /// de hornos sobre sus tintes, #397); si ya cumple, o con la temporada,
  /// queda igual.
  static Color textoVerdeSobre(Color fondo) =>
      colorDeRol ? oscurecerHasta(pierVerde, fondo) : pierVerde;

  // Colores de texto de apoyo (fijos: no cambian con el tema)
  static const Color textPrimary = Color(0xFF222222);
  static const Color textSecondary = Color(0xFF757575);

  // Semánticos derivados (estado de pedido / feedback): los que apuntan a la
  // paleta siguen al tema activo; error/cancelado son terracota fija.
  static Color get estadoPendiente => pierDorado; // espera (cálido)
  static Color get estadoPreparacion => pierDoradoOscuro; // en proceso
  static Color get estadoListo => _paleta.verdePositivo; // listo / go
  static const Color estadoCompletado = textSecondary; // cerrado
  static const Color estadoCancelado = Color(0xFFC1665A); // terracota Pier
  static Color get exito => _paleta.verdePositivo;
  static Color get aviso => pierDoradoOscuro;
  static const Color error = Color(0xFFC1665A);

  // Estados de entrega a domicilio (repartidor). Azul apizarrado fijo para
  // "en camino" (tránsito), distinguible del verde de "entregada".
  static Color get estadoAsignada => pierDorado; // por iniciar (cálido)
  static const Color estadoEnCamino = Color(0xFF5B7BA5); // en tránsito
  static Color get estadoEntregada => _paleta.verdePositivo; // entregada OK
  static const Color estadoFallida = error; // fallo (terracota)
}
