import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_compass/flutter_compass.dart';

/// Declinación magnética aproximada del campus Hermosillo (grados al este).
/// La brújula del teléfono marca el norte magnético; el mapa usa el verdadero.
const double declinacionCampusGrados = 9.5;

/// Lleva cualquier ángulo al rango [0, 360).
double normalizarGrados(double g) => ((g % 360) + 360) % 360;

/// Diferencia más corta de [a] a [b] en grados, entre -180 y 180.
double diferenciaAngular(double a, double b) =>
    ((b - a + 540) % 360 + 360) % 360 - 180;

/// Convierte un rumbo magnético en uno verdadero.
double magneticoAVerdadero(double magnetico,
        {double declinacion = declinacionCampusGrados}) =>
    normalizarGrados(magnetico + declinacion);

/// Suavizado exponencial de ángulos que respeta el cruce 359° → 0°.
/// [factor] cercano a 1 sigue la lectura; cercano a 0 la amortigua.
class SuavizadorRumbo {
  SuavizadorRumbo({this.factor = 0.25});

  final double factor;
  double? _valor;

  double? get valor => _valor;

  double suavizar(double lectura) {
    final previo = _valor;
    if (previo == null) return _valor = normalizarGrados(lectura);
    return _valor =
        normalizarGrados(previo + diferenciaAngular(previo, lectura) * factor);
  }

  void reiniciar() => _valor = null;
}

/// Origen del rumbo del dispositivo (grados verdaderos desde el norte).
/// Puede sobrescribirse en pruebas.
abstract class FuenteBrujula {
  /// Rumbos suavizados; vacío si el dispositivo no tiene brújula.
  Stream<double> get rumbos;

  /// `false` si no hay sensor (web, equipos sin magnetómetro).
  bool get disponible;
}

/// Brújula real con `flutter_compass`. En web no hay sensor: se usa el rumbo
/// de desplazamiento del GPS.
class BrujulaDispositivo implements FuenteBrujula {
  BrujulaDispositivo({double declinacion = declinacionCampusGrados})
      : _declinacion = declinacion;

  final double _declinacion;

  @override
  bool get disponible => !kIsWeb && FlutterCompass.events != null;

  @override
  Stream<double> get rumbos {
    final eventos = disponible ? FlutterCompass.events : null;
    if (eventos == null) return const Stream<double>.empty();
    final suave = SuavizadorRumbo();
    return eventos
        .map((e) => e.heading)
        .where((h) => h != null && h.isFinite)
        .map((h) => suave.suavizar(magneticoAVerdadero(h!,
            declinacion: _declinacion)));
  }
}

/// Elige el rumbo a usar: el de la brújula si existe; si no, el del GPS solo
/// cuando la persona realmente se mueve (parada, el GPS devuelve ruido).
double? elegirRumbo({
  double? brujula,
  double? gps,
  double? velocidadMs,
  double velocidadMinimaMs = 0.5,
}) {
  if (brujula != null) return normalizarGrados(brujula);
  if (gps != null && (velocidadMs ?? 0) >= velocidadMinimaMs) {
    return normalizarGrados(gps);
  }
  return null;
}

/// Modo de orientación del mapa durante la navegación.
enum ModoMapa { norteArriba, rumboArriba }

/// Rotación de la cámara (grados) para que [rumbo] quede hacia arriba.
double rotacionParaRumbo(double? rumbo) =>
    rumbo == null ? 0 : normalizarGrados(-rumbo);

@visibleForTesting
double promedioCircular(List<double> grados) {
  var s = 0.0, c = 0.0;
  for (final g in grados) {
    s += math.sin(g * math.pi / 180);
    c += math.cos(g * math.pi / 180);
  }
  return normalizarGrados(math.atan2(s, c) * 180 / math.pi);
}
