import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/dev/modo_desarrollador.dart';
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
}
