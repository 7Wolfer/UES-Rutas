import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/busqueda.dart';
import '../../data/providers.dart';
import '../../design_system/widgets.dart';

/// Pantalla de llegada desde un código QR pegado en el campus: «Estás aquí».
///
/// El lugar del QR queda fijado como origen; la persona solo elige a dónde ir.
class AquiScreen extends ConsumerStatefulWidget {
  const AquiScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<AquiScreen> createState() => _AquiScreenState();
}

class _AquiScreenState extends ConsumerState<AquiScreen> {
  String _consulta = '';

  @override
  Widget build(BuildContext context) {
    final campusAsync = ref.watch(campusDataProvider);
    if (campusAsync.isLoading) {
      return const Scaffold(body: SafeArea(child: EsqueletoPantalla()));
    }
    final campus = campusAsync.valueOrNull;
    final aqui = campus?.lugar(widget.id);
    if (campus == null || aqui == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EstadoVacio(
            icono: Icons.qr_code_2, titulo: 'No reconocemos este código'),
      );
    }
    final resultados = buscar(campus, _consulta)
        .where((r) => r.tipo == TipoResultado.lugar && r.id != aqui.id)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Estás aquí')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            20, 12, 20, 32 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          Text(aqui.nombre, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 4),
          Text('¿A dónde quieres ir?',
              style: Theme.of(context).textTheme.bodyLarge),
          const SizedBox(height: 16),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: 'Buscar un lugar',
            ),
            onChanged: (v) => setState(() => _consulta = v),
          ),
          const SizedBox(height: 8),
          for (final r in resultados)
            ListTile(
              leading: Icon(r.icono, color: r.color),
              title: Text(r.titulo),
              subtitle: Text(r.subtitulo),
              onTap: () => context.push(
                  '/ruta?origen=${Uri.encodeComponent(aqui.id)}&destino=${Uri.encodeComponent(r.id)}'),
            ),
        ],
      ),
    );
  }
}
