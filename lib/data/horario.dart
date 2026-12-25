import 'dart:convert';

import 'models.dart';

/// Próxima clase del horario: la clase y el momento en que empieza.
typedef ProximaClase = ({Asignacion clase, DateTime inicio});

/// Clases del horario ordenadas por día y hora.
List<Asignacion> ordenarHorario(Iterable<Asignacion> clases) =>
    clases.toList()
      ..sort((a, b) {
        final c = a.dia.compareTo(b.dia);
        if (c != 0) return c;
        final h = a.horaInicio.compareTo(b.horaInicio);
        return h != 0 ? h : a.minInicio.compareTo(b.minInicio);
      });

/// Próxima clase a partir de [ahora] (incluye la que empieza en este
/// instante; una que ya empezó no cuenta). `null` si el horario está vacío.
ProximaClase? proximaClase(List<Asignacion> clases, DateTime ahora) {
  ProximaClase? mejor;
  for (final c in clases) {
    // Lunes = 1 en Asignacion y en DateTime.weekday.
    var dias = c.dia - ahora.weekday;
    var inicio = DateTime(
        ahora.year, ahora.month, ahora.day + dias, c.horaInicio, c.minInicio);
    if (inicio.isBefore(ahora)) {
      dias += 7;
      inicio = DateTime(
          ahora.year, ahora.month, ahora.day + dias, c.horaInicio, c.minInicio);
    }
    if (mejor == null || inicio.isBefore(mejor.inicio)) {
      mejor = (clase: c, inicio: inicio);
    }
  }
  return mejor;
}

/// Clase que se está impartiendo en [ahora], si la hay.
Asignacion? claseEnCurso(List<Asignacion> clases, DateTime ahora) {
  for (final c in clases) {
    if (c.dia != ahora.weekday) continue;
    final inicio = c.horaInicio * 60 + c.minInicio;
    final fin = c.horaFin * 60 + c.minFin;
    final t = ahora.hour * 60 + ahora.minute;
    if (t >= inicio && t < fin) return c;
  }
  return null;
}

const nombresDia = [
  'Lunes',
  'Martes',
  'Miércoles',
  'Jueves',
  'Viernes',
  'Sábado',
  'Domingo'
];

/// Texto corto de cuánto falta: «en 25 min», «en 2 h 10 min», «mañana»…
String faltaPara(DateTime inicio, DateTime ahora) {
  final d = inicio.difference(ahora);
  if (d.inMinutes < 1) return 'ahora';
  if (d.inMinutes < 60) return 'en ${d.inMinutes} min';
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(inicio.year, inicio.month, inicio.day);
  final dias = dia.difference(hoy).inDays;
  if (dias == 0) {
    final m = d.inMinutes % 60;
    return m == 0 ? 'en ${d.inHours} h' : 'en ${d.inHours} h $m min';
  }
  if (dias == 1) return 'mañana';
  return 'el ${nombresDia[inicio.weekday - 1].toLowerCase()}';
}

/// Serializa el horario para guardarlo en las preferencias.
String codificarHorario(List<Asignacion> clases) =>
    jsonEncode(clases.map((c) => c.toJson()).toList());

/// Lee un horario guardado; ignora entradas dañadas.
List<Asignacion> decodificarHorario(String? json) {
  if (json == null || json.isEmpty) return const [];
  try {
    return [
      for (final e in jsonDecode(json) as List)
        Asignacion.fromJson(e as Map<String, dynamic>)
    ];
  } catch (_) {
    return const [];
  }
}

/// Archivo `.ics` con las clases como eventos semanales repetidos.
///
/// [primeraSemana] es cualquier fecha de la semana en que empieza el
/// periodo; [nombreLugar] traduce el id del lugar a su nombre. Las horas son
/// hora local de Hermosillo (UTC−7 todo el año) y se convierten a UTC.
String generarIcsHorario(
  List<Asignacion> clases, {
  required DateTime primeraSemana,
  String? Function(String lugarId)? nombreLugar,
  DateTime? creado,
}) {
  const desfase = Duration(hours: 7);
  const codigoDia = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];
  String d2(int n) => n.toString().padLeft(2, '0');
  String fmtUtc(DateTime u) => '${u.year}${d2(u.month)}${d2(u.day)}T'
      '${d2(u.hour)}${d2(u.minute)}${d2(u.second)}Z';
  String esc(String s) => s
      .replaceAll(r'\', r'\\')
      .replaceAll(';', r'\;')
      .replaceAll(',', r'\,')
      .replaceAll('\n', r'\n');

  final lunes = DateTime(primeraSemana.year, primeraSemana.month,
          primeraSemana.day - (primeraSemana.weekday - 1));
  final sello = fmtUtc((creado ?? DateTime.now()).toUtc());
  final lineas = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//UES Rutas//Horario//ES',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
  ];
  for (final (i, c) in ordenarHorario(clases).indexed) {
    final dia = DateTime(lunes.year, lunes.month, lunes.day + c.dia - 1);
    final ini =
        DateTime(dia.year, dia.month, dia.day, c.horaInicio, c.minInicio);
    final fin = DateTime(dia.year, dia.month, dia.day, c.horaFin, c.minFin);
    final lugar = nombreLugar?.call(c.lugarId);
    lineas.addAll([
      'BEGIN:VEVENT',
      'UID:clase-$i-${c.dia}-${c.horaInicio}${d2(c.minInicio)}@uesrutas',
      'DTSTAMP:$sello',
      'DTSTART:${fmtUtc(ini.add(desfase))}',
      'DTEND:${fmtUtc(fin.add(desfase))}',
      'RRULE:FREQ=WEEKLY;BYDAY=${codigoDia[c.dia - 1]}',
      'SUMMARY:${esc(c.materia)}',
      if (c.grupo.isNotEmpty) 'DESCRIPTION:Grupo ${esc(c.grupo)}',
      if (lugar != null && lugar.isNotEmpty) 'LOCATION:${esc(lugar)}',
      'END:VEVENT',
    ]);
  }
  lineas.add('END:VCALENDAR');
  return '${lineas.join('\r\n')}\r\n';
}
