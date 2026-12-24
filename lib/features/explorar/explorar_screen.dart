import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/animaciones.dart';
import '../../core/brand.dart';
import '../../core/movimiento.dart';
import '../../data/busqueda.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../design_system/widgets.dart';
import '../busqueda/busqueda_screen.dart';

/// Pestaña "Explorar": el campus por categorías y la búsqueda completa.
class ExplorarScreen extends ConsumerStatefulWidget {
  const ExplorarScreen({super.key});

  @override
  ConsumerState<ExplorarScreen> createState() => _ExplorarScreenState();
}

class _ExplorarScreenState extends ConsumerState<ExplorarScreen> {
  final _buscar = TextEditingController();
  Timer? _debounce;
  String _consulta = '';
  CategoriaMapa? _categoria;

  @override
  void dispose() {
    _debounce?.cancel();
    _buscar.dispose();
    super.dispose();
  }

  void _alBuscar(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _consulta = v.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(campusDataProvider).valueOrNull;
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final porCategoria = <CategoriaMapa, List<Lugar>>{};
    for (final l in data?.lugares ?? const <Lugar>[]) {
      porCategoria.putIfAbsent(l.categoria, () => []).add(l);
    }
    final categorias = ordenCategorias.where(porCategoria.containsKey).toList();
    final lugares = [
      for (final c in categorias)
        if (_categoria == null || _categoria == c) ...porCategoria[c]!,
    ]..sort((a, b) => a.nombre.compareTo(b.nombre));
    final resultados = (data == null || _consulta.isEmpty)
        ? const <ResultadoBusqueda>[]
        : buscar(data, _consulta);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const SliverAppBar.medium(title: Text('Explorar')),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: CampoBusqueda(
                controller: _buscar,
                hintText: 'Aula, servicio o docente',
                onChanged: _alBuscar,
              ),
            ),
          ),
          if (data == null)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_consulta.isNotEmpty) ...[
            if (resultados.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EstadoVacio(
                  icono: Icons.search_off,
                  titulo: 'Sin resultados',
                  descripcion: 'Prueba con otro término.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                sliver: SliverList.separated(
                  itemCount: resultados.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, i) => AparicionEscalonada(
                    key: ValueKey('r-${resultados[i].id}'),
                    indice: i,
                    child: FilaResultadoBusqueda(resultado: resultados[i]),
                  ),
                ),
              ),
          ] else ...[
            const SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 0),
              sliver: SliverToBoxAdapter(
                child: EncabezadoSeccion('Categorías'),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: 220,
                  // Crece con el tamaño del texto para que no se corte.
                  mainAxisExtent: 72 +
                      100 *
                          (MediaQuery.textScalerOf(context).scale(14) / 14 - 1),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                ),
                itemCount: categorias.length,
                itemBuilder: (context, i) {
                  final c = categorias[i];
                  return AparicionEscalonada(
                    indice: i,
                    child: _TarjetaCategoria(
                      categoria: c,
                      cuenta: porCategoria[c]!.length,
                      seleccionada: _categoria == c,
                      onTap: () => setState(
                          () => _categoria = _categoria == c ? null : c),
                    ),
                  );
                },
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              sliver: SliverToBoxAdapter(
                child: EncabezadoSeccion(
                  _categoria == null
                      ? 'Todos los lugares'
                      : _categoria!.etiqueta,
                  accion: _categoria == null
                      ? null
                      : TextButton(
                          onPressed: () => setState(() => _categoria = null),
                          child: const Text('Ver todos'),
                        ),
                ),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              sliver: SliverList.separated(
                itemCount: lugares.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) => AparicionEscalonada(
                  key: ValueKey('${_categoria?.name}-${lugares[i].id}'),
                  indice: i,
                  child: _FilaLugar(lugar: lugares[i]),
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                child: Text(
                  'Datos de prueba · el catálogo real llega después',
                  textAlign: TextAlign.center,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TarjetaCategoria extends StatelessWidget {
  const _TarjetaCategoria({
    required this.categoria,
    required this.cuenta,
    required this.seleccionada,
    required this.onTap,
  });

  final CategoriaMapa categoria;
  final int cuenta;
  final bool seleccionada;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final color = categoria.color;
    // En oscuro los colores de categoría se aclaran para el ícono.
    final tinta = oscuro ? Color.lerp(color, Colors.white, 0.45)! : color;
    return Semantics(
      button: true,
      selected: seleccionada,
      label: '${categoria.etiqueta}, $cuenta '
          '${cuenta == 1 ? 'lugar' : 'lugares'}',
      excludeSemantics: true,
      child: Presionable(
        child: AnimatedContainer(
          duration: Movimiento.de(context, Movimiento.rapida),
          curve: Movimiento.estandar,
          decoration: BoxDecoration(
            color: seleccionada
                ? color.withValues(alpha: oscuro ? 0.28 : 0.14)
                : (Theme.of(context).cardTheme.color ?? cs.surface),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: seleccionada ? tinta : cs.outlineVariant,
              width: seleccionada ? 1.5 : 1,
            ),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: oscuro ? 0.3 : 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(categoria.icono, size: 20, color: tinta),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            categoria.etiqueta,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '$cuenta ${cuenta == 1 ? 'lugar' : 'lugares'}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilaLugar extends ConsumerWidget {
  const _FilaLugar({required this.lugar});

  final Lugar lugar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final c = lugar.categoria;
    return TarjetaUes(
      padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
      onTap: () => context.push('/espacio/${lugar.id}'),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: c.color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(lugar.nombre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall),
                Text(c.etiqueta,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          if (lugar.accesible) const PastillaAccesible(compacta: true),
          IconButton(
            icon: const Icon(Icons.near_me_outlined),
            tooltip: 'Ver ${lugar.nombre} en el mapa',
            color: cs.primary,
            onPressed: () {
              ref.read(lugarSeleccionadoProvider.notifier).state = lugar.id;
              context.go('/');
            },
          ),
        ],
      ),
    );
  }
}
