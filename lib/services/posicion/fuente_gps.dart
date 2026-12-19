import 'dart:async';

import 'package:geolocator/geolocator.dart';

import 'lectura_posicion.dart';

/// Posición real del dispositivo, afinada para caminar.
class FuenteGps implements FuentePosicion {
  FuenteGps(
      {Stream<Position> Function()? abrirFlujo,
      Future<bool> Function()? pedirPermiso})
      : _abrirFlujo = abrirFlujo ?? _flujoReal,
        _pedirPermiso = pedirPermiso ?? _permisoReal;

  final Stream<Position> Function() _abrirFlujo;
  final Future<bool> Function() _pedirPermiso;
  final _salida = StreamController<LecturaPosicion>.broadcast();
  StreamSubscription<Position>? _sub;
  bool _iniciada = false;

  @override
  Stream<LecturaPosicion> get lecturas => _salida.stream;

  @override
  Future<bool> iniciar() async {
    if (_iniciada) return true;
    if (!await _pedirPermiso()) return false;
    _iniciada = true;
    _suscribir();
    return true;
  }

  void _suscribir() {
    _sub = _abrirFlujo().listen(
      (p) => _salida.add(LecturaPosicion.desdeGeolocator(p)),
      onError: (Object _) {
        /* una lectura fallida se ignora; llega la siguiente */
      },
    );
  }

  @override
  Future<void> pausar() async {
    await _sub?.cancel();
    _sub = null;
  }

  @override
  Future<void> reanudar() async {
    if (_iniciada && _sub == null) _suscribir();
  }

  @override
  Future<void> detener() async {
    await _sub?.cancel();
    _sub = null;
    _iniciada = false;
    await _salida.close();
  }

  static Stream<Position> _flujoReal() => Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 1,
        ),
      );

  static Future<bool> _permisoReal() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) {
        p = await Geolocator.requestPermission();
      }
      return p == LocationPermission.always ||
          p == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }
}
