import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/data/campus_geo.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/dev/modo_desarrollador.dart';
import 'package:ues_rutas/services/posicion/fuente_simulada.dart';
import 'package:ues_rutas/services/posicion/lectura_posicion.dart';

void main() {
  test('siete toques seguidos completan la secuencia', () {
    final c = ContadorToques();
    final t0 = DateTime(2026, 1, 1);
    for (var i = 0; i < 6; i++) {
      expect(c.registrar(t0.add(Duration(milliseconds: 300 * i))), isFalse);
    }
    expect(c.registrar(t0.add(const Duration(seconds: 2))), isTrue);
  });

  test('una pausa larga reinicia la cuenta', () {
    final c = ContadorToques();
    final t0 = DateTime(2026, 1, 1);
    for (var i = 0; i < 6; i++) {
      c.registrar(t0.add(Duration(milliseconds: 200 * i)));
    }
    expect(c.registrar(t0.add(const Duration(seconds: 10))), isFalse);
    expect(c.faltan, 6);
  });

  test('el modo desarrollador está apagado y se recuerda al activarlo',
      () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    expect(c.read(modoDesarrolladorProvider), isFalse);
    await c.read(modoDesarrolladorProvider.notifier).definir(true);
    expect(c.read(modoDesarrolladorProvider), isTrue);
    expect(prefs.getBool(ModoDesarrolladorController.clave), isTrue);

    final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(c2.dispose);
    expect(c2.read(modoDesarrolladorProvider), isTrue);
  });

  test('el resumen del GPS muestra precisión, velocidad y rumbo', () {
    expect(HudGps.resumen(null), contains('sin lecturas'));
    final l = LecturaPosicion(
        lat: 29.0,
        lng: -110.9,
        precisionM: 8.4,
        momento: DateTime(2026),
        rumboGrados: 90,
        velocidadMs: 1.5,
        simulada: true);
    final r = HudGps.resumen(l);
    expect(r, contains('SIM'));
    expect(r, contains('±8 m'));
    expect(r, contains('5.4 km/h'));
    expect(r, contains('90°'));
  });

  testWidgets('el medidor de cuadros se monta y se desmonta sin errores',
      (tester) async {
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: MedidorCuadros())));
    expect(find.textContaining('fps'), findsOneWidget);
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
  });

  test('cambiar la velocidad de la simulación no da saltos', () {
    final f = FuenteSimulada(ruta: [
      const Punto(29.0, -110.9),
      const Punto(29.001, -110.9),
    ]);
    final antes = f.lecturaEn(10);
    // Misma distancia recorrida: a x2 se necesita la mitad del tiempo.
    f.fijarMultiplicador(2);
    expect(f.multiplicador, 2);
    expect(f.duracionS, closeTo(f.largoM / (1.4 * 2), 1e-9));
    expect(antes.lat, closeTo(f.lecturaEn(5).lat, 1e-9));
  });

  test('el teletransporte emite una lectura precisa y pausa la fuente',
      () async {
    final base = FuenteSimulada(ruta: [
      const Punto(29.0, -110.9),
      const Punto(29.001, -110.9),
    ]);
    final tele = FuenteTeletransportable(base);
    final vistas = <LecturaPosicion>[];
    final sub = tele.lecturas.listen(vistas.add);
    await tele.iniciar();
    await tele.teletransportar(const LatLng(29.0005, -110.8999));
    await Future<void>.delayed(Duration.zero);
    expect(vistas, isNotEmpty);
    expect(vistas.last.lat, 29.0005);
    expect(vistas.last.precisionM, 3);
    expect(base.enPausa, isTrue);
    await sub.cancel();
    await tele.detener();
  });

  test('la capa del grafo tiene un segmento por arista', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final geo = CampusGeo(await const SeedCampusRepository().cargar());
    final segs = CapaGrafo.segmentos(geo);
    expect(segs.length, geo.aristaA.length);
    expect(segs, isNotEmpty);
  });
}
