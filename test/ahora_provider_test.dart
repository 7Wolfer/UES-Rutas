import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/data/providers.dart';

void main() {
  test('ahoraProvider entrega la hora al momento de consultarla', () {
    var reloj = DateTime(2026, 12, 25, 23, 0);
    final c = ProviderContainer(
      overrides: [ahoraProvider.overrideWithValue(() => reloj)],
    );
    addTearDown(c.dispose);
    expect(c.read(ahoraProvider)(), DateTime(2026, 12, 25, 23, 0));
    reloj = DateTime(2026, 12, 26, 0, 1);
    expect(c.read(ahoraProvider)(), DateTime(2026, 12, 26, 0, 1),
        reason: 'no debe quedarse con el día anterior');
  });

  test('por omisión usa el reloj real', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final antes = DateTime.now();
    final v = c.read(ahoraProvider)();
    expect(v.isBefore(antes), isFalse);
  });
}
