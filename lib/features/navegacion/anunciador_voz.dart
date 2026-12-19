import '../../data/routing.dart';
import '../../services/voz_service.dart';
import 'navegacion_controller.dart';

/// Decide qué decir en voz alta según cómo cambia el estado de la navegación:
/// cada paso nuevo, el desvío y la llegada. No repite lo ya dicho.
class AnunciadorVoz {
  AnunciadorVoz(this._voz, {required this.destino, this.activa = true});

  final VozService _voz;
  final String destino;

  /// Si es false no se dice nada (la persona silenció la voz).
  bool activa;

  int? _ultimoPaso;
  FaseNavegacion? _ultimaFase;

  /// Texto que corresponde decir ante [e], o null si no hay nada nuevo.
  String? textoPara(EstadoNavegacion e, List<PasoRuta> pasos) {
    String? texto;
    if (e.fase != _ultimaFase) {
      switch (e.fase) {
        case FaseNavegacion.recalculando:
          texto = 'Recalculando la ruta';
        case FaseNavegacion.llegada:
          texto = 'Llegaste a $destino';
        case FaseNavegacion.navegando:
          if (_ultimaFase == FaseNavegacion.recalculando) {
            texto = 'Ruta actualizada';
          }
        default:
          break;
      }
    }
    if (e.fase == FaseNavegacion.navegando &&
        pasos.isNotEmpty &&
        (e.indicePaso != _ultimoPaso || _ultimaFase == FaseNavegacion.preparando)) {
      final paso = pasos[e.indicePaso.clamp(0, pasos.length - 1)];
      texto = _ultimaFase == FaseNavegacion.recalculando
          ? 'Ruta actualizada. ${paso.texto}'
          : paso.texto;
      _ultimoPaso = e.indicePaso;
    }
    if (e.fase == FaseNavegacion.recalculando) _ultimoPaso = null;
    _ultimaFase = e.fase;
    return texto;
  }

  /// Procesa un cambio de estado y habla si corresponde y está activa.
  Future<void> alCambiar(EstadoNavegacion e, List<PasoRuta> pasos) async {
    final texto = textoPara(e, pasos);
    if (texto != null && activa) await _voz.hablar(texto);
  }

  Future<void> silenciar() async {
    activa = false;
    await _voz.detener();
  }

  Future<void> detener() => _voz.detener();
}
