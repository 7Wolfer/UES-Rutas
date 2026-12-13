import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/core/brand.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/features/ruta/texto_ruta.dart';

Lugar _lugar(String id, double lat, double lng, {List<Punto>? poli}) => Lugar(
      id: id,
      nombre: id,
      categoria: CategoriaMapa.servicios,
      punto: Punto(lat, lng),
      accesible: true,
      poligono: poli,
    );

void main() {
  group('duracionLegible', () {
    test('menos de un minuto nunca dice 0 min', () {
      expect(duracionLegible(Duration.zero), '< 1 min');
      expect(duracionLegible(const Duration(seconds: 29)), '< 1 min');
      expect(duracionLegible(const Duration(seconds: 59)), '< 1 min');
    });
    test('minutos y horas', () {
      expect(duracionLegible(const Duration(seconds: 60)), '1 min');
      expect(duracionLegible(const Duration(seconds: 95)), '2 min');
      expect(duracionLegible(const Duration(minutes: 60)), '1 h');
      expect(duracionLegible(const Duration(minutes: 65)), '1 h 5 min');
    });
  });

  group('yaEstasEnDestino', () {
    final destino = _lugar('d', 29.1200, -110.9600, poli: const [
      Punto(29.1198, -110.9602),
      Punto(29.1198, -110.9598),
      Punto(29.1202, -110.9598),
      Punto(29.1202, -110.9602),
    ]);
    test('mismo lugar', () {
      expect(yaEstasEnDestino(destino, destino), isTrue);
    });
    test('a ≤15 m', () {
      // ~11 m al norte de un destino sin polígono
      final sinPoli = _lugar('s', 29.1200, -110.9600);
      expect(yaEstasEnDestino(_lugar('o', 29.12010, -110.9600), sinPoli),
          isTrue);
      expect(yaEstasEnDestino(_lugar('o', 29.12030, -110.9600), sinPoli),
          isFalse);
    });
    test('dentro del polígono aunque esté a más de 15 m del punto', () {
      final grande = _lugar('g', 29.1200, -110.9600, poli: const [
        Punto(29.1190, -110.9610),
        Punto(29.1190, -110.9590),
        Punto(29.1210, -110.9590),
        Punto(29.1210, -110.9610),
      ]);
      expect(yaEstasEnDestino(_lugar('o', 29.1195, -110.9605), grande),
          isTrue);
    });
    test('lejos y fuera', () {
      expect(yaEstasEnDestino(_lugar('o', 29.1230, -110.9600), destino),
          isFalse);
    });
  });
}
