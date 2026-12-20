import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/animaciones.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/busqueda/busqueda_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusData data;
  late SharedPreferences prefs;

  setUpAll(() async {
    data = await const SeedCampusRepository().cargar();
    SharedPreferences.setMockInitialValues({'bienvenida.vista': true});
    prefs = await SharedPreferences.getInstance();
  });

  Future<void> bombear(WidgetTester tester, {required bool reducir}) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          campusDataProvider.overrideWith((ref) => data),
        ],
        child: MaterialApp(
          theme: UesTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reducir),
            child: child!,
          ),
          home: const BusquedaScreen(consultaInicial: 'edificio'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  testWidgets('los resultados de búsqueda aparecen escalonados',
      (tester) async {
    await bombear(tester, reducir: false);
    expect(find.byType(AparicionEscalonada), findsWidgets);
    await tester.pumpAndSettle();
  });

  testWidgets('con reducir movimiento los resultados no se animan',
      (tester) async {
    await bombear(tester, reducir: true);
    expect(find.byType(AparicionEscalonada), findsWidgets);
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });
}
