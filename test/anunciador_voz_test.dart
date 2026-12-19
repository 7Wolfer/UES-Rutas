import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/data/routing.dart';
import 'package:ues_rutas/features/navegacion/anunciador_voz.dart';
import 'package:ues_rutas/features/navegacion/navegacion_controller.dart';
import 'package:ues_rutas/services/voz_service.dart';

class _VozFalsa implements VozService {
  final dichos = <String>[];
  int paradas = 0;
  @override
  Future<void> hablar(String texto) async => dichos.add(texto);
  @override
  Future<void> detener() async => paradas++;
}

void main() {
  const pasos = [
    PasoRuta(Icons.directions_walk, 'Camina al norte', distanciaM: 50),
    PasoRuta(Icons.turn_left, 'Gira a la izquierda', distanciaM: 30),
    PasoRuta(Icons.flag, 'Llegas al Edificio H'),
  ];
  EstadoNavegacion est(FaseNavegacion f, [int i = 0]) =>
      EstadoNavegacion(fase: f, indicePaso: i);

  test('dice cada paso una sola vez', () async {
    final voz = _VozFalsa();
    final a = AnunciadorVoz(voz, destino: 'Edificio H');
    await a.alCambiar(est(FaseNavegacion.preparando), pasos);
    await a.alCambiar(est(FaseNavegacion.navegando), pasos);
    await a.alCambiar(est(FaseNavegacion.navegando), pasos);
    await a.alCambiar(est(FaseNavegacion.navegando, 1), pasos);
    expect(voz.dichos, ['Camina al norte', 'Gira a la izquierda']);
  });

  test('avisa el desvío, la ruta nueva y la llegada', () async {
    final voz = _VozFalsa();
    final a = AnunciadorVoz(voz, destino: 'Edificio H');
    await a.alCambiar(est(FaseNavegacion.navegando), pasos);
    await a.alCambiar(est(FaseNavegacion.recalculando, 1), pasos);
    await a.alCambiar(est(FaseNavegacion.navegando), pasos);
    await a.alCambiar(est(FaseNavegacion.llegada, 2), pasos);
    expect(voz.dichos, [
      'Camina al norte',
      'Recalculando la ruta',
      'Ruta actualizada. Camina al norte',
      'Llegaste a Edificio H',
    ]);
  });

  test('silenciada no habla y detiene la voz en curso', () async {
    final voz = _VozFalsa();
    final a = AnunciadorVoz(voz, destino: 'Edificio H');
    await a.silenciar();
    await a.alCambiar(est(FaseNavegacion.navegando), pasos);
    expect(voz.dichos, isEmpty);
    expect(voz.paradas, 1);
    a.activa = true;
    await a.alCambiar(est(FaseNavegacion.navegando, 1), pasos);
    expect(voz.dichos, ['Gira a la izquierda']);
  });
}
