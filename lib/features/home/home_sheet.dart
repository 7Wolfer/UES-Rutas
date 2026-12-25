import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/animaciones.dart';
import '../../core/brand.dart';
import '../../core/compartir.dart';
import '../../core/movimiento.dart';
import '../../data/busqueda.dart';
import '../../data/eventos.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../design_system/widgets.dart';

/// Categoría elegida en los chips rápidos de la hoja (`null` = todas).
final categoriaRapidaProvider = StateProvider<CategoriaMapa?>((ref) => null);

class HomeSheet extends ConsumerStatefulWidget {
  const HomeSheet({super.key, required this.onLugarElegido});

  /// Se llama cuando el usuario elige un lugar (para centrar el mapa).
  final ValueChanged<Lugar> onLugarElegido;

  @override
  ConsumerState<HomeSheet> createState() => HomeSheetState();
}

class HomeSheetState extends ConsumerState<HomeSheet> {
  final _sheet = DraggableScrollableController();
  final _buscar = TextEditingController();
  Timer? _debounce;

  static const _colapsado = 0.24;
  static const _medio = 0.48;
  static const _expandido = 0.92;

  /// Fracción de la pantalla que ocupa la hoja en tamaño medio (donde queda
  /// al elegir un lugar).
  static const fraccionMedio = _medio;

  /// Fracción actual de la pantalla que ocupa la hoja.
  double get fraccionActual => _sheet.isAttached ? _sheet.size : _colapsado;

  void expandir() => _animar(_expandido);
  void colapsar() => _animar(_colapsado);
  void medio() => _animar(_medio);

  void _animar(double size) {
    if (!_sheet.isAttached) return;
    if ((_sheet.size - size).abs() < 0.02) return; // ya está ahí
    if (mounted && MediaQuery.disableAnimationsOf(context)) {
      _sheet.jumpTo(size);
      return;
    }
    _sheet.animateTo(size,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic);
  }

  void _alBuscar(String v) {
    _debounce?.cancel();
    if (v.trim().isEmpty) {
      ref.read(consultaBusquedaProvider.notifier).state = '';
      return;
    }
    ref.read(lugarSeleccionadoProvider.notifier).state = null;
    expandir();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (mounted) ref.read(consultaBusquedaProvider.notifier).state = v;
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _sheet.dispose();
    _buscar.dispose();
    super.dispose();
  }

  void _elegir(Lugar l) {
    ref.read(lugarSeleccionadoProvider.notifier).state = l.id;
    ref.read(lugaresGuardadosProvider.notifier).registrarReciente(l.id);
    widget.onLugarElegido(l);
    FocusScope.of(context).unfocus();
    medio();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final seleccionadoId = ref.watch(lugarSeleccionadoProvider);
    final consulta = ref.watch(consultaBusquedaProvider);
    final data = ref.watch(campusDataProvider).valueOrNull;
    final seleccionado = data?.lugar(seleccionadoId);

    // Sincroniza el texto si se limpió desde fuera.
    if (consulta.isEmpty && _buscar.text.isNotEmpty) _buscar.clear();

    return DraggableScrollableSheet(
      controller: _sheet,
      initialChildSize: _colapsado,
      minChildSize: _colapsado,
      maxChildSize: _expandido,
      snap: true,
      snapSizes: const [_colapsado, _medio, _expandido],
      builder: (context, scrollController) {
        return Material(
          color: cs.surface,
          elevation: 12,
          shadowColor: Colors.black38,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          clipBehavior: Clip.antiAlias,
          // Un solo CustomScrollView: la cabecera (asa + buscador) queda fija y
          // arrastrarla mueve la hoja; el contenido cambia con una transición.
          child: CustomScrollView(
            controller: scrollController,
            slivers: [
              PinnedHeaderSliver(
                child: ColoredBox(
                  color: cs.surface,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const HandleHoja(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                        child: CampoBusqueda(
                          controller: _buscar,
                          hintText: '¿A dónde vas?',
                          onChanged: _alBuscar,
                        ),
                      ),
                      _ChipsRapidos(onElegir: (c) {
                        ref.read(lugarSeleccionadoProvider.notifier).state =
                            null;
                        ref.read(categoriaRapidaProvider.notifier).state = c;
                        if (c != null) medio();
                      }),
                      Divider(height: 1, color: cs.outlineVariant),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: AnimatedSwitcher(
                  duration: Movimiento.de(context, Movimiento.media),
                  transitionBuilder: TransicionesUes.fadeThrough,
                  layoutBuilder: (actual, anteriores) => Stack(
                    alignment: Alignment.topCenter,
                    children: [...anteriores, if (actual != null) actual],
                  ),
                  child: seleccionado != null
                      ? _FichaLugar(
                          key: ValueKey('ficha-${seleccionado.id}'),
                          lugar: seleccionado,
                        )
                      : consulta.trim().isNotEmpty
                          ? _Resultados(
                              key: const ValueKey('resultados'),
                              onElegir: _elegir)
                          : _Directorio(
                              key: const ValueKey('directorio'),
                              onElegir: _elegir,
                            ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FichaLugar extends ConsumerWidget {
  const _FichaLugar({super.key, required this.lugar});
  final Lugar lugar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: lugar.categoria.color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(13),
                ),
                child:
                    Icon(lugar.categoria.icono, color: lugar.categoria.color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(lugar.nombre,
                        style: Theme.of(context).textTheme.titleLarge),
                    Text(lugar.categoria.etiqueta,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: cs.onSurfaceVariant,
                            )),
                  ],
                ),
              ),
              Builder(builder: (context) {
                final fav =
                    ref.watch(lugaresGuardadosProvider).esFavorito(lugar.id);
                return IconButton(
                  icon: Icon(fav ? Icons.star : Icons.star_border,
                      color: fav ? UesBrand.naranja : null),
                  tooltip:
                      fav ? 'Quitar de tus lugares' : 'Guardar en tus lugares',
                  onPressed: () => ref
                      .read(lugaresGuardadosProvider.notifier)
                      .alternarFavorito(lugar.id),
                );
              }),
              Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.ios_share),
                  tooltip: 'Compartir',
                  onPressed: () => compartir(
                    context,
                    titulo: '${lugar.nombre} — UES Rutas',
                    ruta: '/espacio/${lugar.id}',
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close),
                tooltip: 'Cerrar',
                onPressed: () =>
                    ref.read(lugarSeleccionadoProvider.notifier).state = null,
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (lugar.accesible) const PastillaAccesible(),
          if (lugar.descripcion.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(lugar.descripcion,
                style: Theme.of(context).textTheme.bodyLarge),
          ],
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: UesBrand.naranja,
                    foregroundColor: const Color(0xFF2A1200),
                  ),
                  onPressed: () => context.push('/ruta?destino=${lugar.id}'),
                  icon: const Icon(Icons.directions_walk),
                  label: const Text('Cómo llegar'),
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: () => context.push('/espacio/${lugar.id}'),
                child: const Text('Ficha'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Resultados extends ConsumerWidget {
  const _Resultados({super.key, required this.onElegir});
  final ValueChanged<Lugar> onElegir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final resultados = ref.watch(resultadosBusquedaProvider);
    final data = ref.watch(campusDataProvider).valueOrNull;
    if (resultados.isEmpty) {
      return const EstadoVacio(
        icono: Icons.search_off,
        titulo: 'Sin resultados',
        descripcion: 'Prueba con otro término.',
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
      child: Column(
        children: [
          for (var i = 0; i < resultados.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            AparicionEscalonada(
              key: ValueKey('res-${resultados[i].id}'),
              indice: i,
              child: _filaResultado(context, resultados[i], data),
            ),
          ],
        ],
      ),
    );
  }

  Widget _filaResultado(
      BuildContext context, ResultadoBusqueda r, CampusData? data) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: r.color.withValues(alpha: 0.14),
        child: Icon(r.icono, color: r.color, size: 20),
      ),
      title: Text(r.titulo, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(r.subtitulo),
      onTap: () {
        if (r.tipo == TipoResultado.docente) {
          context.push('/docente/${r.id}');
        } else {
          final l = data?.lugar(r.id);
          if (l != null) onElegir(l);
        }
      },
    );
  }
}

class _Directorio extends ConsumerWidget {
  const _Directorio({super.key, required this.onElegir});
  final ValueChanged<Lugar> onElegir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todos = ref.watch(directorioProvider);
    final filtro = ref.watch(categoriaRapidaProvider);
    if (todos.isEmpty) {
      return const EsqueletoPantalla(filas: 3);
    }

    final cs = Theme.of(context).colorScheme;
    final items = filtro == null ? todos : _soloCategoria(todos, filtro);

    final guardados = ref.watch(lugaresGuardadosProvider);
    final data = ref.watch(campusDataProvider).valueOrNull;
    List<Lugar> resolver(List<String> ids) => [
          for (final id in ids)
            if (data?.lugar(id) case final l?) l,
        ];
    final favoritos =
        filtro == null ? resolver(guardados.favoritos) : <Lugar>[];
    final recientes = filtro == null
        ? resolver(guardados.recientes
            .where((id) => !guardados.favoritos.contains(id))
            .toList())
        : <Lugar>[];

    Widget titulo(String t, IconData ic) => Padding(
          padding: const EdgeInsets.only(top: 8, bottom: 6),
          child: Row(
            children: [
              Icon(ic, size: 18, color: cs.primary),
              const SizedBox(width: 8),
              Text(t.toUpperCase(),
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700,
                        color: cs.onSurfaceVariant,
                      )),
            ],
          ),
        );

    final ahora = ref.watch(ahoraProvider)();
    final proximos = filtro == null
        ? eventosVigentes(
                ref.watch(eventosProvider).valueOrNull ?? const [], ahora)
            .take(3)
            .toList()
        : <Evento>[];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      child: Column(
        children: [
          if (proximos.isNotEmpty) ...[
            titulo(
                proximos.any((e) => e.esDe(ahora))
                    ? 'Hoy en el campus'
                    : 'Próximos eventos',
                Icons.event),
            for (final e in proximos) _filaEvento(context, e, data),
          ],
          if (favoritos.isNotEmpty) ...[
            titulo('Tus lugares', Icons.star),
            for (final l in favoritos) _filaLugar(l),
          ],
          if (recientes.isNotEmpty) ...[
            titulo('Recientes', Icons.history),
            for (final l in recientes) _filaLugar(l),
          ],
          for (final (i, it) in items.indexed)
            if (it is CategoriaMapa)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 6),
                child: Row(
                  children: [
                    Icon(it.icono, size: 18, color: it.color),
                    const SizedBox(width: 8),
                    Text(it.etiqueta.toUpperCase(),
                        style:
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  letterSpacing: 1,
                                  fontWeight: FontWeight.w700,
                                  color: cs.onSurfaceVariant,
                                )),
                  ],
                ),
              )
            else
              AparicionEscalonada(
                key: ValueKey('${filtro?.name}-${(it as Lugar).id}'),
                indice: i,
                child: _filaLugar(it),
              ),
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text('Datos de prueba · el catálogo real llega después',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: cs.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }

  static List<Object> _soloCategoria(List<Object> items, CategoriaMapa c) {
    final i = items.indexOf(c);
    if (i < 0) return const [];
    final fin = items.indexWhere((e) => e is CategoriaMapa, i + 1);
    return items.sublist(i, fin < 0 ? items.length : fin);
  }

  Widget _filaEvento(BuildContext context, Evento e, CampusData? data) {
    final lugar = data?.lugar(e.lugarId);
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: const Icon(Icons.event, size: 20, color: UesBrand.vino),
      title: Text(e.titulo),
      subtitle: Text(
          [fechaEventoLegible(e), if (lugar != null) lugar.nombre].join(' · ')),
      onTap: () => context.push('/evento/${e.id}'),
    );
  }

  Widget _filaLugar(Lugar l) {
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 8),
      leading: Container(
        width: 10,
        height: 10,
        decoration:
            BoxDecoration(color: l.categoria.color, shape: BoxShape.circle),
      ),
      title: Text(l.nombre),
      trailing: l.accesible
          ? const Icon(Icons.accessible, size: 16, color: Color(0xFF2457A6))
          : null,
      onTap: () => onElegir(l),
    );
  }
}

/// Fila horizontal de categorías para filtrar el directorio de un toque.
class _ChipsRapidos extends ConsumerWidget {
  const _ChipsRapidos({required this.onElegir});

  final ValueChanged<CategoriaMapa?> onElegir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categorias =
        ref.watch(directorioProvider).whereType<CategoriaMapa>().toList();
    final elegida = ref.watch(categoriaRapidaProvider);
    if (categorias.isEmpty) return const SizedBox(height: 4);
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        itemCount: categorias.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final c = categorias[i];
          return AparicionEscalonada(
            indice: i,
            child: Center(
              widthFactor: 1,
              child: ChipCategoria(
                etiqueta: c.etiqueta,
                color: c.color,
                icono: c.icono,
                seleccionado: elegida == c,
                onTap: () => onElegir(elegida == c ? null : c),
              ),
            ),
          );
        },
      ),
    );
  }
}
