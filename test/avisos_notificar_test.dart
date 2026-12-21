import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/data/avisos.dart';

Aviso _a(String id, CategoriaAviso c) => Aviso(
    id: id, fecha: DateTime(2026, 1, 1), titulo: id, cuerpo: '', categoria: c);

void main() {
  final todos = [
    _a('1', CategoriaAviso.importante),
    _a('2', CategoriaAviso.ruta),
    _a('3', CategoriaAviso.evento),
    _a('4', CategoriaAviso.general),
  ];

  test('respeta categorías activadas, leídos y ya avisados', () {
    final r = avisosPorNotificar(
      avisos: todos,
      leidos: {'4'},
      yaAvisados: {'2'},
      importantes: true,
      rutas: true,
      eventos: false,
    );
    expect(r.map((a) => a.id), ['1']);
  });

  test('un aviso ya notificado no vuelve a salir', () {
    final r = avisosPorNotificar(
      avisos: todos,
      leidos: {},
      yaAvisados: {'1', '2', '3', '4'},
      importantes: true,
      rutas: true,
      eventos: true,
    );
    expect(r, isEmpty);
  });
}
