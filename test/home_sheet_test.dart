import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/home/home_sheet.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusData data;
  late SharedPreferences prefs;

  setUpAll(() async {
    data = await const SeedCampusRepository().cargar();
    SharedPreferences.setMockInitialValues({'bienvenida.vista': true});
    prefs = await SharedPreferences.getInstance();
  });

  Future<ProviderContainer> bombear(WidgetTester tester,
      {bool reducirMovimiento = false}) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      campusDataProvider.overrideWith((ref) => data),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: UesTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: reducirMovimiento),
            child: child!,
          ),
          home: Scaffold(body: HomeSheet(onLugarElegido: (_) {})),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    return container;
  }

  testWidgets('arrastrar la cabecera mueve la hoja', (tester) async {
    await bombear(tester);
    final antes = tester.getTopLeft(find.byType(TextField)).dy;
    await tester.drag(find.byType(TextField), const Offset(0, -300));
    await tester.pumpAndSettle();
    final despues = tester.getTopLeft(find.byType(TextField)).dy;
    expect(despues, lessThan(antes));
  });

  testWidgets('el contenido cambia con transición entre directorio y ficha',
      (tester) async {
    final container = await bombear(tester);
    expect(find.textContaining('Datos de prueba'), findsOneWidget);

    container.read(lugarSeleccionadoProvider.notifier).state = 'lug_edificio_a';
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // A mitad de la transición conviven el directorio saliente y la ficha.
    expect(find.byType(FadeTransition), findsWidgets);
    await tester.pumpAndSettle();
    expect(find.text('Cómo llegar'), findsOneWidget);
    expect(find.textContaining('Datos de prueba'), findsNothing);
  });

  testWidgets('con reducir movimiento el cambio es inmediato', (tester) async {
    final container = await bombear(tester, reducirMovimiento: true);
    container.read(lugarSeleccionadoProvider.notifier).state = 'lug_edificio_a';
    await tester.pump();
    await tester.pump();
    expect(find.text('Cómo llegar'), findsOneWidget);
    expect(find.textContaining('Datos de prueba'), findsNothing);
  });
}
