import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/movimiento.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/navegacion/navegacion_screen.dart';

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

    // Alterna entre norte arriba y rumbo arriba.
    expect(find.byIcon(Icons.explore_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.explore_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.navigation_outlined), findsOneWidget);
    await tester.tap(find.byIcon(Icons.navigation_outlined));
    await tester.pump();
    expect(find.byIcon(Icons.explore_outlined), findsOneWidget);

    // Deja correr la simulación hasta la llegada.
    for (var i = 0; i < 400 && find.text('Cerrar').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Cerrar'), findsOneWidget);

    // Desmonta para cancelar los temporizadores de la fuente simulada.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });

  test('ladoEntrada extrae el lado de la entrada del último paso', () {
    expect(ladoEntrada('Llegas a Edificio H; la entrada queda a tu derecha'),
        'La entrada queda a tu derecha');
    expect(ladoEntrada('Llegas a Edificio H'), isNull);
    expect(ladoEntrada(null), isNull);
  });

  testWidgets('la tarjeta de llegada anima 900 ms y es estática sin movimiento',
      (tester) async {
    Widget app({required bool reducir}) => MaterialApp(
          theme: UesTheme.light,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reducir),
            child: const Scaffold(
                body: TarjetaLlegada(
                    destino: 'Edificio H', lado: 'La entrada queda de frente')),
          ),
        );

    await tester.pumpWidget(app(reducir: false));
    expect(find.text('¡Llegaste!'), findsOneWidget);
    expect(find.text('La entrada queda de frente'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(Movimiento.celebracion);
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app(reducir: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
  });
}
