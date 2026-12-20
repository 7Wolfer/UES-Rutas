import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/animaciones.dart';
import 'package:ues_rutas/core/router.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/avisos.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';

final _avisos = [
  Aviso(
    id: 'a1',
    fecha: DateTime(2026, 12, 10),
    titulo: 'Cierre del acceso poniente',
    cuerpo: 'Usa el acceso principal.',
    categoria: CategoriaAviso.importante,
  ),
  Aviso(
    id: 'a2',
    fecha: DateTime(2026, 12, 9),
    titulo: 'Feria de ciencias',
    cuerpo: 'En la explanada.',
    categoria: CategoriaAviso.evento,
  ),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusData data;

  setUpAll(() async {
    await initializeDateFormatting('es', null);
    data = await const SeedCampusRepository().cargar();
  });

  /// La app completa con su router (pestañas incluidas), a tamaño de
  /// teléfono. Devuelve el router para navegar por enlace.
  Future<GoRouter> bombearApp(WidgetTester tester) async {
    // El mapa pediría teselas a la red, que en pruebas no existe.
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exception is NetworkImageLoadException) return;
      original?.call(d);
    };
    addTearDown(() => FlutterError.onError = original);

    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    SharedPreferences.setMockInitialValues({'bienvenida.vista': true});
    final prefs = await SharedPreferences.getInstance();
    final teselas = await tester.runAsync(() async {
      final raw = await rootBundle.loadString('assets/tiles/manifest.json');
      return (jsonDecode(raw) as List).cast<String>().toSet();
    });
    final container = ProviderContainer(overrides: [
      sharedPrefsProvider.overrideWithValue(prefs),
      campusDataProvider.overrideWith((ref) => data),
      teselasBundledProvider.overrideWithValue(teselas!),
      avisosProvider.overrideWith((ref) => _avisos),
    ]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: UesTheme.light,
          routerConfig: router,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    return router;
  }

  Finder enBarra(String texto) => find.descendant(
      of: find.byType(NavigationBar), matching: find.text(texto));

  testWidgets('la barra inferior cambia entre las cuatro pestañas',
      (tester) async {
    await bombearApp(tester);

    expect(find.byType(NavigationBar), findsOneWidget);
    for (final t in ['Mapa', 'Explorar', 'Avisos', 'Perfil']) {
      expect(enBarra(t), findsOneWidget);
    }
    // El mapa ya no tiene menú lateral ni la pastilla superior.
    expect(find.byType(Drawer), findsNothing);
    expect(find.text('Explorar el campus'), findsNothing);
    expect(find.text('¿A dónde vas?'), findsOneWidget);

    await tester.tap(enBarra('Explorar'));
    await tester.pumpAndSettle();
    expect(find.text('Categorías'.toUpperCase()), findsOneWidget);

    await tester.tap(enBarra('Avisos'));
    await tester.pumpAndSettle();
    expect(find.text('Feria de ciencias'), findsOneWidget);

    await tester.tap(enBarra('Perfil'));
    await tester.pumpAndSettle();
    // Sin AUTH_ENABLED no se ofrece iniciar sesión.
    expect(find.text('Iniciar sesión'), findsNothing);
    expect(find.text('Credencialización'), findsOneWidget);
  });

  testWidgets('Avisos ofrece "Marcar todas como leídas"', (tester) async {
    await bombearApp(tester);
    await tester.tap(enBarra('Avisos'));
    await tester.pumpAndSettle();
    expect(find.text('Marcar todas como leídas'), findsOneWidget);
    await tester.tap(find.text('Marcar todas como leídas'));
    await tester.pumpAndSettle();
    expect(find.text('Marcar todas como leídas'), findsNothing);
  });

  testWidgets('la pestaña Avisos muestra cuántos hay sin leer', (tester) async {
    await bombearApp(tester);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('2')),
      findsOneWidget,
    );
    // El aviso importante aparece como chip compacto sobre el mapa.
    expect(find.text('Cierre del acceso poniente'), findsOneWidget);
  });

  testWidgets('un enlace a /ruta abre a pantalla completa, sin la barra',
      (tester) async {
    final router = await bombearApp(tester);
    router.go('/ruta?destino=lug_edificio_a');
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    expect(find.text('Cómo llegar'), findsWidgets);
  });

  group('AparicionEscalonada', () {
    Future<void> bombear(WidgetTester tester, {required bool reducir}) =>
        tester.pumpWidget(MediaQuery(
          data: MediaQueryData(disableAnimations: reducir),
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: AparicionEscalonada(indice: 3, child: Text('hola')),
          ),
        ));

    testWidgets('anima la entrada', (tester) async {
      await bombear(tester, reducir: false);
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 0);
      await tester.pumpAndSettle();
      expect(tester.widget<Opacity>(find.byType(Opacity)).opacity, 1);
    });

    testWidgets('con reducir movimiento aparece de inmediato', (tester) async {
      await bombear(tester, reducir: true);
      expect(find.byType(Opacity), findsNothing);
      expect(find.text('hola'), findsOneWidget);
    });
  });
}
