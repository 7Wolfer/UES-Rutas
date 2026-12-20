import 'dart:async';
import 'dart:math' as math;

import '../../data/geo.dart';
import '../../data/models.dart';
import 'lectura_posicion.dart';

/// Recorrido simulado y determinista sobre una polilínea: sirve para la
/// "vista previa" y para probar la navegación sin GPS.
///
/// El resultado depende solo de los parámetros y de la semilla: dos fuentes
/// iguales producen exactamente las mismas lecturas.
class FuenteSimulada implements FuentePosicion {
  FuenteSimulada({
    required List<Punto> ruta,
    this.velocidadMs = 1.4,
    double multiplicador = 1,
    this.ruidoM = 0,
    this.desvioM = 0,
    this.desvioDesdeM,
    this.desvioHastaM,
    this.intervalo = const Duration(seconds: 1),
    this.semilla = 1,
    DateTime? inicio,
  })  : assert(ruta.length >= 2),
        assert(multiplicador > 0),
        _multiplicador = multiplicador,
        _inicio = inicio ?? DateTime.utc(2026, 1, 1),
        _geo = GeoLocal(ruta.first) {
    _pts = [for (final p in ruta) _geo.aXY(p)];
    _acum = acumulados(_pts);
  }

  /// Velocidad a pie base (m/s); 1.4 ≈ 5 km/h.
  final double velocidadMs;

  /// Aceleración de la simulación: 1, 2 o 4 veces.
  double get multiplicador => _multiplicador;
  double _multiplicador;

  /// Cambia la aceleración sin saltos: conserva la distancia ya recorrida.
  void fijarMultiplicador(double nuevo) {
    assert(nuevo > 0);
    final recorrido = _t * velocidadMs * _multiplicador;
    _multiplicador = nuevo;
    _t = recorrido / (velocidadMs * nuevo);
  }

  /// Si la emisión está en pausa.
  bool get enPausa => _iniciada && _timer == null && !_terminada;
  bool get _terminada => _t * velocidadMs * _multiplicador >= largoM;

  /// Amplitud máxima del ruido por eje, en metros.
  final double ruidoM;

  /// Desplazamiento lateral (m) aplicado entre [desvioDesdeM] y [desvioHastaM]
  /// (distancia recorrida sobre la ruta) para simular que el usuario se sale.
  final double desvioM;
  final double? desvioDesdeM;
  final double? desvioHastaM;

  /// Tiempo real entre lecturas al usar el stream.
  final Duration intervalo;
  final int semilla;

  final DateTime _inicio;
  final GeoLocal _geo;
  late final List<PuntoXY> _pts;
  late final List<double> _acum;

  /// Largo total de la ruta en metros.
  double get largoM => _acum.last;

  /// Segundos simulados que dura el recorrido completo.
  double get duracionS => largoM / (velocidadMs * multiplicador);

  /// Lectura en el segundo real `t` desde el inicio (sin estado: pura).
  LecturaPosicion lecturaEn(double t) {
    final s = math.min(largoM, math.max(0.0, t * velocidadMs * multiplicador));
    var p = puntoEnDistancia(_pts, _acum, s);
    final rum = _rumboEn(s);

    final d0 = desvioDesdeM, d1 = desvioHastaM;
    if (desvioM != 0 && d0 != null && d1 != null && s >= d0 && s <= d1) {
      final r = rum * math.pi / 180;
      // Perpendicular a la derecha del avance.
      p = PuntoXY(p.x + math.cos(r) * desvioM, p.y - math.sin(r) * desvioM);
    }
    if (ruidoM > 0) {
      final k = (t * 1000).round();
      p = PuntoXY(p.x + _ruido(k, 0) * ruidoM, p.y + _ruido(k, 1) * ruidoM);
    }
    final pt = _geo.aPunto(p);
    return LecturaPosicion(
      lat: pt.lat,
      lng: pt.lng,
      precisionM: math.max(3.0, ruidoM),
      momento: _inicio.add(Duration(milliseconds: (t * 1000).round())),
      rumboGrados: rum,
      velocidadMs: s >= largoM ? 0 : velocidadMs * multiplicador,
      simulada: true,
    );
  }

  double _rumboEn(double s) {
    var i = 1;
    while (i < _acum.length - 1 && _acum[i] < s) {
      i++;
    }
    return rumbo(_pts[i - 1], _pts[i]);
  }

  /// Ruido determinista en [-1, 1] a partir de (semilla, instante, eje).
  double _ruido(int k, int eje) {
    var h = (semilla * 73856093) ^ (k * 19349663) ^ ((eje + 1) * 83492791);
    h = (h ^ (h >> 13)) * 1274126177;
    h = h ^ (h >> 16);
    return ((h & 0xFFFF) / 0xFFFF) * 2 - 1;
  }

  // ---- Emisión en vivo ----
  final _salida = StreamController<LecturaPosicion>.broadcast();
  Timer? _timer;
  double _t = 0;
  bool _iniciada = false;

  @override
  Stream<LecturaPosicion> get lecturas => _salida.stream;

  @override
  Future<bool> iniciar() async {
    if (_iniciada) return true;
    _iniciada = true;
    _armar();
    return true;
  }

  void _armar() {
    _timer?.cancel();
    final paso = intervalo.inMilliseconds / 1000.0;
    _timer = Timer.periodic(intervalo, (_) {
      _t += paso;
      _salida.add(lecturaEn(_t));
      if (_t * velocidadMs * multiplicador >= largoM) {
        _timer?.cancel();
        _timer = null;
      }
    });
  }

  @override
  Future<void> pausar() async {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> reanudar() async {
    if (_iniciada &&
        _timer == null &&
        _t * velocidadMs * multiplicador < largoM) {
      _armar();
    }
  }

  @override
  Future<void> detener() async {
    _timer?.cancel();
    _timer = null;
    _iniciada = false;
    await _salida.close();
  }
}
