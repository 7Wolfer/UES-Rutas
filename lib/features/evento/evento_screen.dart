import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/compartir.dart';
import '../../data/eventos.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../design_system/widgets.dart';
import '../mapa/mapa_campus.dart';

/// Detalle de un evento del campus: cuándo, dónde, mini-mapa, Cómo llegar,
/// compartir y agregar al calendario (.ics).
class EventoScreen extends ConsumerStatefulWidget {
  const EventoScreen({super.key, required this.id});

  final String id;

  @override
  ConsumerState<EventoScreen> createState() => _EventoScreenState();
}

class _EventoScreenState extends ConsumerState<EventoScreen> {
  final _map = MapController();

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _agregarAlCalendario(Evento e, Lugar? lugar) async {
    final ics = generarIcs(e, lugar: lugar?.nombre);
    final bytes = Uint8List.fromList(utf8.encode(ics));
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(bytes, mimeType: 'text/calendar', name: '${e.id}.ics')
        ],
        fileNameOverrides: ['${e.id}.ics'],
        subject: e.titulo,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final eventos = ref.watch(eventosProvider);
    final campusAsync = ref.watch(campusDataProvider);

    if (eventos.isLoading || campusAsync.isLoading) {
      return const Scaffold(body: SafeArea(child: EsqueletoPantalla()));
    }
    final campus = campusAsync.valueOrNull;
    final evento =
        eventos.valueOrNull?.where((e) => e.id == widget.id).firstOrNull;
    if (campus == null || evento == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EstadoVacio(
            icono: Icons.event_busy_outlined, titulo: 'Evento no encontrado'),
      );
    }
    final lugar = campus.lugar(evento.lugarId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Evento'),
        actions: [
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.ios_share),
              tooltip: 'Compartir',
              onPressed: () => compartir(
                context,
                titulo: '${evento.titulo} — UES Rutas',
                ruta: '/evento/${evento.id}',
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            20, 12, 20, 32 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          Text(evento.titulo, style: Theme.of(context).textTheme.headlineSmall),
          if (evento.ficticio) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text('Ejemplo',
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: cs.primary)),
              ),
            ),
          ],
          const SizedBox(height: 16),
          _Fila(icono: Icons.schedule, texto: fechaEventoLegible(evento)),
          if (lugar != null)
            _Fila(
              icono: Icons.place_outlined,
              texto: lugar.nombre,
              onTap: () => context.push('/espacio/${lugar.id}'),
            ),
          if (evento.descripcion.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(evento.descripcion,
                style: Theme.of(context).textTheme.bodyLarge),
          ],
          const SizedBox(height: 20),
          if (lugar != null)
            FilledButton.icon(
              onPressed: () => context.push('/ruta?destino=${lugar.id}'),
              icon: const Icon(Icons.directions_walk),
              label: const Text('Cómo llegar'),
            ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => _agregarAlCalendario(evento, lugar),
            icon: const Icon(Icons.event_available_outlined),
            label: const Text('Agregar al calendario'),
          ),
          if (lugar != null) ...[
            const SizedBox(height: 20),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(
                height: 220,
                child: ExcludeSemantics(
                  child: IgnorePointer(
                    child: MapaCampus(
                      data: campus,
                      controller: _map,
                      oscuro: Theme.of(context).brightness == Brightness.dark,
                      lugarDestacadoId: lugar.id,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila({required this.icono, required this.texto, this.onTap});
  final IconData icono;
  final String texto;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: onTap == null ? 0 : 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(icono, size: 20, color: cs.primary),
              const SizedBox(width: 12),
              Expanded(
                  child: Text(texto,
                      style: Theme.of(context).textTheme.bodyLarge)),
              if (onTap != null) const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}
