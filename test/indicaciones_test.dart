import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/routing.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusData data;
  late MotorRutas motor;
  final rutas = <(Lugar, Lugar, RutaCalculada, List<PasoRuta>)>[];

  setUpAll(() async {
    data = await const SeedCampusRepository().cargar();
    motor = MotorRutas(data);
    final lugares = data.lugares.where((l) => l.poligono != null).toList();
    for (final a in lugares) {
      for (final b in lugares) {
        if (a.id == b.id) continue;
        final r = motor.calcular(origen: a, destino: b, accesible: false);
        if (r.sinRuta) continue;
        rutas.add((a, b, r, motor.describir(r, origen: a, destino: b)));
      }
    }
  });

  test('los tramos suman la distancia en todos los pares', () {
    expect(rutas, isNotEmpty);
    for (final (a, b, r, pasos) in rutas) {
      if (r.llegadaExterna != null) continue;
      final suma = pasos.fold<double>(0, (s, p) => s + (p.distanciaM ?? 0));
      expect(suma, closeTo(r.acumulado.last, 0.5), reason: '${a.id}→${b.id}');
    }
  });

  test('nunca dice "Subes" ni "Bajas"', () {
    for (final (_, _, _, pasos) in rutas) {
      for (final p in pasos) {
        expect(p.texto, isNot(contains('Subes')));
        expect(p.texto, isNot(contains('Bajas')));
      }
    }
  });

  test('empieza saliendo y termina llegando, con lado de la entrada', () {
    for (final (a, b, _, pasos) in rutas) {
      expect(pasos.first.texto, contains('Sales de ${a.nombre}'));
      expect(pasos.last.texto, contains('Llegas a ${b.nombre}'));
      expect(pasos.last.texto, contains('entrada queda'));
    }
  });

  test('al menos 60 % de las maniobras llevan referencia a un edificio', () {
    var total = 0, conRef = 0;
    for (final (_, _, _, pasos) in rutas) {
      for (final p in pasos) {
        if (p.texto.contains('Gira') ||
            p.texto.contains('gira') ||
            p.texto.contains('media vuelta')) {
          total++;
          if (p.texto.contains(' junto al ')) conRef++;
        }
      }
    }
    expect(total, greaterThan(0));
    expect(conRef / total, greaterThanOrEqualTo(0.6),
        reason: '$conRef de $total');
  });

  test('hay giros y las indicaciones son más que salir y llegar', () {
    expect(rutas.any((r) => r.$4.length > 3), isTrue);
  });
}
