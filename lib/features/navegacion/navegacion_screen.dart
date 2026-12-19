import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/hapticos.dart';
import '../../core/movimiento.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/routing.dart';
import '../../design_system/widgets.dart';
import '../../services/posicion/fuente_gps.dart';
import '../../services/posicion/fuente_simulada.dart';
import '../../services/posicion/lectura_posicion.dart';
import '../../services/rumbo_service.dart';
import '../mapa/capa_usuario.dart';
import '../mapa/mapa_campus.dart';
import '../ruta/texto_ruta.dart';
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
    this.brujula,
  });

  final String destinoId;
  final String origenId;
  final bool accesible;
  final bool simulada;

  /// Fuente de rumbo; por omisión la brújula del dispositivo (sustituible en pruebas).
  final FuenteBrujula? brujula;

  @override
  ConsumerState<NavegacionScreen> createState() => _NavegacionScreenState();
}

class _NavegacionScreenState extends ConsumerState<NavegacionScreen> {
  final _map = MapController();
  NavegacionController? _ctrl;
  void Function()? _quitarEscucha;
  EstadoNavegacion _estado = const EstadoNavegacion();
  bool _sinPermiso = false;
  ModoMapa _modo = ModoMapa.norteArriba;
  StreamSubscription<double>? _subBrujula;
  double? _rumboBrujula;
  final _suaveGps = SuavizadorRumbo(factor: 0.35);

  @override
  void initState() {
    super.initState();
    if (!widget.simulada) {
      final b = widget.brujula ?? BrujulaDispositivo();
      if (b.disponible) {
        _subBrujula = b.rumbos.listen((r) {
          if (!mounted) return;
          setState(() => _rumboBrujula = r);
          _aplicarRotacion();
        }, onError: (Object _) {});
      }
    }
  }

  /// Rumbo vigente: brújula, o el del GPS/ruta si la persona camina.
  double? get _rumbo {
    final l = _estado.ultima;
    final gps = l?.rumboGrados;
    final r = elegirRumbo(
        brujula: _rumboBrujula, gps: gps, velocidadMs: l?.velocidadMs);
    if (r == null || _rumboBrujula != null) return r;
    return _suaveGps.suavizar(r);
  }

  void _aplicarRotacion() {
    try {
      if (_modo == ModoMapa.rumboArriba) {
        _map.rotate(rotacionParaRumbo(_rumbo));
      }
    } catch (_) {
      // El mapa aún no está montado.
    }
  }

  void _alternarModo() {
    setState(() => _modo = _modo == ModoMapa.norteArriba
        ? ModoMapa.rumboArriba
        : ModoMapa.norteArriba);
    try {
      _map.rotate(_modo == ModoMapa.rumboArriba
          ? rotacionParaRumbo(_rumbo)
          : 0);
    } catch (_) {}
  }

  @override
  void dispose() {
    _subBrujula?.cancel();
    _quitarEscucha?.call();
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
    _estado = EstadoNavegacion(restanteM: ruta.distancia);
    _quitarEscucha = ctrl.addListener((e) {
      if (!mounted) return;
      final previo = _estado;
      setState(() => _estado = e);
      _seguir(e);
      _vibrar(previo, e);
    }, fireImmediately: false);
    unawaited(ctrl.iniciar().then((ok) {
      if (mounted && !ok) setState(() => _sinPermiso = true);
    }));
  }

  /// Vibra al llegar, al desviarse y al pasar a una nueva maniobra.
  void _vibrar(EstadoNavegacion antes, EstadoNavegacion ahora) {
    final h = ref.read(hapticosProvider);
    if (ahora.fase == FaseNavegacion.llegada &&
        antes.fase != FaseNavegacion.llegada) {
      unawaited(h.sentir(EventoHaptico.llegada));
    } else if (ahora.fase == FaseNavegacion.recalculando &&
        antes.fase != FaseNavegacion.recalculando) {
      unawaited(h.sentir(EventoHaptico.recalculo));
    } else if (ahora.enCurso &&
        antes.fase == ahora.fase &&
        ahora.indicePaso != antes.indicePaso) {
      unawaited(h.sentir(EventoHaptico.maniobra));
    }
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
      if (_modo == ModoMapa.rumboArriba) {
        _map.moveAndRotate(
            p.toLatLng(), 18.5, rotacionParaRumbo(_rumbo));
      } else {
        _map.move(p.toLatLng(), 18.5);
      }
    } catch (_) {
      // El mapa aún no está montado: se ignora este cuadro.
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
            rotarPines: _modo == ModoMapa.rumboArriba,
            permitirRotacion: _modo == ModoMapa.rumboArriba,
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
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Tooltip(
                message: _modo == ModoMapa.rumboArriba
                    ? 'Mapa con el norte arriba'
                    : 'Mapa con tu rumbo arriba',
                child: IconButton.filledTonal(
                  onPressed: _alternarModo,
                  icon: Icon(_modo == ModoMapa.rumboArriba
                      ? Icons.navigation_outlined
                      : Icons.explore_outlined),
                ),
              ),
            ),
          ),
        ),
        Align(
          alignment: Alignment.bottomCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (llegada)
                TarjetaLlegada(
                  destino: destino.nombre,
                  lado: ladoEntrada(pasos.isEmpty ? null : pasos.last.texto),
                ),
              _Panel(
                minutos: llegada ? '¡Listo!' : duracionLegible(restante),
                distancia: '${e.restanteM.round()} m',
                hora: llegada ? '—' : hora.format(context),
                etiquetaBoton: llegada ? 'Cerrar' : 'Terminar',
                onBoton: llegada ? _cerrar : _confirmarTerminar,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Parte "la entrada queda …" del último paso de las indicaciones, o null.
String? ladoEntrada(String? textoLlegada) {
  if (textoLlegada == null) return null;
  final i = textoLlegada.indexOf('; ');
  if (i < 0) return null;
  final t = textoLlegada.substring(i + 2).trim();
  if (t.isEmpty) return null;
  return t[0].toUpperCase() + t.substring(1);
}

/// Tarjeta de llegada: sello que crece con rebote en 900 ms (sin animación con
/// "reducir movimiento") y el lado donde queda la entrada.
class TarjetaLlegada extends StatelessWidget {
  const TarjetaLlegada({super.key, required this.destino, this.lado});
  final String destino;
  final String? lado;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final sello = Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.12), shape: BoxShape.circle),
      child: Icon(Icons.check_rounded, color: cs.primary, size: 36),
    );
    final animado = Movimiento.reducido(context)
        ? sello
        : TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Movimiento.celebracion,
            curve: Movimiento.rebote,
            builder: (c, t, child) => Transform.scale(
                scale: t.clamp(0.0, 1.2), child: child),
            child: sello,
          );
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 0),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Row(
          children: [
            animado,
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('¡Llegaste!', style: tt.titleMedium),
                  Text(destino,
                      style:
                          tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
                  if (lado != null) Text(lado!, style: tt.bodyMedium),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(
      {required this.icono,
      required this.texto,
      required this.aviso,
      required this.simulada});
  final IconData icono;
  final String texto;
  final bool aviso;
  final bool simulada;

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
