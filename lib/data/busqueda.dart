import 'package:flutter/material.dart';

import '../core/brand.dart';
import 'models.dart';

enum TipoResultado { lugar, docente }

@immutable
class ResultadoBusqueda {
  const ResultadoBusqueda({
    required this.tipo,
    required this.id,
    required this.titulo,
    required this.subtitulo,
    required this.icono,
    required this.color,
  });

  final TipoResultado tipo;
  final String id;
  final String titulo;
  final String subtitulo;
  final IconData icono;
  final Color color;
}

/// Quita acentos y pasa a minúsculas para comparar sin diacríticos.
String normaliza(String s) {
  const con = 'áàäâãéèëêíìïîóòöôõúùüûñç';
  const sin = 'aaaaaeeeeiiiiooooouuuunc';
  final b = StringBuffer();
  for (final r in s.toLowerCase().runes) {
    final ch = String.fromCharCode(r);
    final i = con.indexOf(ch);
    b.write(i >= 0 ? sin[i] : ch);
  }
  return b.toString();
}

/// Grupos de sinónimos (ya normalizados). Un término de un grupo encuentra
/// los demás del mismo grupo.
const List<List<String>> _sinonimos = [
  ['bano', 'sanitario', 'wc', 'servicio', 'excusado', 'retrete'],
  ['cafeteria', 'comedor', 'cafe', 'cocina', 'comida', 'restaurante'],
  ['biblioteca', 'libreria', 'libros'],
  ['estacionamiento', 'parking', 'cajon', 'parqueadero'],
  ['oficina', 'administracion', 'cubiculo'],
  ['gimnasio', 'gym', 'deporte'],
  ['laboratorio', 'lab'],
  ['seguridad', 'vigilancia', 'segues'],
  ['entrada', 'acceso', 'puerta'],
  ['elevador', 'ascensor'],
  ['rampa', 'accesibilidad'],
];

/// Palabras de un texto: normalizadas, sin puntuación y en singular.
List<String> _palabras(String s) => normaliza(s)
    .split(RegExp(r'[^a-z0-9]+'))
    .where((w) => w.isNotEmpty)
    .map(_singular)
    .toList();

String _singular(String w) {
  if (w.length > 4 && w.endsWith('es')) return w.substring(0, w.length - 2);
  if (w.length > 3 && w.endsWith('s')) return w.substring(0, w.length - 1);
  return w;
}

/// Distancia de edición (Levenshtein) con corte anticipado por [max].
int _distancia(String a, String b, int max) {
  if ((a.length - b.length).abs() > max) return max + 1;
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    var minFila = cur[0];
    for (var j = 1; j <= b.length; j++) {
      final costo = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      final v = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + costo]
          .reduce((x, y) => x < y ? x : y);
      cur[j] = v;
      if (v < minFila) minFila = v;
    }
    if (minFila > max) return max + 1;
    prev = cur;
  }
  return prev[b.length];
}

int _toleranciaErrores(int largo) => largo >= 8 ? 2 : (largo >= 4 ? 1 : 0);

/// Puntaje de un token de la consulta contra las palabras de un campo:
/// 45 exacta/prefijo, 35 sinónimo, 25 aproximada; -1 si no coincide.
int _puntuaToken(String token, List<String> palabras) {
  final t = _singular(token);
  var mejor = -1;
  final sin = <String>{};
  for (final g in _sinonimos) {
    if (g.contains(t) || g.contains(token)) sin.addAll(g);
  }
  for (final w in palabras) {
    if (w == t || (t.length >= 2 && w.startsWith(t))) return 45;
    if (sin.any((x) => w == x || w.startsWith(x))) {
      if (mejor < 35) mejor = 35;
    } else if (mejor < 25) {
      final tol = _toleranciaErrores(t.length);
      if (tol > 0 && _distancia(t, w, tol) <= tol) mejor = 25;
    }
  }
  return mejor;
}

/// Busca en lugares (edificios, servicios, accesos) y docentes.
///
/// Tolera acentos, plurales, sinónimos (baño = sanitarios = wc) y errores de
/// una o dos letras. Las coincidencias exactas se ordenan primero.
List<ResultadoBusqueda> buscar(CampusData data, String consulta) {
  final q = normaliza(consulta.trim());
  if (q.isEmpty) return const [];
  final tokens = q.split(RegExp(r'[^a-z0-9]+')).where((w) => w.isNotEmpty);

  final scored = <(int, ResultadoBusqueda)>[];

  int puntua(List<String?> campos) {
    var best = -1;
    for (final c in campos) {
      if (c == null || c.isEmpty) continue;
      final n = normaliza(c);
      if (n == q) {
        best = 100;
      } else if (n.startsWith(q) && best < 80) {
        best = 80;
      } else if (n.contains(q) && best < 50) {
        best = 50;
      }
    }
    if (best >= 0) return best;
    // Sin coincidencia literal: palabra por palabra (todas deben coincidir).
    final palabras = [
      for (final c in campos)
        if (c != null && c.isNotEmpty) ..._palabras(c),
    ];
    if (tokens.isEmpty) return -1;
    var total = 0;
    for (final t in tokens) {
      final s = _puntuaToken(t, palabras);
      if (s < 0) return -1;
      total += s;
    }
    return total ~/ tokens.length;
  }

  for (final l in data.lugares) {
    final s = puntua([
      l.nombre,
      l.nombreCorto,
      l.descripcion,
      l.categoria.etiqueta,
    ]);
    if (s >= 0) {
      scored.add((
        s,
        ResultadoBusqueda(
          tipo: TipoResultado.lugar,
          id: l.id,
          titulo: l.nombre,
          subtitulo: l.categoria.etiqueta,
          icono: l.categoria.icono,
          color: l.categoria.color,
        ),
      ));
    }
  }

  for (final d in data.docentes) {
    final materias = d.asignaciones.map((a) => a.materia).toSet().toList();
    final s = puntua([d.nombre, d.departamento, ...materias]);
    if (s >= 0) {
      scored.add((
        s,
        ResultadoBusqueda(
          tipo: TipoResultado.docente,
          id: d.id,
          titulo: d.nombre,
          subtitulo: d.departamento,
          icono: Icons.person_outline,
          color: UesBrand.naranjaOscuro,
        ),
      ));
    }
  }

  scored.sort((a, b) {
    final byScore = b.$1.compareTo(a.$1);
    return byScore != 0 ? byScore : a.$2.titulo.compareTo(b.$2.titulo);
  });
  return scored.map((e) => e.$2).toList();
}
