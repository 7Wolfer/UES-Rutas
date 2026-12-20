import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/data/geo.dart';
import 'package:ues_rutas/data/indice_espacial.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/services/posicion/filtro_posicion.dart';
import 'package:ues_rutas/services/posicion/lectura_posicion.dart';

const _origen = Punto(29.0, -110.9);
final _geo = GeoLocal(_origen);
final _t0 = DateTime.utc(2026, 1, 1, 12);

LecturaPosicion _lec(double x, double y, int seg, {double prec = 8}) {
  final p = _geo.aPunto(PuntoXY(x, y));
  return LecturaPosicion(
      lat: p.lat,
      lng: p.lng,
      precisionM: prec,
      momento: _t0.add(Duration(seconds: seg)));
}

PuntoXY _xy(LecturaPosicion l) => _geo.latLngAXY(l.lat, l.lng);

void main() {
  test('el Kalman reduce el error de una caminata con ruido', () {
    final f = FiltroPosicion(geo: _geo);
    final rnd = math.Random(7);
    var errCrudo = 0.0, errFiltrado = 0.0;
    const n = 60;
    for (var i = 0; i < n; i++) {
      final real = PuntoXY(1.4 * i, 0);
      final ruido =
          PuntoXY((rnd.nextDouble() - .5) * 12, (rnd.nextDouble() - .5) * 12);
      final lec = _lec(real.x + ruido.x, real.y + ruido.y, i);
      final out = f.procesar(lec);
      if (i >= 10) {
        errCrudo += ruido.norma;
        errFiltrado += _xy(out).distanciaA(real);
      }
    }
    expect(errFiltrado, lessThan(errCrudo * 0.7));
  });

  test('un salto grande tras una pausa larga reinicia el filtro', () {
    final f = FiltroPosicion(geo: _geo);
    f.procesar(_lec(0, 0, 0));
    final out = f.procesar(_lec(200, 0, 120));
    expect(_xy(out).x, closeTo(200, 0.5));
  });

  test('ajusta a la red peatonal si está cerca y no si está lejos', () {
    // Una sola arista de (0,0) a (100,0).
    final ind = IndiceEspacial(
      x: Float64List.fromList([0, 100]),
      y: Float64List.fromList([0, 0]),
      aristaA: Int32List.fromList([0]),
      aristaB: Int32List.fromList([1]),
    );
    final cerca =
        FiltroPosicion(geo: _geo, indice: ind).procesar(_lec(50, 5, 0));
    expect(_xy(cerca).y, closeTo(0, 0.01));
    expect(_xy(cerca).x, closeTo(50, 0.5));
    final lejos =
        FiltroPosicion(geo: _geo, indice: ind).procesar(_lec(50, 40, 0));
    expect(_xy(lejos).y, closeTo(40, 0.5));
  });
}
