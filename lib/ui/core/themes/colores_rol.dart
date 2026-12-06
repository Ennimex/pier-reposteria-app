// lib/ui/core/themes/colores_rol.dart
//
// Color fijo de cada panel interno, como `data-panel` en la web
// (src/index.css): el personal y el repartidor no cambian con la temporada
// (#397). El cliente sigue con el tema de temporada.
import 'package:flutter/material.dart';
import 'package:pier_reposteria/ui/core/themes/tema_catalogo.dart';

/// Los estados positivos (entregada, lista, resuelta) con color de rol: el
/// verde fijo de la web (green-700) en lugar del acento, para no confundirse
/// con él.
const Color _positivo = Color(0xFF15803D);

/// Lienzo de dirección, gerencia y empleado en la web (`bg-lienzo`).
const Color _lienzo = Color(0xFFF7F5F2);
const Color _lienzoOscuro = Color(0xFFE7E5E4);

/// Fondo del repartidor y de producción en la web (`bg-gray-50`).
const Color _gris = Color(0xFFF9FAFB);
const Color _grisOscuro = Color(0xFFE5E7EB);

/// El dorado de los paneles (la barra activa del menú en la web).
const Color _dorado = Color(0xFFD4A574);

/// El ámbar de aviso de los paneles (amber-800 en la web): «pendiente»,
/// «Bebidas sin elegir» y los avisos con texto blanco. Da 7.09:1 con
/// blanco y 5.88:1 sobre su tinte; el #B8894F de «Pier Clásico» daba
/// 3.12:1.
const Color _doradoOscuro = Color(0xFF92400E);
const Color _doradoClaro = Color(0xFFE8C9A0);

/// Empleado: oliva (acento #556332 y menú #404B26 en la web).
const PaletaPier paletaEmpleado = PaletaPier(
  verde: Color(0xFF556332),
  verdeOscuro: Color(0xFF404B26),
  verdeClaro: Color(0xFF889E52),
  dorado: _dorado,
  doradoOscuro: _doradoOscuro,
  doradoClaro: _doradoClaro,
  arena: _lienzo,
  arenaOscuro: _lienzoOscuro,
  positivo: _positivo,
);

/// Gerencia: azul marino (#1A2744 en el acento y en el menú de la web).
const PaletaPier paletaGerencia = PaletaPier(
  verde: Color(0xFF1A2744),
  verdeOscuro: Color(0xFF1A2744),
  verdeClaro: Color(0xFF33507E),
  dorado: _dorado,
  doradoOscuro: _doradoOscuro,
  doradoClaro: _doradoClaro,
  arena: _lienzo,
  arenaOscuro: _lienzoOscuro,
  positivo: _positivo,
);

/// Dirección general: morado (acento #2D1B4E y menú #21133A en la web).
const PaletaPier paletaDireccion = PaletaPier(
  verde: Color(0xFF2D1B4E),
  verdeOscuro: Color(0xFF21133A),
  verdeClaro: Color(0xFF7A60A9),
  dorado: _dorado,
  doradoOscuro: _doradoOscuro,
  doradoClaro: _doradoClaro,
  arena: _lienzo,
  arenaOscuro: _lienzoOscuro,
  positivo: _positivo,
);

/// Hornos: naranja. #C2410C (5.18:1 con blanco) en todo lo que lleva texto
/// blanco; la web usa #EA580C, que no llega a 4.5:1. Sin el morado de
/// dirección que hoy le toca en la web.
const PaletaPier paletaHornos = PaletaPier(
  verde: Color(0xFFC2410C),
  verdeOscuro: Color(0xFF9A3412),
  verdeClaro: Color(0xFFF97316),
  dorado: _dorado,
  doradoOscuro: _doradoOscuro,
  doradoClaro: _doradoClaro,
  arena: _gris,
  arenaOscuro: _grisOscuro,
  positivo: _positivo,
);

/// Decoración: rosa. #DB2777 (4.60:1 con blanco) en todo lo que lleva texto
/// blanco, no #EC4899 (3.53:1).
const PaletaPier paletaDecoracion = PaletaPier(
  verde: Color(0xFFDB2777),
  verdeOscuro: Color(0xFFBE185D),
  verdeClaro: Color(0xFFEC4899),
  dorado: _dorado,
  doradoOscuro: _doradoOscuro,
  doradoClaro: _doradoClaro,
  arena: _gris,
  arenaOscuro: _grisOscuro,
  positivo: _positivo,
);

/// Repartidor: azul marino con ámbar. El ámbar con texto blanco va en
/// #B45309 (doradoOscuro, 5.02:1); #D97706 (dorado) solo en detalles sin
/// texto; #F59E0B (2.15:1 sobre blanco) en nada.
const PaletaPier paletaRepartidor = PaletaPier(
  verde: Color(0xFF1A2744),
  verdeOscuro: Color(0xFF1A2744),
  verdeClaro: Color(0xFF33507E),
  dorado: Color(0xFFD97706),
  doradoOscuro: Color(0xFFB45309),
  doradoClaro: Color(0xFFFDE68A),
  arena: _gris,
  arenaOscuro: _grisOscuro,
  positivo: _positivo,
);

/// Las paletas de los paneles, para saber si la que se ve es de un rol.
const List<PaletaPier> paletasDeRol = [
  paletaEmpleado,
  paletaGerencia,
  paletaDireccion,
  paletaHornos,
  paletaDecoracion,
  paletaRepartidor,
];

/// La paleta fija del [rol] del backend, o null si va con la temporada
/// (cliente o sin sesión).
PaletaPier? paletaDeRol(String? rol) => switch (rol) {
      'empleado' => paletaEmpleado,
      'gerencia' => paletaGerencia,
      'direccion_general' => paletaDireccion,
      'hornos' => paletaHornos,
      'decoracion' => paletaDecoracion,
      'repartidor' => paletaRepartidor,
      _ => null,
    };

/// El nombre del [rol] que se ve en el encabezado, o null si no tiene
/// panel propio.
String? nombreDeRol(String? rol) => switch (rol) {
      'empleado' => 'Empleado',
      'gerencia' => 'Gerencia',
      'direccion_general' => 'Dirección general',
      'hornos' => 'Hornos',
      'decoracion' => 'Decoración',
      'repartidor' => 'Repartidor',
      _ => null,
    };
