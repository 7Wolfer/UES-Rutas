import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/data/geo.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/routing.dart';
import 'package:ues_rutas/features/navegacion/navegacion_controller.dart';
import 'package:ues_rutas/services/posicion/fuente_simulada.dart';
import 'package:ues_rutas/services/posicion/lectura_posicion.dart';

const _origen = Punto(29.0, -110.9);
final _geo = GeoLocal(_origen);
Punto _p(double x, double y) => _geo.aPunto(PuntoXY(x, y));

/// Ruta en L: 100 m al este y 100 m al norte.
RutaCalculada _ruta() => RutaCalculada(
      nodos: [
        NodoRuta(id: 'a', punto: _p(0, 0)),
        NodoRuta(id: 'b', punto: _p(100, 0)),
        NodoRuta(id: 'c', punto: _p(100, 100)),
      ],
      puntos: [_p(0, 0), _p(100, 0), _p(100, 100)],
      distancia: 200,
      accesible: false,
      usaEscaleras: false,
      usaElevador: false,
      usaRampa: false,
    );

const _pasos = [
  PasoRuta(Icons.trip_origin, 'Sales'),
  PasoRuta(Icons.turn_left, 'Sigue 100 m y gira', distanciaM: 100),
  PasoRuta(Icons.flag, 'Llegas', distanciaM: 100),
];

void main() {
  group('indicePasoParaAvance', () {
    test('salta la salida y avanza por tramos', () {
      expect(indicePasoParaAvance(_pasos, 0), 1);
      expect(indicePasoParaAvance(_pasos, 60), 1);
      expect(indicePasoParaAvance(_pasos, 100), 2);
      expect(indicePasoParaAvance(_pasos, 200), 2);
    });
    test('sin pasos devuelve 0', () {
      expect(indicePasoParaAvance(const [], 10), 0);
    });
  });

  test('un recorrido simulado pasa de preparando a llegada', () async {
    final sim = FuenteSimulada(ruta: _ruta().puntos);
    final fuente = _FuenteManual();
    final c =
        NavegacionController(ruta: _ruta(), pasos: _pasos, fuente: fuente);
    final fases = <FaseNavegacion>[];
    c.addListener((e) => fases.add(e.fase));
    expect(await c.iniciar(), isTrue);
    for (var t = 0.0; t <= sim.duracionS + 2; t += 1) {
      fuente.emitir(sim.lecturaEn(t));
      await Future<void>.delayed(Duration.zero);
    }
    expect(fases, contains(FaseNavegacion.navegando));
    expect(c.estado.fase, FaseNavegacion.llegada);
    expect(c.estado.restanteM, 0);
    expect(c.estado.indicePaso, 2);
    c.dispose();
  });

  test('un desvío avisa una sola vez y nuevaRuta reanuda', () async {
    final sim = FuenteSimulada(
      ruta: _ruta().puntos,
      desvioM: 80,
      desvioDesdeM: 20,
      desvioHastaM: 190,
    );
    final fuente = _FuenteManual();
    var avisos = 0;
    final c = NavegacionController(
      ruta: _ruta(),
      pasos: _pasos,
      fuente: fuente,
      alDesviarse: (_) => avisos++,
    );
    await c.iniciar();
    for (var t = 0.0; t <= 60; t += 1) {
      fuente.emitir(sim.lecturaEn(t));
      await Future<void>.delayed(Duration.zero);
    }
    expect(avisos, 1);
    expect(c.estado.fase, FaseNavegacion.recalculando);
    c.nuevaRuta(_ruta(), _pasos);
    expect(c.estado.fase, FaseNavegacion.navegando);
    expect(c.estado.avanceM, 0);
    c.dispose();
  });

  test('terminar detiene el recorrido', () async {
    final c = NavegacionController(
        ruta: _ruta(),
        pasos: _pasos,
        fuente: FuenteSimulada(ruta: _ruta().puntos));
    await c.iniciar();
    await c.terminar();
    expect(c.estado.fase, FaseNavegacion.terminada);
    c.dispose();
  });
}

extension on NavegacionController {
  // ignore: invalid_use_of_protected_member
  EstadoNavegacion get estado => state;
}

/// Fuente que emite solo cuando la prueba se lo pide.
class _FuenteManual implements FuentePosicion {
  final _s = StreamController<LecturaPosicion>.broadcast();
  void emitir(LecturaPosicion l) => _s.add(l);
  @override
  Stream<LecturaPosicion> get lecturas => _s.stream;
  @override
  Future<bool> iniciar() async => true;
  @override
  Future<void> pausar() async {}
  @override
  Future<void> reanudar() async {}
  @override
  Future<void> detener() async {}
}
