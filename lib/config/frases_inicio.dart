// lib/config/frases_inicio.dart
//
// Las frases del renglón que va bajo el saludo del Inicio («Hola, Ana» o
// «Bienvenido»). Todas viven aquí para cambiarlas en un solo lugar; quién
// elige cuál está en lib/ui/home/view_model/frase_inicio.dart.
//
// Cuáles tocan:
// 1. En una fecha especial (calendario del teléfono), solo las de esa fecha.
// 2. Si no, las de la parte del día junto con las de la temporada que manda
//    el servidor (la que eligió Dirección o la del calendario en modo
//    automático). «Pier Clásico» no tiene frases: solo van las del horario.
// Nunca sale la misma frase dos veces seguidas. Con la app abierta, la frase
// cambia al volver a ella, al recargar o al llegar la temporada, pero solo si
// ya toca otro grupo (otra parte del día, otra fecha u otra temporada).
//
// Al cambiarlas (las pruebas de test/unitarias/inicio/ lo revisan):
// - 30 caracteres o menos, con espacios y signos. Terminan en punto o son
//   pregunta con ¿?; sin admiraciones ni emojis.
// - Nada que la tienda no tenga: ni envíos, ni descuentos, ni productos que
//   no estén en el catálogo (no hay rosca ni pan de muerto). La app toma
//   pedidos desde mañana y de noche la tienda cierra: nada de «pide ya».
// - Las de temporada sirven cualquier día de su rango (tema_catalogo.dart) y
//   a cualquier hora, porque se mezclan con las de mañana, tarde y noche.
// - Las de fecha son saludos que quedan bien también bajo «Hola, Juan».
// - Al menos 2 por grupo, para no repetir la de la vez anterior.

/// A qué hora empieza cada parte del día (hora del teléfono). La noche sigue
/// hasta las 4:59.
const int empiezaManana = 5;
const int empiezaTarde = 12;
const int empiezaNoche = 19;

/// De 5:00 a 11:59.
const List<String> frasesManana = [
  'Buenos días. ¿Ya desayunaste?',
  '¿Ya tomaste tu café?',
  'El café sabe mejor con pan.',
];

/// De 12:00 a 18:59.
const List<String> frasesTarde = [
  '¿Ya comiste? Falta el postre.',
  '¿Se antoja un frappé?',
  'A media tarde, un cafecito.',
];

/// De 19:00 a 4:59.
const List<String> frasesNoche = [
  'Buenas noches. ¿Cómo te fue?',
  '¿Algún festejo en puerta?',
  '¿Qué se te antoja para mañana?',
];

/// Por temporada, con el id de tema_catalogo.dart.
const Map<String, List<String>> frasesPorTemporada = {
  // 1 al 7 de enero.
  'dia-reyes': [
    'Feliz año.',
    'En Reyes, la mesa se comparte.',
  ],
  // 1 al 15 de febrero.
  'san-valentin': [
    'Un cheesecake para dos.',
    'Galletas para tus amigos.',
  ],
  // 1 al 15 de mayo.
  'dia-madres': [
    '¿Qué postre le gusta a mamá?',
    'Un café con mamá, sin prisa.',
  ],
  // 8 al 22 de junio.
  'dia-padre': [
    'A papá también le toca pastel.',
    'Para papá, un doble chocolate.',
  ],
  // Septiembre.
  'fiestas-patrias': [
    'Un chocoflan para la fiesta.',
    '¿Postre para el convivio?',
  ],
  // 20 de octubre al 3 de noviembre.
  'xantolo': [
    'Algo dulce para la ofrenda.',
    '¿Recibes visitas en Xantolo?',
  ],
  // 1 al 26 de diciembre.
  'navidad': [
    '¿Te tocó llevar el pastel?',
    '¿Viene familia de fuera?',
  ],
  // 16 de marzo al 30 de abril.
  'primavera': [
    '¿Ya pegó el calor?',
    'El matcha frío cae bien.',
  ],
  // Julio y agosto.
  'verano': [
    'Lluvia y pan dulce, buen plan.',
    'Un chai frío para el bochorno.',
  ],
  // 27 de diciembre al 31 de enero.
  'invierno': [
    'Si hay chipi chipi, un latte.',
    'Una tisana para el frío.',
  ],
};

/// Las fechas especiales, todo el día.
const List<FechaEspecial> fechasEspeciales = [
  FechaEspecial(
    nombre: 'Día de Reyes',
    desde: (mes: 1, dia: 6),
    hasta: (mes: 1, dia: 6),
    frases: [
      'Feliz Día de Reyes.',
      '¿Qué te trajeron los Reyes?',
    ],
  ),
  FechaEspecial(
    nombre: '14 de febrero',
    desde: (mes: 2, dia: 14),
    hasta: (mes: 2, dia: 14),
    frases: [
      'Feliz 14 de febrero.',
      '¿Con quién celebras hoy?',
    ],
  ),
  FechaEspecial(
    nombre: '10 de mayo',
    desde: (mes: 5, dia: 10),
    hasta: (mes: 5, dia: 10),
    frases: [
      'Un abrazo a todas las mamás.',
      'Hoy la que manda es mamá.',
    ],
  ),
  // En la Huasteca, Xantolo empieza el 31 de octubre.
  FechaEspecial(
    nombre: 'Día de Muertos',
    desde: (mes: 10, dia: 31),
    hasta: (mes: 11, dia: 2),
    frases: [
      'Hoy recordamos a los nuestros.',
      '¿Cómo quedó tu altar?',
      'Feliz Xantolo.',
    ],
  ),
];

/// Una fecha especial: del día [desde] al día [hasta], dentro del mismo año.
class FechaEspecial {
  const FechaEspecial({
    required this.nombre,
    required this.desde,
    required this.hasta,
    required this.frases,
  });

  final String nombre;
  final ({int mes, int dia}) desde;
  final ({int mes, int dia}) hasta;
  final List<String> frases;

  /// ¿[fecha] cae entre [desde] y [hasta]? La hora no importa.
  bool contiene(DateTime fecha) {
    final dia = fecha.month * 100 + fecha.day;
    return dia >= desde.mes * 100 + desde.dia &&
        dia <= hasta.mes * 100 + hasta.dia;
  }
}
