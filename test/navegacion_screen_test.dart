import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/navegacion/navegacion_screen.dart';
import 'package:ues_rutas/services/voz_service.dart';

class _VozMuda implements VozService {
  @override
  Future<void> hablar(String texto) async {}
  @override
  Future<void> detener() async {}
}

class _PantallaMuda implements PantallaEncendida {
  @override
  Future<void> activar() async {}
  @override
  Future<void> liberar() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('la vista previa recorre la ruta A→H sin GPS', (tester) async {
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exception is NetworkImageLoadException) return;
      original?.call(d);
    };
    addTearDown(() => FlutterError.onError = original);

    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final data = await tester.runAsync(const SeedCampusRepository().cargar);
    final teselas = await tester.runAsync(() async {
      final raw = await rootBundle.loadString('assets/tiles/manifest.json');
      return (jsonDecode(raw) as List).cast<String>().toSet();
    });
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        campusDataProvider.overrideWith((ref) => data!),
        teselasBundledProvider.overrideWithValue(teselas!),
        vozProvider.overrideWithValue(_VozMuda()),
        pantallaEncendidaProvider.overrideWithValue(_PantallaMuda()),
      ],
      child: MaterialApp(
        theme: UesTheme.light,
        home: const NavegacionScreen(
          destinoId: 'lug_edificio_h',
          origenId: 'lug_edificio_a',
          simulada: true,
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('VISTA PREVIA'), findsOneWidget);
    expect(find.text('Terminar'), findsOneWidget);

    // Deja correr la simulación hasta la llegada.
    for (var i = 0; i < 400 && find.text('Cerrar').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Cerrar'), findsOneWidget);

    // Desmonta para cancelar los temporizadores de la fuente simulada.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
