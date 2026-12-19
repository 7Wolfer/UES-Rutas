import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

/// Una lectura de posición, venga del GPS o de un recorrido simulado.
@immutable
class LecturaPosicion {
  const LecturaPosicion({
    required this.lat,
    required this.lng,
    required this.precisionM,
    required this.momento,
    this.rumboGrados,
    this.velocidadMs,
    this.simulada = false,
  });

  final double lat;
  final double lng;

  /// Radio de incertidumbre en metros (siempre positivo).
  final double precisionM;
  final DateTime momento;

  /// Rumbo desde el norte en sentido horario, o null si no se conoce.
  final double? rumboGrados;
  final double? velocidadMs;
  final bool simulada;

  /// Convierte una lectura de `geolocator` aplicando los arreglos para web:
  /// el navegador entrega a veces precisión 0 o negativa, rumbo `NaN` o
  /// negativo y velocidad `NaN` cuando no la conoce.
  factory LecturaPosicion.desdeGeolocator(Position p) {
    final prec = (p.accuracy.isFinite && p.accuracy > 0) ? p.accuracy : 50.0;
    final rum = (p.heading.isFinite && p.heading >= 0) ? p.heading % 360 : null;
    final vel = (p.speed.isFinite && p.speed >= 0) ? p.speed : null;
    return LecturaPosicion(
      lat: p.latitude,
      lng: p.longitude,
      precisionM: prec,
      momento: p.timestamp,
      rumboGrados: rum,
      velocidadMs: vel,
    );
  }
}

/// Origen de lecturas de posición. Nunca pide permisos al construirse: el
/// permiso se solicita solo dentro de [iniciar], a raíz de una acción del usuario.
abstract class FuentePosicion {
  /// Lecturas en orden. Es un stream de difusión; emite solo mientras la
  /// fuente está iniciada.
  Stream<LecturaPosicion> get lecturas;

  /// Arranca la emisión. Devuelve false si no se pudo (sin permiso, servicio
  /// apagado, etc.).
  Future<bool> iniciar();

  /// Suspende la emisión (p. ej. app en segundo plano).
  Future<void> pausar();

  /// Reanuda tras [pausar].
  Future<void> reanudar();

  /// Libera todo. No se puede reutilizar.
  Future<void> detener();
}
