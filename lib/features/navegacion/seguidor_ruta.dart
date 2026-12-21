import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../data/geo.dart';
import '../../data/models.dart';
import '../../services/posicion/lectura_posicion.dart';

/// Resultado de procesar una lectura de posición sobre la ruta.
@immutable
class EstadoSeguimiento {
  const EstadoSeguimiento({
    required this.avanceM,
    required this.restanteM,
    required this.distanciaARutaM,
    required this.indiceTramo,
    required this.puntoEnRuta,
    required this.desviado,
    required this.llego,
  });

  /// Metros recorridos sobre la ruta (proyección de la posición).
  final double avanceM;

  /// Metros que faltan hasta el final de la ruta.
  final double restanteM;

  /// Distancia lateral de la lectura a la ruta.
  final double distanciaARutaM;

  /// Tramo de la polilínea (`puntos[i]` → `puntos[i+1]`) donde va la persona.
  final int indiceTramo;

  /// Posición proyectada sobre la ruta (para dibujar el marcador pegado a ella).
  final Punto puntoEnRuta;

  /// Se confirmó que la persona se salió de la ruta (hay que recalcular).
  final bool desviado;

  /// La persona llegó al destino.
  final bool llego;
}

/// Sigue a una persona sobre una ruta ya calculada. Es una clase pura: no
/// toca GPS, reloj ni interfaz; solo recibe lecturas y devuelve el estado.
///
/// - **Avance**: proyecta la lectura sobre la polilínea buscando solo en una
///   ventana alrededor del avance actual, así una ruta que pasa cerca de sí
///   misma no hace "saltar" al seguidor a otro tramo.
/// - **Desvío**: la lectura está fuera de la ruta más de
///   `clamp(max(15, 1.5·precisión), 15, 40)` m durante 3 lecturas seguidas y
///   al menos 5 s, o 2 lecturas seguidas a más de 60 m. Un pico aislado no cuenta.
/// - **Llegada**: cerca de la entrada (o dentro del polígono del destino) y
///   con la ruta casi recorrida.
class SeguidorRuta {
  SeguidorRuta({
    required List<Punto> puntos,
    this.entrada,
    List<Punto>? poligonoDestino,
    this.radioLlegadaM = 12,
    this.ventanaAtrasM = 15,
    this.ventanaAdelanteM = 80,
  })  : assert(puntos.length >= 2, 'La ruta necesita al menos dos puntos'),
        _geo = GeoLocal(puntos.first),
        _puntos = puntos {
    _xy = [for (final p in puntos) _geo.aXY(p)];
    _acum = acumulados(_xy);
    if (poligonoDestino != null && poligonoDestino.length >= 3) {
      _poligono = [for (final p in poligonoDestino) _geo.aXY(p)];
    }
  }

  /// Punto de entrada del destino; si falta se usa el final de la ruta.
  final Punto? entrada;
  final double radioLlegadaM;
  final double ventanaAtrasM;
  final double ventanaAdelanteM;

  final GeoLocal _geo;
  final List<Punto> _puntos;
  late final List<PuntoXY> _xy;
  late final Float64List _acum;
  List<PuntoXY>? _poligono;

  double _avance = 0;
  int _fuera = 0;
  int _muyFuera = 0;
  DateTime? _desdeFuera;
  bool _desviado = false;
  bool _llego = false;

  double get largoTotalM => _acum.last;

  /// Umbral de desvío para una precisión dada.
  static double umbralDesvioM(double precisionM) =>
      math.max(15.0, 1.5 * precisionM).clamp(15.0, 40.0);

  /// Reinicia el seguimiento (p. ej. tras un recálculo se crea otro seguidor).
  void reiniciar() {
    _avance = 0;
    _fuera = _muyFuera = 0;
    _desdeFuera = null;
    _desviado = _llego = false;
  }

  EstadoSeguimiento procesar(LecturaPosicion l) {
    final p = _geo.latLngAXY(l.lat, l.lng);
    final desde = math.max(0.0, _avance - ventanaAtrasM);
    final hasta = _avance + ventanaAdelanteM;

    var mejorD = double.infinity;
    var mejorS = _avance;
    var mejorI = _tramoEn(_avance);
    var mejorQ = puntoEnDistancia(_xy, _acum, _avance);
    for (var i = 0; i < _xy.length - 1; i++) {
      if (_acum[i + 1] < desde) continue;
      if (_acum[i] > hasta) break;
      final pr = proyectarEnSegmento(p, _xy[i], _xy[i + 1]);
      final s = _acum[i] + (_acum[i + 1] - _acum[i]) * pr.t;
      if (s < desde || s > hasta) continue;
      if (pr.distancia < mejorD) {
        mejorD = pr.distancia;
        mejorS = s;
        mejorI = i;
        mejorQ = pr.punto;
      }
    }
    if (mejorD == double.infinity) mejorD = p.distanciaA(mejorQ);

    final umbral = umbralDesvioM(l.precisionM);
    if (mejorD > umbral) {
      _fuera++;
      _desdeFuera ??= l.momento;
    } else {
      _fuera = 0;
      _desdeFuera = null;
    }
    _muyFuera = mejorD > 60 ? _muyFuera + 1 : 0;

    if (mejorD <= umbral) _avance = math.max(_avance, mejorS);

    final lleva = _desdeFuera == null
        ? Duration.zero
        : l.momento.difference(_desdeFuera!);
    _desviado =
        (_fuera >= 3 && lleva >= const Duration(seconds: 5)) || _muyFuera >= 2;

    if (!_desviado && !_llego) _llego = _verificarLlegada(p, l);

    return EstadoSeguimiento(
      avanceM: _avance,
      restanteM: math.max(0, _acum.last - _avance),
      distanciaARutaM: mejorD,
      indiceTramo: mejorI,
      puntoEnRuta: _geo.aPunto(mejorQ),
      desviado: _desviado,
      llego: _llego,
    );
  }

  bool _verificarLlegada(PuntoXY p, LecturaPosicion l) {
    // La ruta debe estar casi recorrida: evita "llegar" al pasar junto al
    // destino al inicio de una ruta que vuelve sobre sí misma.
    if (_acum.last - _avance > 25) return false;
    final dentro = _poligono != null && puntoEnPoligono(p, _poligono!);
    final meta = entrada != null ? _geo.aXY(entrada!) : _xy.last;
    final radio = math.max(radioLlegadaM, math.min(l.precisionM, 25.0));
    return dentro || p.distanciaA(meta) <= radio;
  }

  int _tramoEn(double s) {
    var i = 0;
    while (i < _xy.length - 2 && _acum[i + 1] < s) {
      i++;
    }
    return i;
  }

  /// Puntos originales de la ruta (solo lectura).
  List<Punto> get puntos => List.unmodifiable(_puntos);
}
