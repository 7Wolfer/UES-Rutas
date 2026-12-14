import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/animaciones.dart';
import '../../core/hapticos.dart';
import '../../core/movimiento.dart';
import '../../data/avisos.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../design_system/widgets.dart';
import '../../services/ubicacion_service.dart';
import '../mapa/camara_animada.dart';
import '../mapa/capa_usuario.dart';
import '../mapa/mapa_campus.dart';
import 'filtro_categorias_sheet.dart';
import 'home_sheet.dart';

class MapaHomeScreen extends ConsumerStatefulWidget {
  const MapaHomeScreen({super.key});

  @override
  ConsumerState<MapaHomeScreen> createState() => _MapaHomeScreenState();
}

class _MapaHomeScreenState extends ConsumerState<MapaHomeScreen>
    with TickerProviderStateMixin {
  final _map = MapController();
  late final CamaraAnimada _camara;
  final _sheetKey = GlobalKey<HomeSheetState>();
  bool _buscandoUbicacion = false;

  @override
  void initState() {
    super.initState();
    _camara = CamaraAnimada(
      controller: _map,
      vsync: this,
      reducirMovimiento: () =>
          mounted && MediaQuery.disableAnimationsOf(context),
    );
  }

  @override
  void dispose() {
    _camara.dispose();
    _map.dispose();
    super.dispose();
  }

  /// Desplazamiento vertical (en píxeles) que deja el punto en el centro de
  /// la zona visible entre el borde superior y la hoja:
  /// `(topInset - tamañoHoja * alto) / 2`.
  Offset _desplazamientoPorHoja(double fraccionHoja) {
    final alto = MediaQuery.sizeOf(context).height;
    final topInset = MediaQuery.paddingOf(context).top;
    return Offset(0, (topInset - fraccionHoja * alto) / 2);
  }

  void _centrarEn(Lugar l) {
    // La hoja sube a tamaño medio al elegir un lugar: se compensa con ese
    // tamaño para que el pin quede visible por encima de ella.
    unawaited(_camara.animarA(
      l.punto.toLatLng(),
      zoom: 17.6,
      desplazamiento: _desplazamientoPorHoja(HomeSheetState.fraccionMedio),
    ));
  }

  Future<void> _miUbicacion() async {
    setState(() => _buscandoUbicacion = true);
    final r = await ref.read(posicionUsuarioProvider.notifier).localizar();
    if (!mounted) return;
    setState(() => _buscandoUbicacion = false);
    if (r.exito) {
      unawaited(_camara.animarA(
        r.posicion!,
        zoom: 17.5,
        desplazamiento:
            _desplazamientoPorHoja(_sheetKey.currentState?.fraccionActual ?? 0),
      ));
      return;
    }
    final (String texto, bool ajustes) = switch (r.estado) {
      EstadoUbicacion.servicioApagado => (
          'Activa la ubicación del dispositivo para verte en el mapa.',
          true,
        ),
      EstadoUbicacion.permisoBloqueado => (
          'El permiso de ubicación está bloqueado. Actívalo en los ajustes.',
          true,
        ),
      EstadoUbicacion.permisoDenegado => (
          'Necesitas permitir el acceso a tu ubicación.',
          false,
        ),
      _ => ('No se pudo obtener tu ubicación. Intenta de nuevo.', false),
    };
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(texto),
      action: ajustes
          ? SnackBarAction(
              label: 'Ajustes',
              onPressed: () {
                if (r.estado == EstadoUbicacion.servicioApagado) {
                  UbicacionService.instance.abrirAjustesUbicacion();
                } else {
                  UbicacionService.instance.abrirAjustesApp();
                }
              },
            )
          : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final oscuro = theme.brightness == Brightness.dark;
    final dataAsync = ref.watch(campusDataProvider);
    final estilo = ref.watch(estiloMapaProvider);
    final destacado = ref.watch(avisoDestacadoProvider);
    final ocultas = ref.watch(categoriasOcultasProvider);
    final (IconData iconoVista, String nombreVista) = switch (estilo) {
      EstiloMapa.estandar => (Icons.map_outlined, 'Estándar'),
      EstiloMapa.satelite => (Icons.satellite_alt_outlined, 'Satélite'),
      EstiloMapa.plano => (Icons.grid_on_outlined, 'Plano oficial'),
    };

    // Si se elige un lugar desde otra pestaña (Explorar → "Ver en el
    // mapa"), el mapa lo centra y la hoja muestra su ficha.
    ref.listen(lugarSeleccionadoProvider, (antes, id) {
      final l = dataAsync.valueOrNull?.lugar(id);
      if (l == null || id == antes) return;
      _centrarEn(l);
      _sheetKey.currentState?.medio();
    });

    final hayLugar = ref.watch(lugarSeleccionadoProvider) != null;
    return PopScope(
      // Con un lugar abierto, "atrás" lo cierra en vez de salir de la app.
      canPop: !hayLugar,
      onPopInvokedWithResult: (pop, _) {
        if (pop) return;
        ref.read(lugarSeleccionadoProvider.notifier).state = null;
        _sheetKey.currentState?.colapsar();
      },
      child: Scaffold(
        body: dataAsync.when(
          loading: () => const SafeArea(child: EsqueletoPantalla()),
          error: (e, _) => EstadoVacio(
            icono: Icons.cloud_off_outlined,
            titulo: 'No pudimos cargar el campus',
            descripcion: 'Revisa tu conexión e inténtalo de nuevo.',
            accion: FilledButton(
              onPressed: () => ref.invalidate(campusDataProvider),
              child: const Text('Reintentar'),
            ),
          ),
          data: (data) => Stack(
            children: [
              Positioned.fill(
                child: MapaCampus(
                  data: data,
                  controller: _map,
                  estilo: estilo,
                  oscuro: oscuro,
                  usuario: switch (ref.watch(posicionUsuarioProvider)) {
                    final pos? => UbicacionEnMapa(posicion: pos),
                    null => null,
                  },
                  onTapLugar: (l) {
                    ref.read(hapticosProvider).sentir(EventoHaptico.pin);
                    ref.read(lugarSeleccionadoProvider.notifier).state = l.id;
                    _centrarEn(l);
                    _sheetKey.currentState?.medio();
                  },
                  onTapMapa: () {
                    ref.read(lugarSeleccionadoProvider.notifier).state = null;
                    ref.read(consultaBusquedaProvider.notifier).state = '';
                    FocusScope.of(context).unfocus();
                    _sheetKey.currentState?.colapsar();
                  },
                ),
              ),

              // Sello UES y aviso destacado (arriba a la izquierda).
              Positioned(
                top: MediaQuery.paddingOf(context).top + 12,
                left: 14,
                right: 14 + 48 + 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _SelloUes(),
                    AnimatedSize(
                      duration: Movimiento.de(context, Movimiento.media),
                      curve: Movimiento.entrada,
                      alignment: Alignment.topLeft,
                      child: destacado == null
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: AparicionEscalonada(
                                key: ValueKey(destacado.id),
                                indice: 2,
                                child: _ChipAviso(aviso: destacado),
                              ),
                            ),
                    ),
                  ],
                ),
              ),

              // Controles del mapa agrupados (arriba a la derecha).
              Positioned(
                top: MediaQuery.paddingOf(context).top + 12,
                right: 14,
                child: GrupoControlesMapa(controles: [
                  ControlMapa(
                    icon: Icons.filter_alt_outlined,
                    tooltip: 'Filtrar lugares',
                    activo: ocultas.isNotEmpty,
                    onTap: () => mostrarFiltroCategorias(context, data),
                  ),
                  ControlMapa(
                    icon: iconoVista,
                    tooltip: 'Vista: $nombreVista. Toca para cambiar',
                    onTap: () {
                      // Estándar → Satélite → Plano → Estándar. La vista Plano
                      // solo si el catálogo trae el plano georreferenciado.
                      final hayPlano = data.info.planoOverlay != null;
                      final siguiente = switch (estilo) {
                        EstiloMapa.estandar => EstiloMapa.satelite,
                        EstiloMapa.satelite =>
                          hayPlano ? EstiloMapa.plano : EstiloMapa.estandar,
                        EstiloMapa.plano => EstiloMapa.estandar,
                      };
                      ref.read(estiloMapaProvider.notifier).elegir(siguiente);
                    },
                  ),
                  ControlMapa(
                    icon: Icons.my_location,
                    tooltip: 'Mi ubicación',
                    cargando: _buscandoUbicacion,
                    onTap: _miUbicacion,
                  ),
                ]),
              ),

              // Hoja inferior
              HomeSheet(key: _sheetKey, onLugarElegido: _centrarEn),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sello con el isotipo: identidad discreta sobre el mapa.
class _SelloUes extends StatelessWidget {
  const _SelloUes();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      elevation: 4,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset('assets/brand/ues_isotipo.svg',
                height: 22, excludeFromSemantics: true),
            const SizedBox(width: 8),
            Text(
              'UES Rutas',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: cs.primary,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Aviso destacado en formato compacto: un chip que lleva a la pestaña de
/// avisos, con una X para descartarlo.
class _ChipAviso extends ConsumerWidget {
  const _ChipAviso({required this.aviso});
  final Aviso aviso;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final color = aviso.categoria.color;
    return Material(
      color: cs.surface,
      elevation: 4,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.go('/notificaciones'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(aviso.categoria.icono, color: color, size: 16),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  aviso.titulo,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                tooltip: 'Descartar aviso',
                color: cs.onSurfaceVariant,
                onPressed: () => ref
                    .read(bannerDescartadoProvider.notifier)
                    .state = aviso.id,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
