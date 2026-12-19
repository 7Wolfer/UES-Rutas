import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:ues_rutas/data/geo.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/services/posicion/fuente_gps.dart';
import 'package:ues_rutas/services/posicion/fuente_simulada.dart';
import 'package:ues_rutas/services/posicion/lectura_posicion.dart';
import 'package:ues_rutas/services/posicion/posicion_en_vivo_controller.dart';

const _ruta = [
  Punto(29.0, -110.9),
  Punto(29.0, -110.8995),
  Punto(29.0004, -110.8995)
];

Position _pos({double acc = 5, double head = 90, double speed = 1}) => Position(
      latitude: 29.0,
      longitude: -110.9,
      timestamp: DateTime.utc(2026),
      accuracy: acc,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: head,
      headingAccuracy: 0,
      speed: speed,
      speedAccuracy: 0,
    );

class _FuenteFalsa implements FuentePosicion {
  final c = StreamController<LecturaPosicion>.broadcast();
  int inicios = 0, pausas = 0, reanudas = 0;
  bool permiso = true;
  @override
  Stream<LecturaPosicion> get lecturas => c.stream;
  @override
  Future<bool> iniciar() async {
    inicios++;
    return permiso;
  }

  @override
  Future<void> pausar() async => pausas++;
  @override
  Future<void> reanudar() async => reanudas++;
  @override
  Future<void> detener() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('LecturaPosicion (arreglos web)', () {
    test('precisión inválida, rumbo NaN y velocidad NaN se normalizan', () {
      final l = LecturaPosicion.desdeGeolocator(
          _pos(acc: 0, head: double.nan, speed: double.nan));
      expect(l.precisionM, 50);
      expect(l.rumboGrados, isNull);
      expect(l.velocidadMs, isNull);
    });
    test('lectura válida se conserva', () {
      final l = LecturaPosicion.desdeGeolocator(_pos(acc: 4, head: 450));
      expect(l.precisionM, 4);
      expect(l.rumboGrados, 90);
    });
  });

  group('FuenteSimulada', () {
    test('es determinista y termina en el destino', () {
      FuenteSimulada f() => FuenteSimulada(ruta: _ruta, ruidoM: 3, semilla: 7);
      final a = f(), b = f();
      for (final t in [0.0, 5.0, 20.5]) {
        expect(a.lecturaEn(t).lat, b.lecturaEn(t).lat);
        expect(a.lecturaEn(t).lng, b.lecturaEn(t).lng);
      }
      final fin = FuenteSimulada(ruta: _ruta).lecturaEn(1e6);
      expect(fin.lat, closeTo(_ruta.last.lat, 1e-9));
      expect(fin.velocidadMs, 0);
    });

    test('x4 recorre cuatro veces más rápido', () {
      final x1 = FuenteSimulada(ruta: _ruta);
      final x4 = FuenteSimulada(ruta: _ruta, multiplicador: 4);
      expect(x1.duracionS / x4.duracionS, closeTo(4, 1e-9));
      final geo = GeoLocal(_ruta.first);
      final p1 = geo.latLngAXY(x1.lecturaEn(8).lat, x1.lecturaEn(8).lng);
      final p4 = geo.latLngAXY(x4.lecturaEn(2).lat, x4.lecturaEn(2).lng);
      expect(p1.distanciaA(p4), lessThan(0.01));
    });

    test('el ruido está acotado y el desvío separa de la ruta', () {
      final geo = GeoLocal(_ruta.first);
      final limpia = FuenteSimulada(ruta: _ruta);
      final ruidosa = FuenteSimulada(ruta: _ruta, ruidoM: 2, semilla: 3);
      for (var t = 1.0; t < 20; t += 1) {
        final a = limpia.lecturaEn(t), b = ruidosa.lecturaEn(t);
        final d =
            geo.latLngAXY(a.lat, a.lng).distanciaA(geo.latLngAXY(b.lat, b.lng));
        expect(d, lessThanOrEqualTo(2 * 1.4143 + 1e-6));
      }
      final desviada = FuenteSimulada(
          ruta: _ruta, desvioM: 30, desvioDesdeM: 10, desvioHastaM: 40);
      final a = limpia.lecturaEn(15), b = desviada.lecturaEn(15);
      final d =
          geo.latLngAXY(a.lat, a.lng).distanciaA(geo.latLngAXY(b.lat, b.lng));
      expect(d, closeTo(30, 0.5));
      // Fuera del tramo desviado vuelve a la ruta.
      final c = limpia.lecturaEn(1), e = desviada.lecturaEn(1);
      expect(c.lat, e.lat);
    });

    test('el stream emite y se detiene', () async {
      final f = FuenteSimulada(
          ruta: _ruta,
          multiplicador: 4,
          intervalo: const Duration(milliseconds: 10));
      final futuras = f.lecturas.take(3).toList();
      expect(await f.iniciar(), isTrue);
      final ls = await futuras;
      expect(ls.length, 3);
      expect(ls.every((l) => l.simulada), isTrue);
      await f.detener();
    });
  });

  group('FuenteGps', () {
    test('no abre flujo ni pide permiso hasta iniciar', () async {
      var pidio = 0, abrio = 0;
      final fuente = FuenteGps(
        abrirFlujo: () {
          abrio++;
          return Stream.value(_pos());
        },
        pedirPermiso: () async {
          pidio++;
          return true;
        },
      );
      expect(pidio + abrio, 0);
      final primera = fuente.lecturas.first;
      expect(await fuente.iniciar(), isTrue);
      expect((await primera).precisionM, 5);
      expect([pidio, abrio], [1, 1]);
      await fuente.detener();
    });

    test('sin permiso no abre flujo', () async {
      var abrio = 0;
      final fuente = FuenteGps(
        abrirFlujo: () {
          abrio++;
          return const Stream.empty();
        },
        pedirPermiso: () async => false,
      );
      expect(await fuente.iniciar(), isFalse);
      expect(abrio, 0);
      await fuente.detener();
    });
  });

  group('PosicionEnVivoController', () {
    test('crear el controlador no inicia la fuente', () {
      final f = _FuenteFalsa();
      final c = PosicionEnVivoController(f, escucharCicloDeVida: false);
      expect(f.inicios, 0);
      expect(c.state.estado, EstadoPosicion.inactiva);
      c.dispose();
    });

    test('inicia, recibe lecturas y marca sin permiso', () async {
      final f = _FuenteFalsa();
      final c = PosicionEnVivoController(f, escucharCicloDeVida: false);
      await c.iniciar();
      expect(c.state.estado, EstadoPosicion.activa);
      f.c.add(LecturaPosicion.desdeGeolocator(_pos()));
      await Future<void>.delayed(Duration.zero);
      expect(c.state.ultima?.precisionM, 5);
      c.dispose();

      final g = _FuenteFalsa()..permiso = false;
      final d = PosicionEnVivoController(g, escucharCicloDeVida: false);
      await d.iniciar();
      expect(d.state.estado, EstadoPosicion.sinPermiso);
      d.dispose();
    });

    testWidgets('se pausa en segundo plano y reanuda al volver',
        (tester) async {
      final f = _FuenteFalsa();
      final c = PosicionEnVivoController(f);
      await c.iniciar();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      expect(c.state.estado, EstadoPosicion.pausada);
      expect(f.pausas, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(c.state.estado, EstadoPosicion.activa);
      expect(f.reanudas, 1);
      c.dispose();
    });
  });
}
