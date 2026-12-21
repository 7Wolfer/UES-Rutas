import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/animaciones.dart';
import '../../core/compartir.dart';
import '../../core/formato.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../design_system/widgets.dart';

class DocenteScreen extends ConsumerWidget {
  const DocenteScreen({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(campusDataProvider);
    final cs = Theme.of(context).colorScheme;

    return data.when(
      loading: () => const Scaffold(body: SafeArea(child: EsqueletoPantalla())),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: EstadoVacio(
          icono: Icons.cloud_off_outlined,
          titulo: 'No pudimos cargar el campus',
          descripcion: 'Revisa tu conexión e inténtalo de nuevo.',
          accion: FilledButton(
            onPressed: () => ref.invalidate(campusDataProvider),
            child: const Text('Reintentar'),
          ),
        ),
      ),
      data: (campus) {
        final d = campus.docente(id);
        if (d == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EstadoVacio(
                icono: Icons.person_off_outlined,
                titulo: 'Docente no encontrado'),
          );
        }
        final oficina = campus.lugar(d.oficinaLugarId);
        final porDia = <int, List<Asignacion>>{};
        for (final a in [...d.asignaciones]
          ..sort((x, y) => x.horaInicio.compareTo(y.horaInicio))) {
          porDia.putIfAbsent(a.dia, () => []).add(a);
        }
        final dias = porDia.keys.toList()..sort();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Docente'),
            actions: [
              Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.ios_share),
                  tooltip: 'Compartir',
                  onPressed: () => compartir(
                    context,
                    titulo: '${d.nombre} — UES Rutas',
                    ruta: '/docente/${d.id}',
                  ),
                ),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.fromLTRB(
                20, 12, 20, 32 + MediaQuery.viewPaddingOf(context).bottom),
            children: [
              Row(
                children: [
                  AvatarDocente(iniciales: d.iniciales, radio: 30),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.nombre,
                            style: Theme.of(context).textTheme.headlineSmall),
                        Text(d.departamento,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: cs.onSurfaceVariant)),
                        if (d.ficticio) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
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
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (d.correo.isNotEmpty)
                _FilaInfo(icono: Icons.mail_outline, texto: d.correo),
              if (oficina != null)
                _FilaInfo(
                  icono: Icons.meeting_room_outlined,
                  texto: 'Oficina · ${oficina.nombre}',
                  onTap: () => context.push('/espacio/${oficina.id}'),
                ),
              const SizedBox(height: 20),
              const EncabezadoSeccion('Horario de clases'),
              if (dias.isEmpty)
                Text('Sin asignaciones registradas.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        )),
              for (final dia in dias) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 6),
                  child: Text(
                    diasSemana[dia - 1],
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(color: cs.primary),
                  ),
                ),
                ...porDia[dia]!.indexed.map((e) => AparicionEscalonada(
                      indice: e.$1,
                      child: _FilaClase(
                        asignacion: e.$2,
                        lugar: campus.lugar(e.$2.lugarId),
                      ),
                    )),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _FilaInfo extends StatelessWidget {
  const _FilaInfo({required this.icono, required this.texto, this.onTap});

  final IconData icono;
  final String texto;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            IconoCuadro(icono, tamano: 36),
            const SizedBox(width: 12),
            Expanded(
                child:
                    Text(texto, style: Theme.of(context).textTheme.bodyMedium)),
            if (onTap != null) const Icon(Icons.chevron_right, size: 20),
          ],
        ),
      ),
    );
  }
}

class _FilaClase extends StatelessWidget {
  const _FilaClase({required this.asignacion, required this.lugar});

  final Asignacion asignacion;
  final Lugar? lugar;

  @override
  Widget build(BuildContext context) {
    final a = asignacion;
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: TarjetaUes(
        onTap:
            lugar == null ? null : () => context.push('/espacio/${lugar!.id}'),
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('${a.materia}  ·  ${a.grupo}',
                      style: Theme.of(context).textTheme.titleSmall),
                ),
                Text(a.horario,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: cs.onSurfaceVariant,
                        )),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.place_outlined,
                    size: 16, color: cs.onSurfaceVariant),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    lugar?.nombre ?? 'Lugar por definir',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                  ),
                ),
                if (lugar != null)
                  TextButton.icon(
                    onPressed: () => context.push('/ruta?destino=${lugar!.id}'),
                    icon: const Icon(Icons.directions_walk, size: 18),
                    label: const Text('Ir'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
