// lib/ui/core/themes/app_theme.dart
import 'package:flutter/material.dart';
import 'package:pier_reposteria/ui/core/themes/app_colors.dart';
import 'package:pier_reposteria/ui/core/themes/app_dimensions.dart';
import 'package:pier_reposteria/ui/core/themes/text_styles.dart';
import 'package:pier_reposteria/ui/core/themes/transicion_pagina_pier.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.pierVerde,
    ).copyWith(
      primary: AppColors.pierVerde,
      secondary: AppColors.pierDorado,
      surface: Colors.white,
      onSurface: AppColors.textPrimary,
      error: AppColors.error,
    );

    // La etiqueta de los botones, con su propio alto de línea: la de Poppins
    // mide 1.5 veces la letra (la de Roboto, 1.17) y cortaba por abajo el
    // texto de los botones de alto fijo (#398).
    const etiquetaBoton = TextStyle(
      fontFamily: AppTextStyles.sans,
      fontSize: 15,
      fontWeight: FontWeight.bold,
      height: 1.2,
    );

    final base = ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.pierArena,
      fontFamily: AppTextStyles.sans,
    );

    final textTheme = AppTextStyles.textTheme(base.textTheme);

    // El verde como texto de los botones sin relleno, oscurecido lo justo
    // para dar 4.5:1 sobre el arena de la pantalla y sobre la superficie de
    // los diálogos (#400). La paleta no cambia.
    final verdeDeBoton = AppColors.textoSobre(
      AppColors.textoSobre(AppColors.pierVerde, AppColors.pierArena),
      colorScheme.surfaceContainerHigh,
    );

    return base.copyWith(
      textTheme: textTheme,

      // Los avisos, con texto blanco como el de los demás rellenos de color:
      // el de Material 3 (onInverseSurface, casi blanco) se quedaba en 4.05:1
      // sobre el rosa de decoración (#397).
      snackBarTheme: SnackBarThemeData(
        contentTextStyle: textTheme.bodyMedium?.copyWith(color: Colors.white),
      ),

      // Transición de rutas: slide desde la derecha con parallax (estilo
      // Cupertino) para TODOS los Navigator.push, en 400 ms; en iOS además
      // habilita el gesto de regresar deslizando desde el borde.
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: TransicionPaginaPier(),
          TargetPlatform.iOS: TransicionPaginaPier(),
        },
      ),

      // AppBar — verde Pier, título Playfair (sin cambios respecto al actual)
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.pierVerdeRelleno,
        foregroundColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          fontFamily: 'Playfair Display',
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),

      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: AppDimensions.elevationMed,
        shadowColor: Colors.black.withValues(alpha: 0.04),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusLg),
        ),
      ),

      chipTheme: ChipThemeData(
        backgroundColor: AppColors.pierVerde.withValues(alpha: 0.08),
        selectedColor: AppColors.pierVerde,
        side: BorderSide.none,
        // Con su familia: el chip usa este estilo en lugar del suyo y no
        // hereda la del tema (#398).
        labelStyle: TextStyle(
          fontFamily: AppTextStyles.sans,
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.pierVerde,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.space12,
          vertical: AppDimensions.space4,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusSm),
        ),
      ),

      dividerTheme: DividerThemeData(
        color: AppColors.textSecondary.withValues(alpha: 0.12),
        thickness: 1,
        space: AppDimensions.space24,
      ),

      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppDimensions.space16,
          vertical: AppDimensions.space16,
        ),
        // El texto de ayuda en el gris secundario: al 70 % daba 2.90 sobre
        // el arena (#400)
        hintStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide:
              BorderSide(color: AppColors.textSecondary.withValues(alpha: 0.2)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide:
              BorderSide(color: AppColors.textSecondary.withValues(alpha: 0.2)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide: BorderSide(color: AppColors.pierVerde, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
      ),

      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.pierVerdeRelleno,
          foregroundColor: Colors.white,
          textStyle: etiquetaBoton,
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.space32,
            vertical: AppDimensions.space16,
          ),
          elevation: AppDimensions.elevationLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          ),
        ),
      ),

      // Los FilledButton sin color propio: mismo verde que los demás botones
      // rellenos (texto blanco con 4.5:1 o más, #397).
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.pierVerdeRelleno,
        ),
      ),

      // Los TextButton sin color propio (el «Volver» de los diálogos)
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: verdeDeBoton),
      ),

      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: verdeDeBoton,
          side: BorderSide(color: AppColors.pierVerde),
          textStyle: etiquetaBoton,
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.space32,
            vertical: AppDimensions.space16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppDimensions.radiusMd),
          ),
        ),
      ),
    );
  }
}
