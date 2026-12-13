/// Textos y comprobaciones puras de la pantalla Cómo llegar.
library;

import '../../data/models.dart';

/// Distancia (m) a la que se considera que ya estás en el destino.
const double distanciaYaEstas = 15;

/// Tiempo de caminata legible; nunca "0 min".
/// 20 s → "< 1 min", 95 s → "2 min", 3 900 s → "1 h 5 min".
String duracionLegible(Duration d) {
  if (d.inSeconds < 60) return '< 1 min';
  final min = (d.inSeconds / 60).round();
  if (min < 60) return '$min min';
  final h = min ~/ 60, m = min % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

/// ¿El origen ya está en el destino? Mismo lugar, a ≤15 m de él o dentro de
/// su polígono.
bool yaEstasEnDestino(Lugar origen, Lugar destino) {
  if (origen.id == destino.id) return true;
  if (origen.punto.distanciaA(destino.punto) <= distanciaYaEstas) return true;
  final poli = destino.poligono;
  return poli != null && poli.length >= 3 && _dentro(origen.punto, poli);
}

/// Punto en polígono por conteo de cruces (rayo hacia el este).
bool _dentro(Punto p, List<Punto> poli) {
  var dentro = false;
  for (var i = 0, j = poli.length - 1; i < poli.length; j = i++) {
    final a = poli[i], b = poli[j];
    if ((a.lat > p.lat) != (b.lat > p.lat) &&
        p.lng < (b.lng - a.lng) * (p.lat - a.lat) / (b.lat - a.lat) + a.lng) {
      dentro = !dentro;
    }
  }
  return dentro;
}
