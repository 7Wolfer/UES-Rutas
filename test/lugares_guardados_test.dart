import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';

Future<ProviderContainer> _crear(Map<String, Object> inicial) async {
  SharedPreferences.setMockInitialValues(inicial);
  final prefs = await SharedPreferences.getInstance();
  final c = ProviderContainer(
      overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  test('alternar favorito lo agrega, lo quita y persiste', () async {
    final c = await _crear({});
    final n = c.read(lugaresGuardadosProvider.notifier);
    await n.alternarFavorito('a');
    await n.alternarFavorito('b');
    expect(c.read(lugaresGuardadosProvider).favoritos, ['b', 'a']);
    expect(c.read(lugaresGuardadosProvider).esFavorito('a'), isTrue);
    await n.alternarFavorito('a');
    expect(c.read(lugaresGuardadosProvider).esFavorito('a'), isFalse);

    final otro = await _crear({
      'lugares.favoritos': ['b']
    });
    expect(otro.read(lugaresGuardadosProvider).favoritos, ['b']);
  });

  test('recientes: sin repetir, más nuevo primero y con tope', () async {
    final c = await _crear({});
    final n = c.read(lugaresGuardadosProvider.notifier);
    for (final id in ['1', '2', '3', '4', '5', '6', '7']) {
      await n.registrarReciente(id);
    }
    await n.registrarReciente('4');
    final r = c.read(lugaresGuardadosProvider).recientes;
    expect(r.length, LugaresGuardadosController.maxRecientes);
    expect(r.first, '4');
    expect(r.where((e) => e == '4').length, 1);
    await n.borrarRecientes();
    expect(c.read(lugaresGuardadosProvider).recientes, isEmpty);
  });
}
