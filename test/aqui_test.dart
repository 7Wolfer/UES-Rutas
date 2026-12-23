import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/aqui/aqui_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusData campus;

  setUpAll(() async {
    campus = await const SeedCampusRepository().cargar();
  });

  Future<void> abre(WidgetTester tester, String id) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [campusDataProvider.overrideWith((ref) => campus)],
      child: MaterialApp(theme: UesTheme.light, home: AquiScreen(id: id)),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('con un lugar válido muestra dónde estás y permite buscar',
      (tester) async {
    await abre(tester, 'lug_edificio_a');
    expect(find.text('¿A dónde quieres ir?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'biblioteca');
    await tester.pump();
    expect(find.byType(ListTile), findsWidgets);
  });

  testWidgets('con un código desconocido avisa', (tester) async {
    await abre(tester, 'lug_no_existe');
    expect(find.text('No reconocemos este código'), findsOneWidget);
  });
}
