import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

/// Evento del campus (conferencia, feria, torneo…).
///
/// Las fechas se guardan como hora local del campus (Hermosillo, sin horario
/// de verano: UTC−7 todo el año).
@immutable
class Evento {
  const Evento({
    required this.id,
    required this.titulo,
    required this.descripcion,
    required this.inicio,
    required this.fin,
    required this.lugarId,
    this.ficticio = false,
  });

  /// Diferencia fija de Hermosillo respecto a UTC.
  static const int horasDesfaseUtc = 7;

  final String id;
  final String titulo;
  final String descripcion;
  final DateTime inicio;
  final DateTime fin;
  final String lugarId;

  /// `true` para eventos de ejemplo (se muestran con la etiqueta «Ejemplo»).
  final bool ficticio;

  factory Evento.fromJson(Map<String, dynamic> j) => Evento(
        id: j['id'] as String,
        titulo: j['titulo'] as String,
        descripcion: (j['descripcion'] as String?) ?? '',
        inicio: DateTime.parse(j['inicio'] as String),
        fin: DateTime.parse(j['fin'] as String),
        lugarId: j['lugarId'] as String,
        ficticio: (j['ficticio'] as bool?) ?? false,
      );

  /// ¿Cae en el mismo día que [ahora]?
  bool esDe(DateTime ahora) =>
      inicio.year == ahora.year &&
      inicio.month == ahora.month &&
      inicio.day == ahora.day;
}

Future<List<Evento>> cargarEventos() async {
  final raw = await rootBundle.loadString('assets/seed/eventos.json');
  return parsearEventos(raw);
}

List<Evento> parsearEventos(String json) => (jsonDecode(json) as List)
    .map((e) => Evento.fromJson(e as Map<String, dynamic>))
    .toList()
  ..sort((a, b) => a.inicio.compareTo(b.inicio));

/// Eventos que aún no terminan (de hoy en adelante), del más próximo al más
/// lejano. Si hay de hoy, aparecen primero.
List<Evento> eventosVigentes(List<Evento> todos, DateTime ahora) =>
    todos.where((e) => e.fin.isAfter(ahora)).toList()
      ..sort((a, b) => a.inicio.compareTo(b.inicio));

/// Fecha legible: «lunes 18 de enero · 9:00–11:00».
String fechaEventoLegible(Evento e) {
  const dias = [
    'lunes',
    'martes',
    'miércoles',
    'jueves',
    'viernes',
    'sábado',
    'domingo'
  ];
  const meses = [
    'enero',
    'febrero',
    'marzo',
    'abril',
    'mayo',
    'junio',
    'julio',
    'agosto',
    'septiembre',
    'octubre',
    'noviembre',
    'diciembre'
  ];
  String hhmm(DateTime d) => '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
  final i = e.inicio;
  return '${dias[i.weekday - 1]} ${i.day} de ${meses[i.month - 1]}'
      ' · ${hhmm(i)}–${hhmm(e.fin)}';
}

/// Genera el contenido de un archivo `.ics` (iCalendar, RFC 5545) del evento.
///
/// [lugar] es el nombre del sitio; [creado] fija la marca de tiempo (útil en
/// pruebas).
String generarIcs(Evento e, {String? lugar, DateTime? creado}) {
  String d2(int n) => n.toString().padLeft(2, '0');
  String fmtUtc(DateTime u) => '${u.year}${d2(u.month)}${d2(u.day)}T'
      '${d2(u.hour)}${d2(u.minute)}${d2(u.second)}Z';
  String utc(DateTime local) =>
      fmtUtc(local.add(const Duration(hours: Evento.horasDesfaseUtc)));

  String esc(String s) => s
      .replaceAll(r'\', r'\\')
      .replaceAll(';', r'\;')
      .replaceAll(',', r'\,')
      .replaceAll('\r\n', r'\n')
      .replaceAll('\n', r'\n');

  // Las líneas de más de 75 octetos se pliegan con CRLF + espacio.
  String plegar(String linea) {
    final bytes = utf8.encode(linea);
    if (bytes.length <= 75) return linea;
    final out = StringBuffer();
    var actual = StringBuffer();
    var largo = 0;
    for (final r in linea.runes) {
      final c = String.fromCharCode(r);
      final n = utf8.encode(c).length;
      if (largo + n > 74) {
        out.write('$actual\r\n ');
        actual = StringBuffer();
        largo = 0;
      }
      actual.write(c);
      largo += n;
    }
    out.write(actual);
    return out.toString();
  }

  final ahora = creado ?? DateTime.now().toUtc();
  final sello = fmtUtc(ahora.toUtc());
  final lineas = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//UES Rutas//Eventos//ES',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'BEGIN:VEVENT',
    'UID:${e.id}@uesrutas',
    'DTSTAMP:$sello',
    'DTSTART:${utc(e.inicio)}',
    'DTEND:${utc(e.fin)}',
    'SUMMARY:${esc(e.titulo)}',
    if (e.descripcion.isNotEmpty) 'DESCRIPTION:${esc(e.descripcion)}',
    if (lugar != null && lugar.isNotEmpty) 'LOCATION:${esc(lugar)}',
    'END:VEVENT',
    'END:VCALENDAR',
  ];
  return '${lineas.map(plegar).join('\r\n')}\r\n';
}
