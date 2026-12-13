import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ues_rutas/design_system/widgets.dart';

void main() {
  testWidgets('EsqueletoPantalla muestra bloques y no se cuelga', (t) async {
    await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: EsqueletoPantalla())));
    await t.pumpAndSettle();
    expect(find.byType(EsqueletoCarga), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('NumeroAnimado llega al valor final', (t) async {
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NumeroAnimado(valor: 120, formatear: (v) => '${v.round()} m'),
      ),
    ));
    await t.pumpAndSettle();
    expect(find.text('120 m'), findsOneWidget);
  });
}
