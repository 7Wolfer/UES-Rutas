import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/design_system/widgets.dart';

void main() {
  Future<void> bombear(WidgetTester tester, ThemeData tema) async {
    await tester.pumpWidget(MaterialApp(
      theme: tema,
      home: Scaffold(
        body: EstadoVacio(
          icono: Icons.search_off,
          titulo: 'Sin resultados',
          descripcion: 'Prueba con otro término.',
          accion: OutlinedButton(
            onPressed: () {},
            child: const Text('Ver todas las categorías'),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  for (final claro in [true, false]) {
    final nombre = claro ? 'claro' : 'oscuro';
    testWidgets('estado vacío en modo $nombre: círculo, contraste y toque',
        (tester) async {
      final handle = tester.ensureSemantics();
      await bombear(tester, claro ? UesTheme.light : UesTheme.dark);

      expect(find.byKey(const ValueKey('estado_vacio_circulo')), findsOneWidget);
      expect(find.text('Sin resultados'), findsOneWidget);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });
  }
}
