import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ues_rutas/core/formato.dart';
import 'package:ues_rutas/core/mapas_externos.dart';
import 'package:ues_rutas/core/theme.dart';
import 'package:ues_rutas/data/campus_repository.dart';
import 'package:ues_rutas/data/models.dart';
import 'package:ues_rutas/data/providers.dart';
import 'package:ues_rutas/data/routing.dart';
import 'package:ues_rutas/features/ajustes/settings_controller.dart';
import 'package:ues_rutas/features/ruta/ruta_screen.dart';

/// Centro de Hermosillo, ~4.9 km al norte del campus.
const _centro = LatLng(29.0729, -110.9559);
const _lejos = LatLng(29.1650, -110.9600);

class _PosicionFija extends PosicionUsuarioNotifier {
  _PosicionFija(this.pos);
  final LatLng pos;
  @override
  LatLng? build() => pos;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late CampusData data;
  late MotorRutas motor;

  setUpAll(() async {
    data = await const SeedCampusRepository().cargar();
    motor = MotorRutas(data);
  });

  /// Puntos de los nodos de entrada de cada acceso.
  Map<String, List<Punto>> puntosAcceso() => {
        for (final id in MotorRutas.accesos)
          id: [
            for (final n in motor.geo.nodosPorLugar[id] ?? const <int>[])
              motor.geo.nodo(n).punto,
          ],
      };

  String? accesoEn(Punto p) {
    for (final e in puntosAcceso().entries) {
      if (e.value.any((q) => q.distanciaA(p) < 0.5)) return e.key;
    }
    return null;
  }

  group('origen fuera del campus', () {
    for (final (nombre, pos) in [('centro', _centro), ('norte', _lejos)]) {
      test('lejos ($nombre): la ruta empieza en un acceso, sin recta', () {
        final destino = data.lugar('lug_aula_magna_biblioteca')!;
        final ruta = motor.calcular(
            origen: Lugar.miUbicacion(pos), destino: destino, accesible: false);

        expect(ruta.sinRuta, isFalse);
        final llegada = ruta.llegadaExterna;
        expect(llegada, isNotNull);
        expect(llegada!.distanciaRecta, greaterThan(1000));
        expect(MotorRutas.accesos, contains(llegada.acceso.id));
        expect(accesoEn(ruta.puntos.first), llegada.acceso.id);
        expect(ruta.distancia, lessThan(1000));
        expect(ruta.tramoAproximacion, 0);

        final pasos = motor.describir(ruta,
            origen: Lugar.miUbicacion(pos), destino: destino);
        expect(pasos.first.texto, contains(llegada.acceso.nombre));
      });
    }

    test('cerca: tramo punteado corto que termina en un acceso', () {
      final principal = data.lugar('lug_acceso_principal')!.punto;
      // ~110 m al sur del Acceso Principal (calle / estacionamiento).
      final cerca =
          Lugar.miUbicacion(LatLng(principal.lat - 0.001, principal.lng));
      final destino = data.lugar('lug_aula_magna_biblioteca')!;
      final ruta =
          motor.calcular(origen: cerca, destino: destino, accesible: false);

      expect(ruta.llegadaExterna, isNull);
      if (ruta.tramoAproximacion > 0) {
        expect(ruta.tramoAproximacion,
            lessThanOrEqualTo(MotorRutas.umbralLlegadaExterna));
        expect(ruta.puntos.first.lat, cerca.punto.lat);
        expect(accesoEn(ruta.puntos[1]), isNotNull);
      }
    });

    test('en modo accesible no entra por un acceso con escaleras', () {
      for (final destino in data.lugares.take(20)) {
        final ruta = motor.calcular(
            origen: Lugar.miUbicacion(_centro),
            destino: destino,
            accesible: true);
        if (ruta.sinRuta) continue;
        expect(ruta.usaEscaleras, isFalse, reason: destino.id);
      }
    });
  });

  group('app de mapas externa', () {
    const p = Punto(29.120977, -110.961881);

    test('Apple Maps', () {
      final u = urlIndicaciones(p, apple: true);
      expect(u.host, 'maps.apple.com');
      expect(u.queryParameters['daddr'], '29.120977,-110.961881');
    });

    test('Google Maps', () {
      final u = urlIndicaciones(p, apple: false);
      expect(u.scheme, 'https');
      expect(u.host, 'www.google.com');
      expect(u.path, '/maps/dir/');
      expect(u.queryParameters['api'], '1');
      expect(u.queryParameters['destination'], '29.120977,-110.961881');
    });

    test('distancia legible', () {
      expect(distanciaLegible(850), '850 m');
      expect(distanciaLegible(4879), '4.9 km');
      expect(distanciaLegible(12400), '12 km');
    });
  });

  testWidgets('Cómo llegar desde lejos ofrece abrir la app de mapas',
      (tester) async {
    // Las teselas fuera del paquete offline irían a la red, que en pruebas no
    // existe: esos errores de imagen no son parte de lo que se prueba.
    final original = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exception is NetworkImageLoadException) return;
      original?.call(d);
    };
    addTearDown(() => FlutterError.onError = original);

    SharedPreferences.setMockInitialValues({'bienvenida.vista': true});
    final prefs = await SharedPreferences.getInstance();
    final teselas = await tester.runAsync(() async {
      final raw = await rootBundle.loadString('assets/tiles/manifest.json');
      return (jsonDecode(raw) as List).cast<String>().toSet();
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          campusDataProvider.overrideWith((ref) => data),
          teselasBundledProvider.overrideWithValue(teselas!),
          posicionUsuarioProvider.overrideWith(() => _PosicionFija(_centro)),
        ],
        child: MaterialApp(
          theme: UesTheme.light,
          locale: const Locale('es'),
          supportedLocales: const [Locale('es')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const RutaScreen(
            destinoId: 'lug_aula_magna_biblioteca',
            origenId: Lugar.idMiUbicacion,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));

    expect(find.text('Primero llega al campus'), findsOneWidget);
    expect(find.text('Abrir en Mapas'), findsOneWidget);
    expect(find.text('Dentro del campus'), findsOneWidget);
    expect(find.textContaining('camino más cercano'), findsNothing);
  });
}
