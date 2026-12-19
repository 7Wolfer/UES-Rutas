import 'package:flutter/material.dart';

/// Carga una pantalla secundaria bajo demanda (`import ... deferred as`) para
/// que el archivo principal de la web sea más liviano y abra más rápido en
/// el móvil. Mientras llega el código muestra un indicador discreto.
class CargaDiferida extends StatefulWidget {
  const CargaDiferida({
    super.key,
    required this.cargar,
    required this.construir,
  });

  /// Normalmente `biblioteca.loadLibrary`.
  final Future<void> Function() cargar;

  /// Se llama cuando la biblioteca ya está disponible.
  final Widget Function() construir;

  @override
  State<CargaDiferida> createState() => _EstadoCargaDiferida();
}

class _EstadoCargaDiferida extends State<CargaDiferida> {
  late final Future<void> _futuro = widget.cargar();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _futuro,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.done && !snap.hasError) {
          return widget.construir();
        }
        return Scaffold(
          appBar: AppBar(),
          body: Center(
            child: snap.hasError
                ? const Text('No se pudo cargar la pantalla. Intenta de nuevo.')
                : const CircularProgressIndicator(),
          ),
        );
      },
    );
  }
}
