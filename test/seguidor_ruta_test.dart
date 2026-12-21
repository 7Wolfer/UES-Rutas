import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/data/geo.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/features/navegacion/seguidor_ruta.dart';
import 'package:ues_rutas/services/posicion/lectura_posicion.dart';

const _origen = Punto(29.0, -110.9);
final _geo = GeoLocal(_origen);
final _t0 = DateTime.utc(2026, 1, 1, 12);

Punto _p(double x, double y) => _geo.aPunto(PuntoXY(x, y));

LecturaPosicion _lec(double x, double y, int seg, {double prec = 5}) {
  final p = _p(x, y);
  return LecturaPosicion(
      lat: p.lat,
      lng: p.lng,
      precisionM: prec,
      momento: _t0.add(Duration(seconds: seg)));
}

/// Ruta en L: 100 m al este y luego 100 m al norte.
SeguidorRuta _seguidor({List<Punto>? poligono}) => SeguidorRuta(
    puntos: [_p(0, 0), _p(100, 0), _p(100, 100)], poligonoDestino: poligono);

void main() {
  test('el avance sigue a la persona sobre la ruta', () {
    final s = _seguidor();
    var e = s.procesar(_lec(30, 2, 0));
    expect(e.avanceM, closeTo(30, 0.5));
    s.procesar(_lec(90, 0, 5));
    e = s.procesar(_lec(100, 40, 10));
    expect(e.avanceM, closeTo(140, 0.5));
    expect(e.restanteM, closeTo(60, 0.5));
    expect(e.indiceTramo, 1);
    expect(e.desviado, isFalse);
  });

  test('un pico aislado de 25 m no dispara desvío', () {
    final s = _seguidor();
    s.procesar(_lec(20, 0, 0));
    var e = s.procesar(_lec(30, 25, 1));
    expect(e.desviado, isFalse);
    e = s.procesar(_lec(40, 0, 2));
    expect(e.desviado, isFalse);
    e = s.procesar(_lec(50, 25, 3));
    e = s.procesar(_lec(60, 25, 4));
    expect(e.desviado, isFalse, reason: 'se reinició al volver a la ruta');
  });

  test('un desvío real (3 lecturas, 5 s) se detecta', () {
    final s = _seguidor();
    s.procesar(_lec(20, 0, 0));
    expect(s.procesar(_lec(30, 30, 1)).desviado, isFalse);
    expect(s.procesar(_lec(35, 32, 4)).desviado, isFalse);
    expect(s.procesar(_lec(40, 35, 7)).desviado, isTrue);
  });

  test('con mala precisión el umbral sube y tolera más', () {
    expect(SeguidorRuta.umbralDesvioM(5), 15);
    expect(SeguidorRuta.umbralDesvioM(20), 30);
    expect(SeguidorRuta.umbralDesvioM(100), 40);
    final s = _seguidor();
    s.procesar(_lec(20, 0, 0, prec: 25));
    for (var i = 1; i <= 4; i++) {
      expect(
          s.procesar(_lec(20 + i * 5, 30, i * 3, prec: 25)).desviado, isFalse);
    }
  });

  test('dos lecturas a más de 60 m disparan desvío de inmediato', () {
    final s = _seguidor();
    s.procesar(_lec(20, 0, 0));
    expect(s.procesar(_lec(30, 70, 1)).desviado, isFalse);
    expect(s.procesar(_lec(30, 75, 2)).desviado, isTrue);
  });

  test('llegada por cercanía a la entrada', () {
    final s = _seguidor();
    s.procesar(_lec(60, 0, 0));
    s.procesar(_lec(100, 10, 1));
    var e = s.procesar(_lec(100, 60, 5));
    expect(e.llego, isFalse);
    e = s.procesar(_lec(100, 95, 10));
    expect(e.llego, isTrue);
  });

  test('llegada por polígono del destino', () {
    final s = _seguidor(poligono: [
      _p(90, 80),
      _p(110, 80),
      _p(110, 120),
      _p(90, 120),
    ]);
    s.procesar(_lec(60, 0, 0));
    s.procesar(_lec(100, 10, 1));
    expect(s.procesar(_lec(100, 40, 3)).llego, isFalse);
    s.procesar(_lec(100, 70, 6));
    expect(s.procesar(_lec(100, 82, 9)).llego, isTrue);
  });

  test('una ruta que pasa cerca de sí misma no salta de tramo', () {
    // Ida 100 m al este, vuelta por 6 m más al norte en sentido contrario.
    final s = SeguidorRuta(puntos: [
      _p(0, 0),
      _p(100, 0),
      _p(100, 6),
      _p(0, 6),
    ]);
    var e = s.procesar(_lec(50, 0, 0));
    expect(e.indiceTramo, 0);
    // Lectura con ruido que quedaría más cerca del tramo de regreso.
    e = s.procesar(_lec(60, 4, 1));
    expect(e.indiceTramo, 0, reason: 'sigue en la ida, no salta a la vuelta');
    expect(e.avanceM, lessThan(110));
  });
}
