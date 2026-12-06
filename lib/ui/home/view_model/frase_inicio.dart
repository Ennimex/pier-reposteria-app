// lib/ui/home/view_model/frase_inicio.dart
//
// Elige la frase del renglón bajo el saludo del Inicio con las listas de
// lib/config/frases_inicio.dart: en una fecha especial, una de esa fecha; si
// no, una de la parte del día o de la temporada que manda el servidor. Nunca
// la misma de la vez anterior.
import 'dart:math';

import 'package:pier_reposteria/config/frases_inicio.dart';

enum ParteDelDia { manana, tarde, noche }

/// La parte del día de [ahora] (hora del teléfono).
ParteDelDia parteDelDia(DateTime ahora) {
  final hora = ahora.hour;
  if (hora >= empiezaManana && hora < empiezaTarde) return ParteDelDia.manana;
  if (hora >= empiezaTarde && hora < empiezaNoche) return ParteDelDia.tarde;
  return ParteDelDia.noche;
}

/// La fecha especial de [ahora], o null si es un día cualquiera.
FechaEspecial? fechaEspecialDe(DateTime ahora) {
  for (final fecha in fechasEspeciales) {
    if (fecha.contiene(ahora)) return fecha;
  }
  return null;
}

/// Las frases que tocan en [ahora] con la [temporada] (id de
/// tema_catalogo.dart; «normal» o una que no tenga frases suma nada).
List<String> frasesPosibles(DateTime ahora, {required String temporada}) {
  final fecha = fechaEspecialDe(ahora);
  if (fecha != null) return fecha.frases;
  final delHorario = switch (parteDelDia(ahora)) {
    ParteDelDia.manana => frasesManana,
    ParteDelDia.tarde => frasesTarde,
    ParteDelDia.noche => frasesNoche,
  };
  return [...delHorario, ...?frasesPorTemporada[temporada]];
}

/// El grupo de frases que toca en [ahora] con la [temporada]: la fecha
/// especial o la parte del día con la temporada (una sin frases cuenta como
/// «normal»). Mientras no cambie, la frase que se ve sigue valiendo.
String grupoDeFrases(DateTime ahora, {required String temporada}) {
  final fecha = fechaEspecialDe(ahora);
  if (fecha != null) return 'fecha: ${fecha.nombre}';
  final conFrases =
      frasesPorTemporada.containsKey(temporada) ? temporada : 'normal';
  return '${parteDelDia(ahora).name} con $conFrases';
}

/// Una de las [frasesPosibles], al azar, que no sea la [anterior].
String elegirFraseInicio(
  DateTime ahora, {
  required String temporada,
  String? anterior,
  Random? azar,
}) {
  final posibles = frasesPosibles(ahora, temporada: temporada);
  final nuevas = posibles.where((frase) => frase != anterior).toList();
  final opciones = nuevas.isEmpty ? posibles : nuevas;
  return opciones[(azar ?? Random()).nextInt(opciones.length)];
}
