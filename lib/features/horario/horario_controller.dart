import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/horario.dart';
import '../../data/models.dart';
import '../ajustes/settings_controller.dart';

/// Horario personal del usuario. Se guarda en el dispositivo (JSON en las
/// preferencias), sin cuenta ni red.
class HorarioController extends Notifier<List<Asignacion>> {
  static const _k = 'horario.clases';

  @override
  List<Asignacion> build() => ordenarHorario(
      decodificarHorario(ref.read(sharedPrefsProvider).getString(_k)));

  Future<void> _guardar(List<Asignacion> nuevas) async {
    state = ordenarHorario(nuevas);
    await ref
        .read(sharedPrefsProvider)
        .setString(_k, codificarHorario(state));
  }

  /// Agrega una clase; si ya existe idéntica, no la repite.
  Future<void> agregar(Asignacion c) async {
    if (state.contains(c)) return;
    await _guardar([...state, c]);
  }

  /// Agrega varias (p. ej. las de un docente) sin duplicar. Devuelve cuántas
  /// eran nuevas.
  Future<int> agregarVarias(Iterable<Asignacion> clases) async {
    final nuevas = clases.where((c) => !state.contains(c)).toSet().toList();
    if (nuevas.isNotEmpty) await _guardar([...state, ...nuevas]);
    return nuevas.length;
  }

  Future<void> quitar(Asignacion c) =>
      _guardar(state.where((e) => e != c).toList());

  Future<void> vaciar() => _guardar(const []);
}

final horarioProvider =
    NotifierProvider<HorarioController, List<Asignacion>>(
        HorarioController.new);
