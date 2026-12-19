import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/routing.dart';
import '../../design_system/widgets.dart';
import '../../services/posicion/fuente_gps.dart';
import '../../services/posicion/fuente_simulada.dart';
import '../../services/posicion/lectura_posicion.dart';
import '../../services/voz_service.dart';
import '../mapa/capa_usuario.dart';
import '../mapa/mapa_campus.dart';
import '../ruta/texto_ruta.dart';
import 'anunciador_voz.dart';
import 'navegacion_controller.dart';

/// Navegación guiada: banner con el paso actual, mapa que sigue a la persona y
/// panel con tiempo, distancia y hora de llegada. Con [simulada] recorre la
/// ruta sin GPS ("Vista previa").
class NavegacionScreen extends ConsumerStatefulWidget {
  const NavegacionScreen({
    super.key,
    required this.destinoId,
    this.origenId = 'lug_acceso_principal',
    this.accesible = false,
    this.simulada = false,
  });

  final String destinoId;
  final String origenId;
  final bool accesible;
  final bool simulada;

  @override
  ConsumerState<NavegacionScreen> createState() => _NavegacionScreenState();
}

class _NavegacionScreenState extends ConsumerState<NavegacionScreen> {
  final _map = MapController();
  NavegacionController? _ctrl;
  void Function()? _quitarEscucha;
  EstadoNavegacion _estado = const EstadoNavegacion();
  bool _sinPermiso = false;
  AnunciadorVoz? _voz;
  PantallaEncendida? _pantalla;
  bool _vozActiva = true;

  @override
  void dispose() {
    _quitarEscucha?.call();
    unawaited(_voz?.detener() ?? Future<void>.value());
    unawaited(_pantalla?.liberar() ?? Future<void>.value());
    _ctrl?.dispose();
    super.dispose();
  }

  void _preparar(CampusData campus, MotorRutas motor, Lugar origen,
      Lugar destino, RutaCalculada ruta) {
    final pasos = motor.describir(ruta, origen: origen, destino: destino);
    final FuentePosicion fuente = widget.simulada
        ? FuenteSimulada(ruta: ruta.puntos, multiplicador: 2)
        : FuenteGps();
    final ctrl = NavegacionController(
      ruta: ruta,
      pasos: pasos,
      fuente: fuente,
      poligonoDestino: destino.poligono,
      alDesviarse: (l) => _recalcular(motor, destino, l),
    );
    _ctrl = ctrl;
    final voz = AnunciadorVoz(ref.read(vozProvider),
        destino: destino.nombre, activa: _vozActiva);
    _voz = voz;
    _pantalla = ref.read(pantallaEncendidaProvider);
    unawaited(_pantalla!.activar());
    _estado = EstadoNavegacion(restanteM: ruta.distancia);
    _quitarEscucha = ctrl.addListener((e) {
      if (!mounted) return;
      setState(() => _estado = e);
      _seguir(e);
      unawaited(voz.alCambiar(e, ctrl.pasos));
    }, fireImmediately: false);
    unawaited(ctrl.iniciar().then((ok) {
      if (mounted && !ok) setState(() => _sinPermiso = true);
    }));
  }

  void _recalcular(MotorRutas motor, Lugar destino, LecturaPosicion l) {
    final ctrl = _ctrl;
    if (ctrl == null) return;
    final aqui = Lugar.miUbicacion(LatLng(l.lat, l.lng));
    final nueva = motor.calcular(
        origen: aqui, destino: destino, accesible: widget.accesible);
    if (nueva.sinRuta) return;
    ctrl.nuevaRuta(
        nueva, motor.describir(nueva, origen: aqui, destino: destino));
  }

  void _seguir(EstadoNavegacion e) {
    final p = e.puntoEnRuta;
    if (p == null || !e.enCurso) return;
    try {
      _map.move(p.toLatLng(), 18.5);
    } catch (_) {
      // El mapa aún no está montado: se ignora este cuadro.
    }
  }

  void _alternarVoz() {
    final voz = _voz;
    if (voz == null) return;
    setState(() => _vozActiva = !_vozActiva);
    if (_vozActiva) {
      voz.activa = true;
    } else {
      unawaited(voz.silenciar());
    }
  }

  Future<void> _confirmarTerminar() async {
    final salir = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('¿Terminar el recorrido?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Seguir')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Terminar')),
        ],
      ),
    );
    if (salir != true) return;
    await _ctrl?.terminar();
    if (mounted) _cerrar();
  }

  void _cerrar() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(campusDataProvider);
    final motor = ref.watch(motorRutasProvider);
    final oscuro = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmarTerminar());
      },
      child: Scaffold(
        body: data.when(
          loading: () => const EsqueletoPantalla(),
          error: (e, _) => const EstadoVacio(
            icono: Icons.cloud_off_outlined,
            titulo: 'No pudimos cargar el campus',
          ),
          data: (campus) {
            final origen = campus.lugar(widget.origenId);
            final destino = campus.lugar(widget.destinoId);
            if (origen == null || destino == null || motor == null) {
              return const EstadoVacio(
                icono: Icons.wrong_location_outlined,
                titulo: 'No se pudo preparar el recorrido',
              );
            }
            final ruta = ref.watch(rutaProvider(SolicitudRuta(
              origenId: origen.id,
              destinoId: destino.id,
              accesible: widget.accesible,
            )));
            if (ruta == null) return const EsqueletoPantalla();
            if (ruta.sinRuta) {
              return const EstadoVacio(
                icono: Icons.error_outline,
                titulo: 'Sin ruta disponible',
              );
            }
            if (_ctrl == null) _preparar(campus, motor, origen, destino, ruta);
            return _cuerpo(context, campus, destino, oscuro);
          },
        ),
      ),
    );
  }

  Widget _cuerpo(
      BuildContext context, CampusData campus, Lugar destino, bool oscuro) {
    final ctrl = _ctrl!;
    final e = _estado;
    final pasos = ctrl.pasos;
    final paso =
        pasos.isEmpty ? null : pasos[e.indicePaso.clamp(0, pasos.length - 1)];
    final llegada = e.fase == FaseNavegacion.llegada;
    final p = e.puntoEnRuta;
    final velocidad =
        widget.accesible ? VelocidadMarcha.lenta : VelocidadMarcha.normal;
    final restante = Duration(seconds: (e.restanteM / velocidad).round());
    final hora = TimeOfDay.fromDateTime(DateTime.now().add(restante));

    return Stack(
      children: [
        Positioned.fill(
          child: MapaCampus(
            data: campus,
            controller: _map,
            oscuro: oscuro,
            ruta: ctrl.ruta,
            avanceRuta: e.avanceM,
            lugarDestacadoId: destino.id,
            usuario: p == null
                ? null
                : UbicacionEnMapa(
                    posicion: p.toLatLng(),
                    precisionM: e.ultima?.precisionM,
                    rumbo: e.ultima?.rumboGrados,
                  ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: _Banner(
              icono: llegada ? Icons.flag : (paso?.icono ?? Icons.navigation),
              texto: switch (e.fase) {
                FaseNavegacion.preparando => _sinPermiso
                    ? 'Activa la ubicación para navegar'
                    : 'Preparando el recorrido…',
                FaseNavegacion.recalculando => 'Recalculando la ruta…',
                FaseNavegacion.llegada => 'Llegaste a ${destino.nombre}',
                _ => paso?.texto ?? 'Sigue la ruta',
              },
              aviso: e.fase == FaseNavegacion.recalculando,
              simulada: widget.simulada,
              vozActiva: _vozActiva,
              onVoz: _alternarVoz,
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: _Panel(
            minutos: llegada ? '¡Listo!' : duracionLegible(restante),
            distancia: '${e.restanteM.round()} m',
            hora: llegada ? '—' : hora.format(context),
            etiquetaBoton: llegada ? 'Cerrar' : 'Terminar',
            onBoton: llegada ? _cerrar : _confirmarTerminar,
          ),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(
      {required this.icono,
      required this.texto,
      required this.aviso,
      required this.simulada,
      required this.vozActiva,
      required this.onVoz});
  final IconData icono;
  final String texto;
  final bool aviso;
  final bool simulada;
  final bool vozActiva;
  final VoidCallback onVoz;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fondo = aviso ? cs.tertiaryContainer : cs.primary;
    final tinta = aviso ? cs.onTertiaryContainer : cs.onPrimary;
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: fondo, borderRadius: BorderRadius.circular(20)),
        child: Row(
          children: [
            Icon(icono, color: tinta, size: 32),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (simulada)
                    Text('VISTA PREVIA',
                        style: Theme.of(context)
                            .textTheme
                            .labelSmall
                            ?.copyWith(color: tinta)),
                  Text(texto,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(color: tinta)),
                ],
              ),
            ),
            IconButton(
              tooltip: vozActiva ? 'Silenciar la voz' : 'Activar la voz',
              onPressed: onVoz,
              icon: Icon(vozActiva ? Icons.volume_up : Icons.volume_off,
                  color: tinta),
            ),
          ],
        ),
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel(
      {required this.minutos,
      required this.distancia,
      required this.hora,
      required this.etiquetaBoton,
      required this.onBoton});
  final String minutos;
  final String distancia;
  final String hora;
  final String etiquetaBoton;
  final VoidCallback onBoton;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    Widget dato(String valor, String etiqueta) => Expanded(
          child: Column(
            children: [
              Text(valor, style: tt.titleLarge),
              Text(etiqueta,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
            ],
          ),
        );
    return SafeArea(
      child: Container(
        margin: const EdgeInsets.all(12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: cs.surface, borderRadius: BorderRadius.circular(20)),
        child: Row(
          children: [
            dato(minutos, 'Tiempo'),
            dato(distancia, 'Falta'),
            dato(hora, 'Llegas'),
            FilledButton(onPressed: onBoton, child: Text(etiquetaBoton)),
          ],
        ),
      ),
    );
  }
}
