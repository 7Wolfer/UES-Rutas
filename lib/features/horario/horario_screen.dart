import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/horario.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../design_system/widgets.dart';
import 'horario_controller.dart';

/// «Mi horario»: clases de la semana, próxima clase con Cómo llegar,
/// importación desde un docente y exportación a calendario (.ics).
class HorarioScreen extends ConsumerWidget {
  const HorarioScreen({super.key});

  Future<void> _exportar(BuildContext context, WidgetRef ref) async {
    final clases = ref.read(horarioProvider);
    final campus = ref.read(campusDataProvider).valueOrNull;
    final ics = generarIcsHorario(
      clases,
      primeraSemana: ref.read(ahoraProvider),
      nombreLugar: (id) => campus?.lugar(id)?.nombre,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(Uint8List.fromList(utf8.encode(ics)),
              mimeType: 'text/calendar', name: 'horario.ics')
        ],
        fileNameOverrides: ['horario.ics'],
        subject: 'Mi horario — UES Rutas',
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clases = ref.watch(horarioProvider);
    final campus = ref.watch(campusDataProvider).valueOrNull;
    final ahora = ref.watch(ahoraProvider);
    final cs = Theme.of(context).colorScheme;
    final proxima = proximaClase(clases, ahora);
    final curso = claseEnCurso(clases, ahora);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mi horario'),
        actions: [
          if (clases.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.event_available_outlined),
              tooltip: 'Exportar al calendario',
              onPressed: () => _exportar(context, ref),
            ),
          PopupMenuButton<String>(
            tooltip: 'Más opciones',
            onSelected: (v) {
              if (v == 'importar') _importar(context, ref);
              if (v == 'vaciar') ref.read(horarioProvider.notifier).vaciar();
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                  value: 'importar', child: Text('Importar de un docente')),
              if (clases.isNotEmpty)
                const PopupMenuItem(
                    value: 'vaciar', child: Text('Borrar todo el horario')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: campus == null ? null : () => _agregar(context, ref, campus),
        icon: const Icon(Icons.add),
        label: const Text('Agregar clase'),
      ),
      body: clases.isEmpty
          ? EstadoVacio(
              icono: Icons.calendar_view_week_outlined,
              titulo: 'Aún no tienes clases',
              descripcion: 'Agrégalas a mano o impórtalas de un docente para '
                  'ver cuál sigue y cómo llegar.',
              accion: OutlinedButton(
                onPressed: () => _importar(context, ref),
                child: const Text('Importar de un docente'),
              ),
            )
          : ListView(
              padding: EdgeInsets.fromLTRB(
                  16, 8, 16, 96 + MediaQuery.viewPaddingOf(context).bottom),
              children: [
                if (proxima != null)
                  _TarjetaProxima(
                    proxima: proxima,
                    ahora: ahora,
                    enCurso: curso,
                    lugar: campus?.lugar(proxima.clase.lugarId),
                  ),
                for (var d = 1; d <= 6; d++)
                  if (clases.any((c) => c.dia == d)) ...[
                    EncabezadoSeccion(nombresDia[d - 1]),
                    for (final c in clases.where((c) => c.dia == d))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Dismissible(
                          key: ValueKey(c),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(
                              color: cs.errorContainer,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Icon(Icons.delete_outline,
                                color: cs.onErrorContainer),
                          ),
                          onDismissed: (_) =>
                              ref.read(horarioProvider.notifier).quitar(c),
                          child: TarjetaUes(
                            onTap: () => context.push('/espacio/${c.lugarId}'),
                            child: ListTile(
                              title: Text(c.materia),
                              subtitle: Text([
                                c.horario,
                                campus?.lugar(c.lugarId)?.nombre ?? c.lugarId,
                                if (c.grupo.isNotEmpty) 'Grupo ${c.grupo}',
                              ].join(' · ')),
                              trailing: IconButton(
                                icon: const Icon(Icons.delete_outline),
                                tooltip: 'Quitar ${c.materia}',
                                onPressed: () => ref
                                    .read(horarioProvider.notifier)
                                    .quitar(c),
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

  Future<void> _importar(BuildContext context, WidgetRef ref) async {
    final campus = ref.read(campusDataProvider).valueOrNull;
    if (campus == null) return;
    final docentes =
        campus.docentes.where((d) => d.asignaciones.isNotEmpty).toList();
    final elegido = await showModalBottomSheet<Docente>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const ListTile(
              title: Text('Importar clases de un docente'),
              subtitle: Text('Se agregan sus clases a tu horario.'),
            ),
            for (final d in docentes)
              ListTile(
                title: Text(d.nombre),
                subtitle: Text('${d.asignaciones.length} clases'),
                onTap: () => Navigator.pop(context, d),
              ),
          ],
        ),
      ),
    );
    if (elegido == null || !context.mounted) return;
    final n = await ref
        .read(horarioProvider.notifier)
        .agregarVarias(elegido.asignaciones);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(n == 0
          ? 'Esas clases ya estaban en tu horario'
          : 'Se agregaron $n clases'),
    ));
  }

  Future<void> _agregar(
      BuildContext context, WidgetRef ref, CampusData campus) async {
    final c = await showDialog<Asignacion>(
      context: context,
      builder: (_) => _DialogoClase(campus: campus),
    );
    if (c != null) await ref.read(horarioProvider.notifier).agregar(c);
  }
}

class _TarjetaProxima extends StatelessWidget {
  const _TarjetaProxima({
    required this.proxima,
    required this.ahora,
    required this.enCurso,
    required this.lugar,
  });

  final ProximaClase proxima;
  final DateTime ahora;
  final Asignacion? enCurso;
  final Lugar? lugar;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final c = proxima.clase;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: TarjetaUes(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              enCurso != null
                  ? 'Ahora: ${enCurso!.materia}'
                  : 'Próxima clase · ${faltaPara(proxima.inicio, ahora)}',
              style: tt.labelLarge?.copyWith(color: cs.primary),
            ),
            const SizedBox(height: 4),
            Text(c.materia, style: tt.titleLarge),
            Text(
              '${nombresDia[c.dia - 1]} ${c.horario}'
              '${lugar != null ? ' · ${lugar!.nombre}' : ''}',
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            ),
            if (lugar != null) ...[
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () => context.push('/ruta?destino=${lugar!.id}'),
                icon: const Icon(Icons.directions_walk),
                label: const Text('Cómo llegar'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DialogoClase extends StatefulWidget {
  const _DialogoClase({required this.campus});

  final CampusData campus;

  @override
  State<_DialogoClase> createState() => _DialogoClaseState();
}

class _DialogoClaseState extends State<_DialogoClase> {
  final _materia = TextEditingController();
  final _grupo = TextEditingController();
  Lugar? _lugar;
  int _dia = 1;
  TimeOfDay _ini = const TimeOfDay(hour: 8, minute: 0);
  TimeOfDay _fin = const TimeOfDay(hour: 9, minute: 0);
  String? _error;

  @override
  void dispose() {
    _materia.dispose();
    _grupo.dispose();
    super.dispose();
  }

  Future<void> _hora(bool inicio) async {
    final t = await showTimePicker(
        context: context, initialTime: inicio ? _ini : _fin);
    if (t == null) return;
    setState(() => inicio ? _ini = t : _fin = t);
  }

  void _guardar() {
    if (_materia.text.trim().isEmpty) {
      setState(() => _error = 'Escribe el nombre de la materia');
      return;
    }
    if (_lugar == null) {
      setState(() => _error = 'Elige el salón o edificio');
      return;
    }
    if (_fin.hour * 60 + _fin.minute <= _ini.hour * 60 + _ini.minute) {
      setState(() => _error = 'La hora de fin debe ser después del inicio');
      return;
    }
    Navigator.pop(
      context,
      Asignacion(
        materia: _materia.text.trim(),
        grupo: _grupo.text.trim(),
        lugarId: _lugar!.id,
        dia: _dia,
        horaInicio: _ini.hour,
        minInicio: _ini.minute,
        horaFin: _fin.hour,
        minFin: _fin.minute,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Agregar clase'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _materia,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Materia'),
            ),
            TextField(
              controller: _grupo,
              decoration: const InputDecoration(labelText: 'Grupo (opcional)'),
            ),
            const SizedBox(height: 8),
            Autocomplete<Lugar>(
              displayStringForOption: (l) => l.nombre,
              optionsBuilder: (t) {
                final q = t.text.trim().toLowerCase();
                if (q.isEmpty) return const Iterable<Lugar>.empty();
                return widget.campus.lugares
                    .where((l) => l.nombre.toLowerCase().contains(q))
                    .take(8);
              },
              onSelected: (l) => _lugar = l,
              fieldViewBuilder: (context, ctl, foco, _) => TextField(
                controller: ctl,
                focusNode: foco,
                onChanged: (_) => _lugar = null,
                decoration: const InputDecoration(
                    labelText: 'Salón o edificio',
                    hintText: 'Empieza a escribir…'),
              ),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              initialValue: _dia,
              decoration: const InputDecoration(labelText: 'Día'),
              items: [
                for (var d = 1; d <= 6; d++)
                  DropdownMenuItem(value: d, child: Text(nombresDia[d - 1])),
              ],
              onChanged: (v) => setState(() => _dia = v ?? 1),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _hora(true),
                    child: Text('Inicia ${_ini.format(context)}'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _hora(false),
                    child: Text('Termina ${_fin.format(context)}'),
                  ),
                ),
              ],
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(_error!,
                    style: TextStyle(color: Theme.of(context).colorScheme.error)),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar')),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ],
    );
  }
}
