import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/eventos.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/evento/evento_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusData campus;
  late Set<String> teselas;
  late SharedPreferences prefs;

  setUpAll(() async {
    campus = await const SeedCampusRepository().cargar();
    teselas =
        (jsonDecode(await rootBundle.loadString('assets/tiles/manifest.json'))
                as List)
            .cast<String>()
            .toSet();
    SharedPreferences.setMockInitialValues({'bienvenida.vista': true});
    prefs = await SharedPreferences.getInstance();
  });

  final evento = Evento(
    id: 'evt_x',
    titulo: 'Feria, de prueba; "uno"',
    descripcion: 'Línea 1\nLínea 2',
    inicio: DateTime(2027, 1, 18, 9),
    fin: DateTime(2027, 1, 18, 11, 30),
    lugarId: 'lug_domo_ues',
  );

  group('generarIcs', () {
    final ics = generarIcs(evento,
        lugar: 'Domo · Plaza-Auditorio', creado: DateTime.utc(2026, 12, 22));

    test('estructura válida con saltos CRLF', () {
      expect(ics, startsWith('BEGIN:VCALENDAR\r\nVERSION:2.0\r\n'));
      expect(ics, endsWith('END:VEVENT\r\nEND:VCALENDAR\r\n'));
      expect(ics, contains('UID:evt_x@uesrutas'));
    });

    test('convierte la hora de Hermosillo (UTC−7) a UTC', () {
      expect(ics, contains('DTSTART:20270118T160000Z'));
      expect(ics, contains('DTEND:20270118T183000Z'));
      expect(ics, contains('DTSTAMP:20261222T000000Z'));
    });

    test('escapa comas, punto y coma y saltos de línea', () {
      expect(ics, contains(r'SUMMARY:Feria\, de prueba\; "uno"'));
      expect(ics, contains(r'DESCRIPTION:Línea 1\nLínea 2'));
      expect(ics, contains('LOCATION:Domo · Plaza-Auditorio'));
    });

    test('pliega líneas de más de 75 octetos', () {
      final largo = Evento(
        id: 'l',
        titulo: 'T' * 200,
        descripcion: '',
        inicio: evento.inicio,
        fin: evento.fin,
        lugarId: 'x',
      );
      for (final linea in generarIcs(largo).split('\r\n')) {
        expect(linea.length, lessThanOrEqualTo(75));
      }
    });
  });

  test('fechaEventoLegible', () {
    expect(fechaEventoLegible(evento), 'lunes 18 de enero · 9:00–11:30');
  });

  test('eventosVigentes descarta los terminados y ordena', () {
    final pasado = Evento(
      id: 'p',
      titulo: 'p',
      descripcion: '',
      inicio: DateTime(2026, 12, 1, 9),
      fin: DateTime(2026, 12, 1, 10),
      lugarId: 'x',
    );
    final r = eventosVigentes([evento, pasado], DateTime(2026, 12, 22));
    expect(r.map((e) => e.id), ['evt_x']);
    expect(evento.esDe(DateTime(2027, 1, 18, 20)), isTrue);
    expect(evento.esDe(DateTime(2027, 1, 19)), isFalse);
  });

  test('la semilla de eventos es válida y apunta a lugares existentes',
      () async {
    final campus = await const SeedCampusRepository().cargar();
    final eventos = await cargarEventos();
    expect(eventos, isNotEmpty);
    for (final e in eventos) {
      expect(campus.lugar(e.lugarId), isNotNull, reason: e.id);
      expect(e.fin.isAfter(e.inicio), isTrue, reason: e.id);
    }
  });

  testWidgets('la pantalla del evento muestra datos y acciones',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPrefsProvider.overrideWithValue(prefs),
        campusDataProvider.overrideWith((ref) => campus),
        eventosProvider.overrideWith((ref) async => [evento]),
        teselasBundledProvider.overrideWithValue(teselas),
      ],
      child: MaterialApp(
        theme: UesTheme.light,
        home: const EventoScreen(id: 'evt_x'),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Feria, de prueba; "uno"'), findsOneWidget);
    expect(find.text('lunes 18 de enero · 9:00–11:30'), findsOneWidget);
    expect(find.text('Cómo llegar'), findsOneWidget);
    expect(find.text('Agregar al calendario'), findsOneWidget);
  });
}
