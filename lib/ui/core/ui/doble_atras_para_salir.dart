// lib/ui/core/ui/doble_atras_para_salir.dart
//
// «Presiona atrás otra vez para salir» en la raíz de cada rol (#412). Cada
// raíz tiene un solo PopScope (canPop: false) que primero atiende lo suyo
// (cerrar la pantalla abierta de la pestaña, volver a la primera pestaña) y,
// si ya no hay nada, le pasa el atrás a [DobleAtrasParaSalir.atras]: el
// primero muestra el aviso y el segundo, dentro de [DobleAtrasParaSalir.
// ventana], sale con SystemNavigator.pop(), como antes. Si la ventana pasa,
// vuelve a pedir dos.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class DobleAtrasParaSalir {
  /// El aviso del primer atrás.
  static const String aviso = 'Presiona atrás otra vez para salir';

  /// Cuánto dura el aviso y cuánto tiempo el segundo atrás sale.
  static const Duration ventana = Duration(seconds: 2);

  Timer? _ventana;

  /// true mientras el siguiente atrás sale de la app.
  bool get enVentana => _ventana?.isActive ?? false;

  /// El atrás que ya no tiene nada que cerrar en la raíz.
  Future<void> atras(BuildContext context) async {
    if (enVentana) {
      olvidar();
      await SystemNavigator.pop();
      return;
    }
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(aviso),
          duration: ventana,
        ),
      );
    _ventana = Timer(ventana, () {});
  }

  /// El atrás atendió otra cosa (cerró una pantalla, cambió de pestaña): el
  /// siguiente vuelve a pedir dos.
  void olvidar() {
    _ventana?.cancel();
    _ventana = null;
  }

  void dispose() => olvidar();
}
