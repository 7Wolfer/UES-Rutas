import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../core/brand.dart';
import '../features/ajustes/settings_controller.dart';
import '../services/ubicacion_service.dart';
import 'avisos.dart';
import 'busqueda.dart';
import 'calendario.dart';
import 'campus_geo.dart';
import 'campus_repository.dart';
import 'eventos.dart';
import 'models.dart';
import 'routing.dart';

// --- Catálogo del campus ---

final campusRepositoryProvider = Provider<CampusRepository>(
  (ref) => const SeedCampusRepository(),
);

final campusDataProvider = FutureProvider<CampusData>(
  (ref) => ref.watch(campusRepositoryProvider).cargar(),
);

final motorRutasProvider = Provider<MotorRutas?>((ref) {
  final data = ref.watch(campusDataProvider).valueOrNull;
  return data == null ? null : MotorRutas(data);
});

/// El campus en metros (índice espacial, edificios, perímetro). Lo construye
/// el motor de rutas una sola vez y lo comparten las demás piezas.
final campusGeoProvider =
    Provider<CampusGeo?>((ref) => ref.watch(motorRutasProvider)?.geo);

/// Qué ruta se pide. Igualdad por valor para memorizar el cálculo: la misma
/// solicitud no vuelve a correr el A*. Las coordenadas de un origen libre se
/// redondean (~1 m) para no recalcular por ruido del GPS.
@immutable
class SolicitudRuta {
  SolicitudRuta({
    required this.origenId,
    required this.destinoId,
    required this.accesible,
    double? origenLat,
    double? origenLng,
  })  : origenLat = origenLat == null ? null : _redondear(origenLat),
        origenLng = origenLng == null ? null : _redondear(origenLng);

  final String origenId;
  final String destinoId;
  final bool accesible;
  final double? origenLat;
  final double? origenLng;

  static double _redondear(double v) => (v * 1e5).roundToDouble() / 1e5;

  /// Origen como `Lugar` (el del catálogo o "Mi ubicación").
  Lugar? origen(CampusData data) {
    if (origenId == Lugar.idMiUbicacion) {
      final lat = origenLat, lng = origenLng;
      return lat == null || lng == null
          ? null
          : Lugar.miUbicacion(LatLng(lat, lng));
    }
    return data.lugar(origenId);
  }

  @override
  bool operator ==(Object other) =>
      other is SolicitudRuta &&
      other.origenId == origenId &&
      other.destinoId == destinoId &&
      other.accesible == accesible &&
      other.origenLat == origenLat &&
      other.origenLng == origenLng;

  @override
  int get hashCode =>
      Object.hash(origenId, destinoId, accesible, origenLat, origenLng);
}

/// Ruta memorizada por solicitud (`null` mientras carga el campus).
final rutaProvider =
    Provider.autoDispose.family<RutaCalculada?, SolicitudRuta>((ref, s) {
  final data = ref.watch(campusDataProvider).valueOrNull;
  final motor = ref.watch(motorRutasProvider);
  if (data == null || motor == null) return null;
  final origen = s.origen(data);
  final destino = data.lugar(s.destinoId);
  if (origen == null || destino == null) {
    return RutaCalculada.vacia(accesible: s.accesible);
  }
  return motor.calcular(
      origen: origen, destino: destino, accesible: s.accesible);
});

/// Velocidad al caminar (m/s) según el ajuste del usuario y el tipo de ruta.
double velocidadMarcha(Settings s, {required bool accesible}) =>
    switch (s.velocidad) {
      VelocidadPreferida.lenta => VelocidadMarcha.lenta,
      VelocidadPreferida.normal => VelocidadMarcha.normal,
      VelocidadPreferida.rapida => VelocidadMarcha.rapida,
      VelocidadPreferida.automatica =>
        accesible ? VelocidadMarcha.lenta : VelocidadMarcha.normal,
    };

// --- Ubicación del usuario ---

final ubicacionServiceProvider =
    Provider<UbicacionService>((ref) => UbicacionService.instance);

/// Última posición conocida del usuario (`null` hasta que se localiza una vez).
class PosicionUsuarioNotifier extends Notifier<LatLng?> {
  @override
  LatLng? build() => null;

  /// Pide la ubicación (puede disparar el diálogo del sistema) y la guarda si
  /// tuvo éxito. Devuelve el resultado completo para que la UI muestre errores.
  Future<UbicacionResultado> localizar() async {
    final r = await ref.read(ubicacionServiceProvider).localizar();
    if (r.exito) state = r.posicion;
    return r;
  }
}

final posicionUsuarioProvider =
    NotifierProvider<PosicionUsuarioNotifier, LatLng?>(
        PosicionUsuarioNotifier.new);

// --- Teselas del mapa offline ---

/// Claves "z_x_y" de las teselas del campus incluidas como assets para uso
/// offline. Se sobreescribe en `main.dart` tras leer
/// `assets/tiles/manifest.json`; el valor por defecto (vacío) hace que todo vaya
/// a la red, como antes.
final teselasBundledProvider = Provider<Set<String>>((ref) => const {});

// --- Búsqueda ---

final consultaBusquedaProvider = StateProvider<String>((ref) => '');

final resultadosBusquedaProvider = Provider<List<ResultadoBusqueda>>((ref) {
  final data = ref.watch(campusDataProvider).valueOrNull;
  final q = ref.watch(consultaBusquedaProvider);
  if (data == null) return const [];
  return buscar(data, q);
});

/// Orden en que se presentan las categorías (directorio, filtro del mapa).
const ordenCategorias = [
  CategoriaMapa.edificio,
  CategoriaMapa.laboratorio,
  CategoriaMapa.biblioteca,
  CategoriaMapa.oficina,
  CategoriaMapa.alimentos,
  CategoriaMapa.deportivo,
  CategoriaMapa.servicios,
  CategoriaMapa.estacionamiento,
  CategoriaMapa.salud,
  CategoriaMapa.accesibilidad,
  CategoriaMapa.aula,
];

/// Directorio pre-agrupado para la hoja de inicio: intercala encabezados de
/// categoría (`CategoriaMapa`) y `Lugar`. Memorizado para no reagrupar/ordenar
/// en cada build de la hoja.
final directorioProvider = Provider<List<Object>>((ref) {
  final data = ref.watch(campusDataProvider).valueOrNull;
  if (data == null) return const [];
  final porCat = <CategoriaMapa, List<Lugar>>{};
  for (final l in data.lugares) {
    porCat.putIfAbsent(l.categoria, () => []).add(l);
  }
  final items = <Object>[];
  for (final cat in ordenCategorias) {
    final lugares = porCat[cat];
    if (lugares == null) continue;
    lugares.sort((a, b) => a.nombre.compareTo(b.nombre));
    items
      ..add(cat)
      ..addAll(lugares);
  }
  return items;
});

/// Lugar seleccionado en el mapa / hoja de inicio (`null` = ninguno).
final lugarSeleccionadoProvider = StateProvider<String?>((ref) => null);

// --- Estilo del mapa ---

/// `plano` = el plano oficial georreferenciado sobre el mapa estándar.
enum EstiloMapa { estandar, satelite, plano }

/// Estilo del mapa elegido (persistido entre sesiones).
class EstiloMapaController extends Notifier<EstiloMapa> {
  static const _k = 'mapa.estilo';

  @override
  EstiloMapa build() {
    final guardado = ref.read(sharedPrefsProvider).getString(_k);
    return EstiloMapa.values.firstWhere((e) => e.name == guardado,
        orElse: () => EstiloMapa.estandar);
  }

  Future<void> elegir(EstiloMapa e) async {
    state = e;
    await ref.read(sharedPrefsProvider).setString(_k, e.name);
  }
}

final estiloMapaProvider = NotifierProvider<EstiloMapaController, EstiloMapa>(
    EstiloMapaController.new);

// --- Filtro de pines por categoría ---

/// Categorías que el usuario decidió ocultar en el mapa (persistido). Se guarda
/// lo oculto, no lo visible: así todo se ve por defecto y una categoría nueva
/// aparece sola. No afecta al directorio ni a la búsqueda.
class CategoriasOcultasController extends Notifier<Set<CategoriaMapa>> {
  static const _k = 'mapa.categoriasOcultas';

  @override
  Set<CategoriaMapa> build() {
    final guardadas =
        ref.read(sharedPrefsProvider).getStringList(_k) ?? const [];
    return {
      for (final n in guardadas)
        for (final c in CategoriaMapa.values)
          if (c.name == n) c,
    };
  }

  Future<void> alternar(CategoriaMapa c) async {
    state = state.contains(c) ? ({...state}..remove(c)) : {...state, c};
    await _guardar();
  }

  Future<void> mostrarTodas() async {
    state = const {};
    await _guardar();
  }

  Future<void> _guardar() => ref
      .read(sharedPrefsProvider)
      .setStringList(_k, [for (final c in state) c.name]);
}

final categoriasOcultasProvider =
    NotifierProvider<CategoriasOcultasController, Set<CategoriaMapa>>(
        CategoriasOcultasController.new);

// --- Favoritos y recientes ---

/// Lugares guardados por el usuario: favoritos (estrella en la ficha) y los
/// últimos consultados. Se persiste solo la lista de ids, igual que las
/// categorías ocultas.
class LugaresGuardados {
  const LugaresGuardados(
      {this.favoritos = const [], this.recientes = const []});

  final List<String> favoritos;
  final List<String> recientes;

  bool esFavorito(String id) => favoritos.contains(id);
}

class LugaresGuardadosController extends Notifier<LugaresGuardados> {
  static const _kFav = 'lugares.favoritos';
  static const _kRec = 'lugares.recientes';

  /// Cuántos lugares recientes se conservan.
  static const maxRecientes = 6;

  @override
  LugaresGuardados build() {
    final prefs = ref.read(sharedPrefsProvider);
    return LugaresGuardados(
      favoritos: prefs.getStringList(_kFav) ?? const [],
      recientes: prefs.getStringList(_kRec) ?? const [],
    );
  }

  Future<void> alternarFavorito(String id) async {
    final favs = [...state.favoritos];
    favs.contains(id) ? favs.remove(id) : favs.insert(0, id);
    state = LugaresGuardados(favoritos: favs, recientes: state.recientes);
    await ref.read(sharedPrefsProvider).setStringList(_kFav, favs);
  }

  /// Registra una consulta: el lugar pasa al principio y sin repetirse.
  Future<void> registrarReciente(String id) async {
    if (state.recientes.isNotEmpty && state.recientes.first == id) return;
    final recs = [
      id,
      ...state.recientes.where((e) => e != id),
    ].take(maxRecientes).toList();
    state = LugaresGuardados(favoritos: state.favoritos, recientes: recs);
    await ref.read(sharedPrefsProvider).setStringList(_kRec, recs);
  }

  Future<void> borrarRecientes() async {
    state = LugaresGuardados(favoritos: state.favoritos);
    await ref.read(sharedPrefsProvider).remove(_kRec);
  }
}

final lugaresGuardadosProvider =
    NotifierProvider<LugaresGuardadosController, LugaresGuardados>(
        LugaresGuardadosController.new);

// --- Avisos / notificaciones ---

final avisosProvider = FutureProvider<List<Aviso>>((ref) => cargarAvisos());

/// Eventos del campus (semilla de ejemplo hasta tener backend).
final eventosProvider = FutureProvider<List<Evento>>((ref) => cargarEventos());

/// Fuente de la hora actual. No se memoriza el valor (solo la función) para
/// que quien la use vea el día correcto aunque la app lleve horas abierta;
/// las pruebas la sustituyen por un reloj falso.
final ahoraProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Ids de avisos leídos (persistido).
class AvisosLeidosController extends Notifier<Set<String>> {
  static const _k = 'avisos.leidos';

  @override
  Set<String> build() =>
      ref.read(sharedPrefsProvider).getStringList(_k)?.toSet() ?? <String>{};

  Future<void> marcarLeido(String id) async {
    state = {...state, id};
    await ref.read(sharedPrefsProvider).setStringList(_k, state.toList());
  }

  Future<void> marcarTodos(Iterable<String> ids) async {
    state = {...state, ...ids};
    await ref.read(sharedPrefsProvider).setStringList(_k, state.toList());
  }
}

final avisosLeidosProvider =
    NotifierProvider<AvisosLeidosController, Set<String>>(
        AvisosLeidosController.new);

final avisosNoLeidosProvider = Provider<int>((ref) {
  final avisos = ref.watch(avisosProvider).valueOrNull ?? const [];
  final leidos = ref.watch(avisosLeidosProvider);
  return avisos.where((a) => !leidos.contains(a.id)).length;
});

/// Aviso a mostrar como banner en el inicio (`null` si ya se descartó).
final bannerDescartadoProvider = StateProvider<String?>((ref) => null);

final avisoDestacadoProvider = Provider<Aviso?>((ref) {
  final avisos = ref.watch(avisosProvider).valueOrNull ?? const [];
  final descartado = ref.watch(bannerDescartadoProvider);
  final leidos = ref.watch(avisosLeidosProvider);
  for (final a in avisos) {
    if (a.id == descartado) continue;
    if (leidos.contains(a.id)) continue;
    if (a.categoria == CategoriaAviso.importante ||
        a.categoria == CategoriaAviso.ruta) {
      return a;
    }
  }
  return null;
});

// --- Calendario académico ---

final calendarioProvider =
    FutureProvider<CalendarioUes>((ref) => cargarCalendario());
