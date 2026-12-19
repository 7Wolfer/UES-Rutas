import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models.dart';
import '../../data/routing.dart';
import '../../services/posicion/lectura_posicion.dart';
import 'seguidor_ruta.dart';

/// Etapas de un recorrido guiado.
enum FaseNavegacion { preparando, navegando, recalculando, llegada, terminada }

@immutable
class EstadoNavegacion {
  const EstadoNavegacion({
    this.fase = FaseNavegacion.preparando,
    this.avanceM = 0,
    this.restanteM = 0,
    this.indicePaso = 0,
    this.puntoEnRuta,
    this.ultima,
  });

  final FaseNavegacion fase;
  final double avanceM;
  final double restanteM;

  /// Paso de las indicaciones que se está ejecutando.
  final int indicePaso;

  /// Posición de la persona pegada a la ruta (para el marcador).
  final Punto? puntoEnRuta;
  final LecturaPosicion? ultima;

  bool get enCurso =>
      fase == FaseNavegacion.navegando || fase == FaseNavegacion.recalculando;

  EstadoNavegacion copiar({
    FaseNavegacion? fase,
    double? avanceM,
    double? restanteM,
    int? indicePaso,
    Punto? puntoEnRuta,
    LecturaPosicion? ultima,
  }) =>
      EstadoNavegacion(
        fase: fase ?? this.fase,
        avanceM: avanceM ?? this.avanceM,
        restanteM: restanteM ?? this.restanteM,
        indicePaso: indicePaso ?? this.indicePaso,
        puntoEnRuta: puntoEnRuta ?? this.puntoEnRuta,
        ultima: ultima ?? this.ultima,
      );
}

/// Paso de [pasos] que corresponde a [avanceM] metros recorridos: el primero
/// con distancia cuyo tramo aún no se completa. Los pasos sin distancia (la
/// salida) se saltan; al terminar todos devuelve el último (la llegada).
int indicePasoParaAvance(List<PasoRuta> pasos, double avanceM) {
  if (pasos.isEmpty) return 0;
  var suma = 0.0;
  for (var i = 0; i < pasos.length; i++) {
    final d = pasos[i].distanciaM;
    if (d == null) continue;
    suma += d;
    if (avanceM < suma - 0.5) return i;
  }
  return pasos.length - 1;
}

/// Orquesta un recorrido: recibe lecturas de una [FuentePosicion], las pasa
/// por un [SeguidorRuta] y publica avance, paso actual, desvío y llegada.
/// Preparando → navegando → (recalculando) → llegada → terminada.
class NavegacionController extends StateNotifier<EstadoNavegacion> {
  NavegacionController({
    required RutaCalculada ruta,
    required List<PasoRuta> pasos,
    required FuentePosicion fuente,
    List<Punto>? poligonoDestino,
    this.alDesviarse,
  })  : _ruta = ruta,
        _pasos = pasos,
        _fuente = fuente,
        _poligono = poligonoDestino,
        super(const EstadoNavegacion()) {
    _seguidor = _crearSeguidor(ruta);
    state = EstadoNavegacion(restanteM: _seguidor.largoTotalM);
  }

  RutaCalculada _ruta;
  List<PasoRuta> _pasos;
  final FuentePosicion _fuente;
  final List<Punto>? _poligono;

  /// Se llama una vez cuando se confirma que la persona se salió de la ruta;
  /// quien lo recibe calcula otra y llama a [nuevaRuta].
  final void Function(LecturaPosicion lectura)? alDesviarse;

  late SeguidorRuta _seguidor;
  StreamSubscription<LecturaPosicion>? _sub;

  RutaCalculada get ruta => _ruta;
  List<PasoRuta> get pasos => _pasos;

  SeguidorRuta _crearSeguidor(RutaCalculada r) =>
      SeguidorRuta(puntos: r.puntos, poligonoDestino: _poligono);

  /// Arranca la fuente de posición. Devuelve false si no hay permiso o la
  /// fuente no pudo iniciar (la fase se queda en "preparando").
  Future<bool> iniciar() async {
    if (state.fase != FaseNavegacion.preparando) return true;
    _sub ??= _fuente.lecturas.listen(_alLeer);
    final ok = await _fuente.iniciar();
    if (!mounted) return ok;
    if (ok) state = state.copiar(fase: FaseNavegacion.navegando);
    return ok;
  }

  void _alLeer(LecturaPosicion l) {
    if (!mounted || !state.enCurso) return;
    final e = _seguidor.procesar(l);
    final indice = indicePasoParaAvance(_pasos, e.avanceM);
    if (e.llego) {
      state = state.copiar(
        fase: FaseNavegacion.llegada,
        avanceM: e.avanceM,
        restanteM: 0,
        indicePaso: _pasos.isEmpty ? 0 : _pasos.length - 1,
        puntoEnRuta: e.puntoEnRuta,
        ultima: l,
      );
      unawaited(_fuente.detener());
      return;
    }
    final avisar = e.desviado && state.fase != FaseNavegacion.recalculando;
    state = state.copiar(
      fase: e.desviado ? FaseNavegacion.recalculando : FaseNavegacion.navegando,
      avanceM: e.avanceM,
      restanteM: e.restanteM,
      indicePaso: indice,
      puntoEnRuta: e.puntoEnRuta,
      ultima: l,
    );
    if (avisar) alDesviarse?.call(l);
  }

  /// Cambia a una ruta recalculada y vuelve a navegar desde el inicio de ella.
  void nuevaRuta(RutaCalculada ruta, List<PasoRuta> pasos) {
    if (!mounted || ruta.puntos.length < 2) return;
    _ruta = ruta;
    _pasos = pasos;
    _seguidor = _crearSeguidor(ruta);
    state = EstadoNavegacion(
      fase: FaseNavegacion.navegando,
      restanteM: _seguidor.largoTotalM,
      ultima: state.ultima,
    );
  }

  /// Termina el recorrido por decisión de la persona.
  Future<void> terminar() async {
    await _sub?.cancel();
    _sub = null;
    await _fuente.detener();
    if (mounted) state = state.copiar(fase: FaseNavegacion.terminada);
  }

  @override
  void dispose() {
    _sub?.cancel();
    unawaited(_fuente.detener());
    super.dispose();
  }
}
