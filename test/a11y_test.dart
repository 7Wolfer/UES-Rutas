import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/design_system/widgets.dart';
import 'package:ues_rutas/features/ajustes/ajustes_screen.dart';
import 'package:ues_rutas/features/ajustes/permisos_privacidad_screen.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/auth/auth_screen.dart';
import 'package:ues_rutas/features/bienvenida/bienvenida_screen.dart';
import 'package:ues_rutas/features/busqueda/busqueda_screen.dart';
import 'package:ues_rutas/features/credencializacion/credencializacion_screen.dart';
import 'package:ues_rutas/features/docente/docente_screen.dart';
import 'package:ues_rutas/features/espacio/espacio_screen.dart';
import 'package:ues_rutas/features/evento/evento_screen.dart';
import 'package:ues_rutas/features/explorar/explorar_screen.dart';
import 'package:ues_rutas/features/home/filtro_categorias_sheet.dart';
import 'package:ues_rutas/features/notificaciones/notificaciones_ajustes_screen.dart';
import 'package:ues_rutas/features/notificaciones/notificaciones_screen.dart';
import 'package:ues_rutas/features/perfil/perfil_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusData data;
  late SharedPreferences prefs;
  late Set<String> teselas;

  setUpAll(() async {
    await initializeDateFormatting('es', null);
    data = await const SeedCampusRepository().cargar();
    SharedPreferences.setMockInitialValues({'bienvenida.vista': true});
    prefs = await SharedPreferences.getInstance();
    final raw = await rootBundle.loadString('assets/tiles/manifest.json');
    teselas = (jsonDecode(raw) as List).cast<String>().toSet();
  });

  Future<void> bombear(WidgetTester tester, Widget pantalla,
      {bool oscuro = false, double escalaTexto = 1.0}) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          campusDataProvider.overrideWith((ref) => data),
          teselasBundledProvider.overrideWithValue(teselas),
        ],
        child: MaterialApp(
          theme: oscuro ? UesTheme.dark : UesTheme.light,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: TextScaler.linear(escalaTexto)),
            child: child!,
          ),
          home: pantalla,
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  group('directrices de accesibilidad', () {
    for (final oscuro in [false, true]) {
      final modo = oscuro ? 'oscuro' : 'claro';
      testWidgets('Explorar ($modo): toques, etiquetas y contraste',
          (tester) async {
        final handle = tester.ensureSemantics();
        await bombear(tester, const ExplorarScreen(), oscuro: oscuro);
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });

      testWidgets('Perfil ($modo): toques, etiquetas y contraste',
          (tester) async {
        final handle = tester.ensureSemantics();
        await bombear(tester, const PerfilScreen(), oscuro: oscuro);
        await tester.pumpAndSettle();
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
    }

    for (final oscuro in [false, true]) {
      final modo = oscuro ? 'oscuro' : 'claro';
      final pantallas = <String, Widget Function()>{
        'Ajustes': () => const AjustesScreen(),
        'Permisos y privacidad': () => const PermisosPrivacidadScreen(),
        'Credencialización': () => const CredencializacionScreen(),
        'Ficha de espacio': () => const EspacioScreen(id: 'lug_edificio_a'),
        'Docente': () => const DocenteScreen(id: 'doc_martinez'),
      };
      pantallas.forEach((nombre, crear) {
        testWidgets('$nombre ($modo): toques, etiquetas y contraste',
            (tester) async {
          final handle = tester.ensureSemantics();
          await bombear(tester, crear(), oscuro: oscuro);
          await tester.pump(const Duration(milliseconds: 600));

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      });
    }

    // Pantallas que faltaban en la auditoría: se revisan en claro y oscuro.
    for (final oscuro in [false, true]) {
      final modo = oscuro ? 'oscuro' : 'claro';
      final pantallas = <String, Widget Function()>{
        'Bienvenida': () => const BienvenidaScreen(),
        'Búsqueda': () => const BusquedaScreen(consultaInicial: 'baño'),
        'Evento': () => const EventoScreen(id: 'evt_bienvenida_semestre'),
        'Iniciar sesión': () => const AuthScreen(),
        'Ajustes de notificaciones': () => const NotificacionesAjustesScreen(),
      };
      pantallas.forEach((nombre, crear) {
        testWidgets('$nombre ($modo): toques, etiquetas y contraste',
            (tester) async {
          final handle = tester.ensureSemantics();
          await bombear(tester, crear(), oscuro: oscuro);
          await tester.pump(const Duration(milliseconds: 600));

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
          handle.dispose();
        });
      });
    }

    // Texto al 200 %: ninguna pantalla debe desbordarse ni lanzar errores.
    final pantallas200 = <String, Widget Function()>{
      'Explorar': () => const ExplorarScreen(),
      'Perfil': () => const PerfilScreen(),
      'Ajustes': () => const AjustesScreen(),
      'Permisos y privacidad': () => const PermisosPrivacidadScreen(),
      'Credencialización': () => const CredencializacionScreen(),
      'Ficha de espacio': () => const EspacioScreen(id: 'lug_edificio_a'),
      'Docente': () => const DocenteScreen(id: 'doc_martinez'),
      'Notificaciones': () => const NotificacionesScreen(),
      'Bienvenida': () => const BienvenidaScreen(),
      'Búsqueda': () => const BusquedaScreen(consultaInicial: 'baño'),
      'Evento': () => const EventoScreen(id: 'evt_bienvenida_semestre'),
      'Iniciar sesión': () => const AuthScreen(),
    };
    pantallas200.forEach((nombre, crear) {
      testWidgets('$nombre con texto al 200 %: sin desbordes', (tester) async {
        tester.view.physicalSize = const Size(1080, 2160);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        await bombear(tester, crear(), escalaTexto: 2.0);
        await tester.pump(const Duration(milliseconds: 600));
        expect(tester.takeException(), isNull);
      });
    });

    testWidgets(
        'Ajustes y Credencialización abiertas por enlace directo '
        'tienen flecha de regreso', (tester) async {
      for (final pantalla in [
        const AjustesScreen(),
        const CredencializacionScreen(),
      ]) {
        await bombear(tester, pantalla);
        expect(find.byTooltip('Regresar'), findsOneWidget);
      }
    });

    testWidgets('Notificaciones: toques y etiquetas', (tester) async {
      final handle = tester.ensureSemantics();
      await bombear(tester, const NotificacionesScreen());

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });

    testWidgets('Filtro de categorías: chips de 48 px con etiqueta y estado',
        (tester) async {
      final handle = tester.ensureSemantics();
      await bombear(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: FilledButton(
                onPressed: () => mostrarFiltroCategorias(context, data),
                child: const Text('Filtrar lugares'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Filtrar lugares'));
      await tester.pumpAndSettle();

      expect(find.text('Mostrar en el mapa'), findsOneWidget);
      // Una pastilla por categoría presente en el catálogo; "aula" no existe
      // hasta la versión con salones.
      expect(find.text('Laboratorio'), findsOneWidget);
      expect(find.text('Aula'), findsNothing);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      // Al tocar una pastilla queda apagada (y el mapa oculta la categoría);
      // "Todos" la vuelve a encender.
      bool encendida(String etiqueta) => tester
          .widget<ChipCategoria>(find.widgetWithText(ChipCategoria, etiqueta))
          .seleccionado;
      await tester.tap(find.text('Deportivo'));
      await tester.pumpAndSettle();
      expect(encendida('Deportivo'), isFalse);
      expect(encendida('Edificio'), isTrue);
      await tester.tap(find.text('Todos'));
      await tester.pumpAndSettle();
      expect(encendida('Deportivo'), isTrue);
      handle.dispose();
    });
  });

  group('etiquetas semánticas concretas', () {
    testWidgets('la credencial se anuncia como una sola tarjeta',
        (tester) async {
      final handle = tester.ensureSemantics();
      await bombear(tester, const CredencializacionScreen());

      expect(
        find.bySemanticsLabel(RegExp('Credencial digital de ejemplo')),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  test('Lugar.miUbicacion sigue construyéndose (sanidad)', () {
    final l = Lugar.miUbicacion(const LatLng(29.12, -110.96));
    expect(l.id, Lugar.idMiUbicacion);
  });
}
