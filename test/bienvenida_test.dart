import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/router.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/bienvenida/bienvenida_screen.dart';
import 'package:ues_rutas/services/permisos_service.dart';

class _PermisosFalsos extends PermisosService {
  int pedidos = 0;
  @override
  Future<ResultadoPermiso> pedirUbicacion() async {
    pedidos++;
    return ResultadoPermiso.concedido;
  }

  @override
  Future<ResultadoPermiso> pedirNotificaciones() async {
    pedidos++;
    return ResultadoPermiso.concedido;
  }
}

Future<(ProviderContainer, _PermisosFalsos)> _contenedor(
    Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues(prefs);
  final p = await SharedPreferences.getInstance();
  final falsos = _PermisosFalsos();
  final c = ProviderContainer(overrides: [
    sharedPrefsProvider.overrideWithValue(p),
    permisosServiceProvider.overrideWithValue(falsos),
  ]);
  addTearDown(c.dispose);
  return (c, falsos);
}

void main() {
  testWidgets('sin haberla visto, "/" muestra la bienvenida y no pide permisos',
      (t) async {
    final (c, falsos) = await _contenedor({});
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: Consumer(
        builder: (context, ref, _) =>
            MaterialApp.router(routerConfig: ref.watch(routerProvider)),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('Encuentra lo que buscas'), findsOneWidget);
    expect(falsos.pedidos, 0);
  });

  testWidgets('un enlace compartido no se bloquea con la bienvenida',
      (t) async {
    final (c, _) = await _contenedor({});
    final router = c.read(routerProvider);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(routerConfig: router),
    ));
    router.go('/espacio/lug_acceso_principal');
    await t.pumpAndSettle();
    expect(find.text('Encuentra lo que buscas'), findsNothing);
  });

  testWidgets(
      'recorrer la bienvenida pide permisos solo tras la explicación y '
      'queda marcada como vista', (t) async {
    final (c, falsos) = await _contenedor({});
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const BienvenidaScreen()),
    ]);
    await t.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp.router(routerConfig: router),
    ));
    await t.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await t.tap(find.text('Siguiente'));
      await t.pumpAndSettle();
    }
    expect(find.text('Tu privacidad, primero'), findsOneWidget);

    await t.tap(find.text('Activar ubicación'));
    await t.pumpAndSettle();
    expect(falsos.pedidos, 0, reason: 'antes de la explicación no se pide');
    await t.tap(find.text('Continuar'));
    await t.pumpAndSettle();
    expect(falsos.pedidos, 1);
    expect(find.text('Ubicación activada'), findsOneWidget);

    await t.tap(find.text('Activar avisos'));
    await t.pumpAndSettle();
    await t.tap(find.text('Ahora no'));
    await t.pumpAndSettle();
    expect(falsos.pedidos, 1);

    await t.tap(find.text('Empezar'));
    await t.pumpAndSettle();
    expect(c.read(sharedPrefsProvider).getBool('bienvenida.vista'), isTrue);
  });
}
