import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'lectura_posicion.dart';

enum EstadoPosicion { inactiva, iniciando, activa, pausada, sinPermiso }

@immutable
class PosicionEnVivo {
  const PosicionEnVivo({this.estado = EstadoPosicion.inactiva, this.ultima});

  final EstadoPosicion estado;
  final LecturaPosicion? ultima;

  PosicionEnVivo copiar({EstadoPosicion? estado, LecturaPosicion? ultima}) =>
      PosicionEnVivo(
          estado: estado ?? this.estado, ultima: ultima ?? this.ultima);
}

/// Conecta una [FuentePosicion] con la interfaz. Se pausa solo cuando la app
/// pasa a segundo plano y se reanuda al volver. No hace nada (ni pide permiso)
/// hasta que alguien llama a [iniciar].
class PosicionEnVivoController extends StateNotifier<PosicionEnVivo> {
  PosicionEnVivoController(this._fuente, {bool escucharCicloDeVida = true})
      : super(const PosicionEnVivo()) {
    if (escucharCicloDeVida) {
      _ciclo = AppLifecycleListener(
        onHide: _alOcultar,
        onShow: _alMostrar,
      );
    }
  }

  final FuentePosicion _fuente;
  AppLifecycleListener? _ciclo;
  StreamSubscription<LecturaPosicion>? _sub;

  Future<void> iniciar() async {
    if (state.estado == EstadoPosicion.activa ||
        state.estado == EstadoPosicion.iniciando) {
      return;
    }
    state = state.copiar(estado: EstadoPosicion.iniciando);
    _sub ??= _fuente.lecturas.listen((l) {
      if (state.estado == EstadoPosicion.activa) {
        state = state.copiar(ultima: l);
      }
    });
    final ok = await _fuente.iniciar();
    if (!mounted) return;
    state = state.copiar(
      estado: ok ? EstadoPosicion.activa : EstadoPosicion.sinPermiso,
    );
  }

  Future<void> _alOcultar() async {
    if (state.estado != EstadoPosicion.activa) return;
    state = state.copiar(estado: EstadoPosicion.pausada);
    await _fuente.pausar();
  }

  Future<void> _alMostrar() async {
    if (state.estado != EstadoPosicion.pausada) return;
    await _fuente.reanudar();
    if (!mounted) return;
    state = state.copiar(estado: EstadoPosicion.activa);
  }

  Future<void> detener() async {
    await _sub?.cancel();
    _sub = null;
    await _fuente.detener();
    if (mounted) state = const PosicionEnVivo();
  }

  @override
  void dispose() {
    _ciclo?.dispose();
    _sub?.cancel();
    unawaited(_fuente.detener());
    super.dispose();
  }
}
