// test/helpers/fuentes_reales.dart — las fuentes de la app (Poppins y
// Playfair Display) en lugar de la de pruebas (FlutterTest), que dibuja cada
// letra tan ancha como alta y con una línea de 1 em. Sirve para medir como en
// el celular lo que cabe en un renglón o lo que corta un botón (#398).
//
//   setUpAll(cargarFuentesReales);
//   ...
//   await tester.pumpWidget(MaterialApp(theme: AppTheme.lightTheme, ...));
//
// Solo cambia el texto que pide esas familias: con el tema de la app, todo.
// Cada archivo de pruebas corre aparte, así que no toca a los demás.
import 'dart:io';

import 'package:flutter/services.dart';

bool _cargadas = false;

/// Registra Poppins (los 4 pesos de la app) y Playfair Display.
Future<void> cargarFuentesReales() async {
  if (_cargadas) return;
  _cargadas = true;
  await _cargar('Poppins', [
    for (final peso in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/Poppins-$peso.ttf',
  ]);
  await _cargar('Playfair Display', [
    for (final peso in ['Regular', 'SemiBold', 'Bold'])
      'assets/fonts/PlayfairDisplay-$peso.ttf',
  ]);
}

Future<void> _cargar(String familia, List<String> rutas) async {
  final cargador = FontLoader(familia);
  for (final ruta in rutas) {
    cargador.addFont(
      Future.value(ByteData.sublistView(File(ruta).readAsBytesSync())),
    );
  }
  await cargador.load();
}
