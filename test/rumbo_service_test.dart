import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/services/rumbo_service.dart';

void main() {
  test('normaliza y mide diferencias cruzando el norte', () {
    expect(normalizarGrados(-10), 350);
    expect(normalizarGrados(370), 10);
    expect(diferenciaAngular(350, 10), 20);
    expect(diferenciaAngular(10, 350), -20);
  });

  test('declinación: magnético a verdadero', () {
    expect(magneticoAVerdadero(0), closeTo(9.5, 1e-9));
    expect(magneticoAVerdadero(355), closeTo(4.5, 1e-9));
  });

  test('el suavizador no da la vuelta larga al cruzar 0°', () {
    final s = SuavizadorRumbo(factor: 0.5);
    expect(s.suavizar(350), 350);
    final v = s.suavizar(10);
    expect(v, closeTo(0, 1e-9));
  });

  test('elegirRumbo prefiere brújula y filtra GPS parado', () {
    expect(elegirRumbo(brujula: 90, gps: 10, velocidadMs: 2), 90);
    expect(elegirRumbo(gps: 45, velocidadMs: 1.2), 45);
    expect(elegirRumbo(gps: 45, velocidadMs: 0.1), isNull);
    expect(elegirRumbo(gps: 45), isNull);
  });

  test('rotación de cámara para rumbo arriba', () {
    expect(rotacionParaRumbo(null), 0);
    expect(rotacionParaRumbo(90), 270);
    expect(rotacionParaRumbo(0), 0);
  });

  test('promedio circular', () {
    expect(promedioCircular([350, 10]), closeTo(0, 1e-6));
  });
}
