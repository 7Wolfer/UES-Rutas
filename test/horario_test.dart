import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/horario.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/horario/horario_controller.dart';
import 'package:ues_rutas/features/horario/horario_screen.dart';

Asignacion _c(String m, int dia, int h, [int min = 0, int hf = 0]) =>
    Asignacion(
      materia: m,
      grupo: 'A',
      lugarId: 'lug_edificio_a',
      dia: dia,
      horaInicio: h,
      minInicio: min,
      horaFin: hf == 0 ? h + 1 : hf,
      minFin: 0,
    );

Future<ProviderContainer> _crear(Map<String, Object> inicial) async {
  SharedPreferences.setMockInitialValues(inicial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  // 2027-01-18 es lunes.
  final lunes10 = DateTime(2027, 1, 18, 10);

  group('próxima clase', () {
    final clases = [_c('Cálculo', 1, 9), _c('Física', 1, 12), _c('Ética', 3, 8)];

    test('elige la siguiente del mismo día', () {
      final p = proximaClase(clases, lunes10)!;
      expect(p.clase.materia, 'Física');
      expect(p.inicio, DateTime(2027, 1, 18, 12));
      expect(faltaPara(p.inicio, lunes10), 'en 2 h');
    });

    test('pasa al siguiente día y da la vuelta a la semana', () {
      expect(proximaClase(clases, DateTime(2027, 1, 18, 13))!.clase.materia,
          'Ética');
      final p = proximaClase(clases, DateTime(2027, 1, 20, 9))!;
      expect(p.clase.materia, 'Cálculo');
      expect(p.inicio, DateTime(2027, 1, 25, 9));
    });

    test('horario vacío no tiene próxima y la que empieza ya cuenta', () {
      expect(proximaClase(const [], lunes10), isNull);
      expect(proximaClase(clases, DateTime(2027, 1, 18, 9))!.clase.materia,
          'Cálculo');
    });

    test('clase en curso', () {
      expect(claseEnCurso(clases, DateTime(2027, 1, 18, 9, 30))?.materia,
          'Cálculo');
      expect(claseEnCurso(clases, lunes10), isNull);
    });

    test('textos de cuánto falta', () {
      expect(faltaPara(DateTime(2027, 1, 18, 10, 25), lunes10), 'en 25 min');
      expect(faltaPara(DateTime(2027, 1, 19, 8), lunes10), 'mañana');
      expect(faltaPara(DateTime(2027, 1, 20, 8), lunes10), 'el miércoles');
    });
  });

  test('serialización ida y vuelta e ignora datos dañados', () {
    final l = [_c('Cálculo', 1, 9, 30)];
    expect(decodificarHorario(codificarHorario(l)), l);
    expect(decodificarHorario('no es json'), isEmpty);
    expect(decodificarHorario(null), isEmpty);
  });

  test('el controlador agrega sin duplicar, ordena, quita y persiste',
      () async {
    final c = await _crear({});
    final n = c.read(horarioProvider.notifier);
    await n.agregar(_c('Ética', 3, 8));
    await n.agregar(_c('Cálculo', 1, 9));
    await n.agregar(_c('Cálculo', 1, 9));
    expect(c.read(horarioProvider).map((e) => e.materia), ['Cálculo', 'Ética']);
    expect(await n.agregarVarias([_c('Ética', 3, 8), _c('Física', 2, 7)]), 1);

    final prefs = await SharedPreferences.getInstance();
    final otro = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(otro.dispose);
    expect(otro.read(horarioProvider).length, 3);

    await n.quitar(_c('Física', 2, 7));
    expect(c.read(horarioProvider).length, 2);
  });

  test('.ics del horario: eventos semanales en UTC', () {
    final ics = generarIcsHorario(
      [_c('Cálculo, I', 3, 9)],
      primeraSemana: DateTime(2027, 1, 20),
      nombreLugar: (_) => 'Edificio A',
      creado: DateTime.utc(2026, 12, 24),
    );
    expect(ics, startsWith('BEGIN:VCALENDAR\r\n'));
    expect(ics, endsWith('END:VCALENDAR\r\n'));
    // Miércoles 20 ene 2027 9:00 Hermosillo = 16:00 UTC.
    expect(ics, contains('DTSTART:20270120T160000Z'));
    expect(ics, contains('DTEND:20270120T170000Z'));
    expect(ics, contains('RRULE:FREQ=WEEKLY;BYDAY=WE'));
    expect(ics, contains(r'SUMMARY:Cálculo\, I'));
    expect(ics, contains('LOCATION:Edificio A'));
  });

  testWidgets('pantalla: vacía y con clases muestra la próxima', (t) async {
    final c = await _crear({'bienvenida.vista': true});
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: UesTheme.light,
        home: const HorarioScreen(),
      ),
    ));
    await t.pump();
    expect(find.text('Aún no tienes clases'), findsOneWidget);

    await c.read(horarioProvider.notifier).agregar(_c('Cálculo', 1, 9));
    await t.pump();
    expect(find.text('Aún no tienes clases'), findsNothing);
    expect(find.textContaining('Próxima clase'), findsOneWidget);
    expect(find.text('Cálculo'), findsWidgets);
  });
}
