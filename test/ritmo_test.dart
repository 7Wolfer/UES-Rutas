import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/data/routing.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';

void main() {
  const lenta = Settings(velocidad: VelocidadPreferida.lenta);
  const normal = Settings(velocidad: VelocidadPreferida.normal);
  const rapida = Settings(velocidad: VelocidadPreferida.rapida);
  const auto = Settings();

  test('el ritmo elegido cambia la velocidad usada para los tiempos', () {
    expect(velocidadMarcha(lenta, accesible: false), VelocidadMarcha.lenta);
    expect(velocidadMarcha(normal, accesible: true), VelocidadMarcha.normal);
    expect(velocidadMarcha(rapida, accesible: false), VelocidadMarcha.rapida);
    expect(velocidadMarcha(lenta, accesible: false),
        lessThan(velocidadMarcha(rapida, accesible: false)));
  });

  test('en automático depende de si la ruta es accesible', () {
    expect(velocidadMarcha(auto, accesible: true), VelocidadMarcha.lenta);
    expect(velocidadMarcha(auto, accesible: false), VelocidadMarcha.normal);
  });

  test('el ritmo se guarda y se recupera de las preferencias', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final c = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    await c
        .read(settingsProvider.notifier)
        .setVelocidad(VelocidadPreferida.rapida);
    final c2 = ProviderContainer(
        overrides: [sharedPrefsProvider.overrideWithValue(prefs)]);
    addTearDown(c2.dispose);
    expect(c2.read(settingsProvider).velocidad, VelocidadPreferida.rapida);
  });
}
