import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/campus_geo.dart';
import '../../data/models.dart';
import '../../services/posicion/fuente_simulada.dart';
import '../../services/posicion/lectura_posicion.dart';
import '../ajustes/settings_controller.dart';

/// Cuenta toques seguidos: se activa al llegar a [necesarios] toques con menos
/// de [ventana] entre uno y otro. Lógica pura para poder probarla sin widgets.
class ContadorToques {
  ContadorToques(
      {this.necesarios = 7, this.ventana = const Duration(seconds: 2)});

  final int necesarios;
  final Duration ventana;
  int _cuenta = 0;
  DateTime? _ultimo;

  /// Registra un toque; devuelve true cuando se completa la secuencia.
  bool registrar(DateTime ahora) {
    final u = _ultimo;
    if (u == null || ahora.difference(u) > ventana) _cuenta = 0;
    _ultimo = ahora;
    _cuenta++;
    if (_cuenta >= necesarios) {
      _cuenta = 0;
      return true;
    }
    return false;
  }

  /// Toques que faltan para completar la secuencia en curso.
  int get faltan => necesarios - _cuenta;
}

/// Modo desarrollador: oculto por defecto y recordado entre sesiones.
class ModoDesarrolladorController extends Notifier<bool> {
  static const clave = 'ajustes.modoDesarrollador';

  @override
  bool build() => ref.read(sharedPrefsProvider).getBool(clave) ?? false;

  Future<void> definir(bool activo) async {
    state = activo;
    await ref.read(sharedPrefsProvider).setBool(clave, activo);
  }
}

final modoDesarrolladorProvider =
    NotifierProvider<ModoDesarrolladorController, bool>(
        ModoDesarrolladorController.new);

/// Panel con los datos crudos de la última lectura de posición.
class HudGps extends StatelessWidget {
  const HudGps({super.key, required this.lectura});
  final LecturaPosicion? lectura;

  /// Texto de una línea con los datos de la lectura (o aviso si no hay).
  static String resumen(LecturaPosicion? l) {
    if (l == null) return 'GPS: sin lecturas';
    final vel = l.velocidadMs == null
        ? '—'
        : '${(l.velocidadMs! * 3.6).toStringAsFixed(1)} km/h';
    final rumbo = l.rumboGrados == null ? '—' : '${l.rumboGrados!.round()}°';
    return '${l.simulada ? 'SIM' : 'GPS'} · ±${l.precisionM.round()} m · '
        '$vel · rumbo $rumbo\n'
        '${l.lat.toStringAsFixed(6)}, ${l.lng.toStringAsFixed(6)}';
  }

  @override
  Widget build(BuildContext context) => _Etiqueta(texto: resumen(lectura));
}

/// Cuadros por segundo de los últimos cuadros dibujados.
class MedidorCuadros extends StatefulWidget {
  const MedidorCuadros({super.key});

  @override
  State<MedidorCuadros> createState() => _MedidorCuadrosState();
}

class _MedidorCuadrosState extends State<MedidorCuadros> {
  final _duraciones = <int>[];
  double _fps = 0;
  late final TimingsCallback _cb;

  @override
  void initState() {
    super.initState();
    _cb = (timings) {
      for (final t in timings) {
        _duraciones.add(t.totalSpan.inMicroseconds);
      }
      if (_duraciones.length > 60) {
        _duraciones.removeRange(0, _duraciones.length - 60);
      }
      final media = _duraciones.reduce((a, b) => a + b) / _duraciones.length;
      final nuevo = media <= 0 ? 0.0 : (1e6 / media).clamp(0, 120).toDouble();
      if (mounted && (nuevo - _fps).abs() >= 1) setState(() => _fps = nuevo);
    };
    SchedulerBinding.instance.addTimingsCallback(_cb);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_cb);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _Etiqueta(texto: 'Cuadros: ${_fps.round()} fps');
}

class _Etiqueta extends StatelessWidget {
  const _Etiqueta({required this.texto});
  final String texto;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 0),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.72),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          texto,
          style: const TextStyle(
              color: Colors.white, fontSize: 12, fontFamily: 'monospace'),
        ),
      );
}

/// Capa del grafo peatonal: todas las aristas, coloreadas por tipo.
class CapaGrafo extends StatelessWidget {
  const CapaGrafo({super.key, required this.geo});
  final CampusGeo geo;

  /// Segmentos (extremo A, extremo B, tipo) del grafo, para dibujar y probar.
  static List<(LatLng, LatLng, TipoArista)> segmentos(CampusGeo geo) => [
        for (var e = 0; e < geo.aristaA.length; e++)
          (
            geo.nodo(geo.aristaA[e]).punto.toLatLng(),
            geo.nodo(geo.aristaB[e]).punto.toLatLng(),
            geo.tipoArista(e),
          ),
      ];

  @override
  Widget build(BuildContext context) => PolylineLayer(polylines: [
        for (final (a, b, tipo) in segmentos(geo))
          Polyline(
            points: [a, b],
            strokeWidth: 1.5,
            color: (tipo == TipoArista.escalera
                    ? Colors.redAccent
                    : Colors.cyanAccent)
                .withValues(alpha: 0.7),
          ),
      ]);
}

/// Lecturas inyectadas a mano (teletransporte) sobre una fuente real o simulada.
/// Tras teletransportar, la fuente de abajo se pausa: manda la posición elegida.
class FuenteTeletransportable implements FuentePosicion {
  FuenteTeletransportable(this.base);
  final FuentePosicion base;
  final _extra = StreamController<LecturaPosicion>.broadcast();
  StreamController<LecturaPosicion>? _union;
  final _subs = <StreamSubscription<LecturaPosicion>>[];

  @override
  Stream<LecturaPosicion> get lecturas {
    final u = _union ??= StreamController<LecturaPosicion>.broadcast(
      onListen: () {
        _subs
          ..add(base.lecturas.listen((l) => _union?.add(l)))
          ..add(_extra.stream.listen((l) => _union?.add(l)));
      },
    );
    return u.stream;
  }

  /// Coloca a la persona en [punto] con lectura precisa y pausa la fuente base.
  Future<void> teletransportar(LatLng punto, {DateTime? momento}) async {
    await base.pausar();
    _extra.add(LecturaPosicion(
      lat: punto.latitude,
      lng: punto.longitude,
      precisionM: 3,
      momento: momento ?? DateTime.now(),
      simulada: true,
    ));
  }

  @override
  Future<bool> iniciar() => base.iniciar();
  @override
  Future<void> pausar() => base.pausar();
  @override
  Future<void> reanudar() => base.reanudar();
  @override
  Future<void> detener() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await base.detener();
    await _extra.close();
    await _union?.close();
  }
}

/// Controles de la simulación: velocidad x1/x2/x4 y pausa.
class ControlesSimulacion extends StatefulWidget {
  const ControlesSimulacion({super.key, required this.fuente});
  final FuenteSimulada fuente;

  @override
  State<ControlesSimulacion> createState() => _ControlesSimulacionState();
}

class _ControlesSimulacionState extends State<ControlesSimulacion> {
  @override
  Widget build(BuildContext context) {
    final f = widget.fuente;
    Widget boton(String t, VoidCallback onTap, {bool activo = false}) =>
        Padding(
          padding: const EdgeInsets.only(right: 6),
          child: ChoiceChip(
            label: Text(t),
            selected: activo,
            onSelected: (_) {
              onTap();
              setState(() {});
            },
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        for (final m in const [1.0, 2.0, 4.0])
          boton('x${m.round()}', () => f.fijarMultiplicador(m),
              activo: f.multiplicador == m),
        boton(f.enPausa ? 'Seguir' : 'Pausa', () {
          unawaited(f.enPausa ? f.reanudar() : f.pausar());
        }),
      ]),
    );
  }
}
