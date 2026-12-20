import 'dart:async';
import 'dart:math' as math;

import '../../data/geo.dart';
import '../../data/indice_espacial.dart';
import 'lectura_posicion.dart';

/// Filtro de Kalman de un eje con modelo de velocidad constante.
/// Estado: posición y velocidad; la aceleración es el ruido del proceso.
class _KalmanEje {
  _KalmanEje(double p0, double incertidumbre)
      : p = p0,
        pPP = incertidumbre * incertidumbre;

  double p;
  double v = 0;
  double pPP;
  double pPV = 0;
  double pVV = 4;

  void predecir(double dt, double sigmaAcel) {
    final q = sigmaAcel * sigmaAcel;
    p += v * dt;
    final nPP =
        pPP + dt * (pPV + pPV) + dt * dt * pVV + q * dt * dt * dt * dt / 4;
    final nPV = pPV + dt * pVV + q * dt * dt * dt / 2;
    final nVV = pVV + q * dt * dt;
    pPP = nPP;
    pPV = nPV;
    pVV = nVV;
  }

  void corregir(double z, double r) {
    final s = pPP + r;
    final kP = pPP / s;
    final kV = pPV / s;
    final y = z - p;
    p += kP * y;
    v += kV * y;
    final nPP = (1 - kP) * pPP;
    final nPV = (1 - kP) * pPV;
    final nVV = pVV - kV * pPV;
    pPP = nPP;
    pPV = nPV;
    pVV = nVV;
  }
}

/// Suaviza las lecturas del GPS (Kalman) y, si hay red peatonal, las ajusta a
/// la arista más cercana cuando está lo bastante cerca.
///
/// Trabaja en metros locales alrededor del [origen] (el centro del campus).
class FiltroPosicion {
  FiltroPosicion({
    required this.geo,
    this.indice,
    this.sigmaAceleracion = 1.0,
    this.reinicioTrasS = 30,
  });

  final GeoLocal geo;

  /// Índice de la red peatonal; si es null no se ajusta a la red.
  final IndiceEspacial? indice;

  /// Desviación típica de la aceleración al caminar (m/s²).
  final double sigmaAceleracion;

  /// Si pasan más segundos sin lecturas, el filtro se reinicia.
  final double reinicioTrasS;

  _KalmanEje? _x, _y;
  DateTime? _ultimo;

  /// Radio máximo para ajustar a la red según la precisión (m).
  static double radioAjusteM(double precisionM) =>
      (1.5 * precisionM).clamp(6.0, 20.0);

  void reiniciar() {
    _x = null;
    _y = null;
    _ultimo = null;
  }

  LecturaPosicion procesar(LecturaPosicion l) {
    final z = geo.latLngAXY(l.lat, l.lng);
    final prec = math.max(l.precisionM, 1.0);
    final dt = _ultimo == null
        ? 0.0
        : l.momento.difference(_ultimo!).inMilliseconds / 1000.0;
    if (_x == null || dt < 0 || dt > reinicioTrasS) {
      _x = _KalmanEje(z.x, prec);
      _y = _KalmanEje(z.y, prec);
    } else {
      if (dt > 0) {
        _x!.predecir(dt, sigmaAceleracion);
        _y!.predecir(dt, sigmaAceleracion);
      }
      _x!.corregir(z.x, prec * prec);
      _y!.corregir(z.y, prec * prec);
    }
    _ultimo = l.momento;

    var pos = PuntoXY(_x!.p, _y!.p);
    final precFiltrada =
        math.max(2.0, math.min(prec, math.sqrt((_x!.pPP + _y!.pPP) / 2)));
    final ind = indice;
    if (ind != null) {
      final pr = ind.aristaMasCercana(pos.x, pos.y,
          radioMax: radioAjusteM(precFiltrada));
      if (pr != null) pos = pr.punto;
    }
    final geoPunto = geo.aPunto(pos);
    return LecturaPosicion(
      lat: geoPunto.lat,
      lng: geoPunto.lng,
      precisionM: precFiltrada,
      momento: l.momento,
      rumboGrados: l.rumboGrados,
      velocidadMs: l.velocidadMs,
      simulada: l.simulada,
    );
  }
}

/// Envuelve una [FuentePosicion] y entrega sus lecturas ya filtradas.
class FuenteFiltrada implements FuentePosicion {
  FuenteFiltrada(this._fuente, this._filtro);

  final FuentePosicion _fuente;
  final FiltroPosicion _filtro;
  late final Stream<LecturaPosicion> _salida =
      _fuente.lecturas.map(_filtro.procesar).asBroadcastStream();

  @override
  Stream<LecturaPosicion> get lecturas => _salida;

  @override
  Future<bool> iniciar() {
    _filtro.reiniciar();
    return _fuente.iniciar();
  }

  @override
  Future<void> pausar() => _fuente.pausar();

  @override
  Future<void> reanudar() {
    _filtro.reiniciar();
    return _fuente.reanudar();
  }

  @override
  Future<void> detener() => _fuente.detener();
}
