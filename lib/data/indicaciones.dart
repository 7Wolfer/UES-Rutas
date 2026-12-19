import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'campus_geo.dart';
import 'geo.dart';
import 'models.dart';
import 'routing.dart';

/// Indicaciones paso a paso: giros agrupados y referencias a edificios.
///
/// Reglas (ver tarea del Roadmap):
/// - la polilínea se simplifica con Douglas–Peucker a 3 m;
/// - giros menores a 35° no cuentan; 35–60° son ligeros; 60–135° son giros y
///   más de 135° es media vuelta;
/// - los giros separados menos de 12 m se agrupan en uno solo;
/// - cada maniobra se ancla al edificio más cercano a ≤15 m ("junto al …");
/// - escaleras y rampas no dicen si suben o bajan (el grafo no tiene alturas);
/// - la llegada indica de qué lado queda el edificio.
const double toleranciaSimplificacionM = 3;
const double separacionGiroM = 12;
const double giroLigeroGrados = 35;
const double giroFuerteGrados = 60;
const double giroVueltaGrados = 135;
const double radioReferenciaM = 15;
const double _tramoMinimoM = 8;

bool _especial(TipoArista t) =>
    t == TipoArista.escalera ||
    t == TipoArista.rampa ||
    t == TipoArista.elevador;

class _Giro {
  _Giro(this.indice, this.grados);
  final int indice;
  double grados;
}

String _metros(double m) => '${m.round()} m';

/// Genera las indicaciones de una ruta ya calculada. Los pasos con
/// `distanciaM` suman la distancia de la polilínea (sin el tramo de llegada
/// externa, que va aparte).
List<PasoRuta> generarIndicaciones(
  RutaCalculada r, {
  required Lugar origen,
  required Lugar destino,
  required CampusGeo geo,
}) {
  if (r.sinRuta || r.puntos.length < 2) return const [];
  final llegada = r.llegadaExterna;
  final pasos = <PasoRuta>[
    if (llegada == null)
      PasoRuta(Icons.trip_origin, 'Sales de ${origen.nombre}')
    else
      PasoRuta(Icons.directions_car,
          'Llega al campus por el ${llegada.acceso.nombre}',
          distanciaM: llegada.distanciaRecta),
  ];

  final xy = [for (final p in r.puntos) geo.geo.aXY(p)];
  final acum = r.acumulado.length == xy.length
      ? r.acumulado
      : [for (final d in acumulados(xy)) d];
  final tipos = r.tipos.length == xy.length - 1
      ? r.tipos
      : List<TipoArista>.filled(xy.length - 1, TipoArista.exterior);
  final n = tipos.length;

  var marca = 0.0; // distancia acumulada hasta el último paso emitido
  var ultimoRumbo = rumbo(xy[0], xy[1]);

  String? referencia(PuntoXY p) {
    final e = geo.edificioCercano(p, radio: radioReferenciaM);
    if (e == null) return null;
    return e.lugar.nombre;
  }

  void sigue(double hasta) {
    final d = hasta - marca;
    if (d > _tramoMinimoM) {
      pasos.add(
          PasoRuta(Icons.straight, 'Sigue recto ${_metros(d)}', distanciaM: d));
      marca = hasta;
    }
  }

  void maniobra(_Giro g) {
    final derecha = g.grados > 0;
    final a = g.grados.abs();
    final (icono, verbo) = a >= giroVueltaGrados
        ? (Icons.u_turn_left, 'Da media vuelta')
        : a >= giroFuerteGrados
            ? (
                derecha ? Icons.turn_right : Icons.turn_left,
                'Gira a la ${derecha ? 'derecha' : 'izquierda'}'
              )
            : (
                derecha ? Icons.turn_slight_right : Icons.turn_slight_left,
                'Gira ligeramente a la ${derecha ? 'derecha' : 'izquierda'}'
              );
    final d = acum[g.indice] - marca;
    final ref = referencia(xy[g.indice]);
    final lugar = ref == null ? '' : ' junto al $ref';
    final texto = d >= _tramoMinimoM
        ? 'Sigue ${_metros(d)} y ${verbo[0].toLowerCase()}${verbo.substring(1)}$lugar'
        : '$verbo$lugar';
    pasos.add(PasoRuta(icono, texto, distanciaM: d));
    marca = acum[g.indice];
  }

  void corrida(int i, int j) {
    final idx = [
      for (final k
          in douglasPeucker(xy.sublist(i, j + 1), toleranciaSimplificacionM))
        k + i
    ];
    final giros = <_Giro>[];
    for (var k = 1; k < idx.length - 1; k++) {
      final a = idx[k - 1], b = idx[k], c = idx[k + 1];
      final ang = difAngular(rumbo(xy[b], xy[c]), rumbo(xy[a], xy[b]));
      if (giros.isNotEmpty &&
          acum[b] - acum[giros.last.indice] < separacionGiroM) {
        giros.last.grados += ang;
        giros[giros.length - 1] = _Giro(b, giros.last.grados);
      } else {
        giros.add(_Giro(b, ang));
      }
    }
    for (final g in giros) {
      if (g.grados.abs() < giroLigeroGrados) continue;
      maniobra(g);
    }
    // Rumbo con el que sale la corrida, para decir de qué lado queda el final.
    ultimoRumbo = rumbo(xy[idx[idx.length - 2]], xy[idx.last]);
  }

  var i = 0;
  while (i < n) {
    if (_especial(tipos[i])) {
      sigue(acum[i]);
      final (icono, texto) = switch (tipos[i]) {
        TipoArista.escalera => (Icons.stairs_outlined, 'Tomas la escalinata'),
        TipoArista.rampa => (Icons.accessible, 'Tomas la rampa de acceso'),
        _ => (Icons.elevator_outlined, 'Tomas el elevador'),
      };
      final d = acum[i + 1] - marca;
      pasos.add(PasoRuta(icono, texto, distanciaM: d));
      marca = acum[i + 1];
      i++;
      continue;
    }
    var j = i;
    while (j < n && !_especial(tipos[j])) {
      j++;
    }
    corrida(i, j);
    i = j;
  }

  sigue(acum.last);
  final resto = acum.last - marca;

  var lado = '';
  final poli = destino.poligono;
  if (poli != null && poli.length >= 3) {
    final fin = xy.last;
    final centro = centroide([for (final p in poli) geo.geo.aXY(p)]);
    final rad = ultimoRumbo * math.pi / 180;
    final dir = PuntoXY(math.sin(rad), math.cos(rad));
    final lateral = dir.cruz(centro - fin);
    if (lateral.abs() > 2) {
      lado = lateral < 0
          ? '; la entrada queda a tu derecha'
          : '; la entrada queda a tu izquierda';
    } else {
      lado = '; la entrada queda de frente';
    }
  }
  pasos.add(PasoRuta(Icons.place, 'Llegas a ${destino.nombre}$lado',
      distanciaM: resto > 0.001 ? resto : null));
  return pasos;
}
