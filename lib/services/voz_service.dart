import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Voz que lee las indicaciones en español.
abstract class VozService {
  Future<void> hablar(String texto);
  Future<void> detener();
}

/// Voz del sistema (flutter_tts). Los errores de la plataforma nunca rompen
/// la navegación: si no hay voz disponible simplemente no se dice nada.
class VozSistema implements VozService {
  VozSistema() : _tts = FlutterTts();
  final FlutterTts _tts;
  bool _lista = false;

  Future<void> _preparar() async {
    if (_lista) return;
    _lista = true;
    try {
      await _tts.setLanguage('es-MX');
      await _tts.setSpeechRate(0.5);
    } catch (e) {
      debugPrint('Voz no disponible: $e');
    }
  }

  @override
  Future<void> hablar(String texto) async {
    try {
      await _preparar();
      await _tts.stop();
      await _tts.speak(texto);
    } catch (e) {
      debugPrint('No se pudo hablar: $e');
    }
  }

  @override
  Future<void> detener() async {
    try {
      await _tts.stop();
    } catch (_) {}
  }
}

/// Mantiene la pantalla encendida mientras se navega.
abstract class PantallaEncendida {
  Future<void> activar();
  Future<void> liberar();
}

class PantallaEncendidaSistema implements PantallaEncendida {
  @override
  Future<void> activar() async {
    try {
      await WakelockPlus.enable();
    } catch (_) {}
  }

  @override
  Future<void> liberar() async {
    try {
      await WakelockPlus.disable();
    } catch (_) {}
  }
}

final vozProvider = Provider<VozService>((ref) => VozSistema());
final pantallaEncendidaProvider =
    Provider<PantallaEncendida>((ref) => PantallaEncendidaSistema());
