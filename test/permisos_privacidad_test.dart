import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/features/ajustes/aviso_privacidad.dart';
import 'package:ues_rutas/features/ajustes/permisos_privacidad_screen.dart';
import 'package:ues_rutas/services/permisos_service.dart';

class _Falsos extends PermisosService {
  _Falsos(this.ubicacion, this.avisos);
  EstadoPermiso ubicacion;
  EstadoPermiso avisos;
  int pedidos = 0;

  @override
  Future<EstadoPermiso> estadoUbicacion() async => ubicacion;
  @override
  Future<EstadoPermiso> estadoNotificaciones() async => avisos;
  @override
  Future<ResultadoPermiso> pedirUbicacion() async {
    pedidos++;
    ubicacion = EstadoPermiso.concedido;
    return ResultadoPermiso.concedido;
  }
}

Future<void> _abrir(WidgetTester t, _Falsos f) async {
  await t.pumpWidget(ProviderScope(
    overrides: [permisosServiceProvider.overrideWithValue(f)],
    child: const MaterialApp(home: PermisosPrivacidadScreen()),
  ));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('muestra el estado de cada permiso y el borrador del aviso',
      (t) async {
    await _abrir(
        t, _Falsos(EstadoPermiso.concedido, EstadoPermiso.noConcedido));
    expect(find.text('Estado: Permitido'), findsOneWidget);
    expect(find.text('Estado: No permitido'), findsOneWidget);
    expect(find.text(avisoBorrador), findsOneWidget);
  });

  testWidgets('Permitir pide el permiso y se actualiza el estado', (t) async {
    final f = _Falsos(EstadoPermiso.noConcedido, EstadoPermiso.noDisponible);
    await _abrir(t, f);
    expect(f.pedidos, 0, reason: 'abrir la pantalla no debe pedir nada');
    await t.tap(find.text('Permitir'));
    await t.pumpAndSettle();
    expect(f.pedidos, 1);
    expect(find.text('Estado: Permitido'), findsOneWidget);
  });

  testWidgets('se vuelve a consultar al regresar a la app', (t) async {
    final f = _Falsos(EstadoPermiso.bloqueado, EstadoPermiso.noDisponible);
    await _abrir(t, f);
    expect(find.text('Estado: Bloqueado en el sistema'), findsOneWidget);
    f.ubicacion = EstadoPermiso.concedido;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('Estado: Permitido'), findsOneWidget);
  });

  test('web/privacidad.html tiene las mismas secciones que la app', () {
    final html = File('web/privacidad.html').readAsStringSync();
    expect(html, contains(avisoBorrador));
    for (final s in avisoPrivacidad) {
      expect(html, contains(s.titulo));
    }
  });
}
