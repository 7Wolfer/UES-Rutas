import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/main.dart';

/// Flujo principal de punta a punta:
/// abrir la app → buscar → Cómo llegar → Vista previa → llegada.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('abrir → buscar → Cómo llegar → vista previa → llegada',
      (tester) async {
    await initializeDateFormatting('es', null);
    SharedPreferences.setMockInitialValues({'bienvenida.vista': true});
    final prefs = await SharedPreferences.getInstance();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        teselasBundledProvider.overrideWithValue(const <String>{}),
      ],
      child: const UesRutasApp(),
    ));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // Buscar un lugar.
    final buscador = find.byType(TextField).first;
    expect(buscador, findsOneWidget);
    // El catálogo carga en segundo plano; espera a que el buscador exista.
    await tester.enterText(buscador, 'Edificio H');
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // Elegir el primer resultado: aparece su ficha con «Cómo llegar».
    final resultado = find.textContaining('Edificio H').last;
    await tester.tap(resultado);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    final comoLlegar = find.text('Cómo llegar');
    expect(comoLlegar, findsOneWidget);
    await tester.tap(comoLlegar);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));

    // Pantalla de ruta → Vista previa (recorrido simulado, sin GPS).
    final vistaPrevia = find.text('Vista previa');
    await tester.scrollUntilVisible(vistaPrevia, 200,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(vistaPrevia);
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('VISTA PREVIA'), findsOneWidget);

    // Deja correr la simulación hasta la llegada.
    for (var i = 0; i < 600 && find.text('Cerrar').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Cerrar'), findsOneWidget);

    // Desmonta para cancelar temporizadores.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
