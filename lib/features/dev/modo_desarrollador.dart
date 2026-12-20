import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
