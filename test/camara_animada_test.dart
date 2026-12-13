import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:ues_rutas/features/mapa/camara_animada.dart';

class _Anfitrion extends StatefulWidget {
  const _Anfitrion({required this.controller, required this.alCrear});
  final MapController controller;
  final void Function(CamaraAnimada) alCrear;

  @override
  State<_Anfitrion> createState() => _AnfitrionState();
}

class _AnfitrionState extends State<_Anfitrion>
    with TickerProviderStateMixin {
  late final CamaraAnimada camara;

  @override
  void initState() {
    super.initState();
    camara = CamaraAnimada(
      controller: widget.controller,
      vsync: this,
      reducirMovimiento: () => false,
    );
    widget.alCrear(camara);
  }

  @override
  void dispose() {
    camara.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FlutterMap(
        mapController: widget.controller,
        options: const MapOptions(
          initialCenter: LatLng(29.0, -110.9),
          initialZoom: 17,
        ),
        children: const [],
      );
}

void main() {
  testWidgets('animarA con desplazamiento deja el punto sobre la hoja',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final controller = MapController();
    late CamaraAnimada camara;
    await tester.pumpWidget(MaterialApp(
      home: _Anfitrion(controller: controller, alCrear: (c) => camara = c),
    ));
    await tester.pump();

    const destino = LatLng(29.0821, -110.9559);
    const alto = 800.0; // alto lógico de la pantalla
    const topInset = 24.0;
    const hoja = 0.48;
    const desplazamiento = Offset(0, (topInset - hoja * alto) / 2);

    final fin =
        camara.animarA(destino, zoom: 17.6, desplazamiento: desplazamiento);
    await tester.pumpAndSettle();
    expect(await fin, isTrue);

    final cam = controller.camera;
    final pantalla = cam.project(destino) - cam.pixelOrigin;
    // Centro de la zona visible entre la barra superior y la hoja.
    const centroVisible = (topInset + alto * (1 - hoja)) / 2;
    expect(pantalla.y, closeTo(centroVisible, 1.0));
    expect(pantalla.y, lessThan(alto * (1 - hoja)));
    expect(pantalla.x, closeTo(200, 1.0));
  });
}
