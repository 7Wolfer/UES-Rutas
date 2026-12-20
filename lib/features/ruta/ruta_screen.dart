import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/animaciones.dart';
import '../../core/compartir.dart';
import '../../core/formato.dart';
import '../../core/mapas_externos.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/routing.dart';
import '../../design_system/widgets.dart';
import '../../services/ubicacion_service.dart';
import '../ajustes/settings_controller.dart';
import '../mapa/camara_animada.dart';
import '../mapa/mapa_campus.dart';
import 'selector_origen.dart';
import 'texto_ruta.dart';

class RutaScreen extends ConsumerStatefulWidget {
  const RutaScreen({
    super.key,
    required this.destinoId,
    this.origenId = 'lug_acceso_principal',
    this.accesibleInicial = false,
  });

  final String destinoId;
  final String origenId;
  final bool accesibleInicial;

  @override
  ConsumerState<RutaScreen> createState() => _RutaScreenState();
}

class _RutaScreenState extends ConsumerState<RutaScreen>
    with TickerProviderStateMixin {
  final _map = MapController();
  late final CamaraAnimada _camara;
  RutaCalculada? _ultimaEncuadrada;

  /// El usuario (o un enlace nuevo) ya fijó el origen: la ubicación que llegue
  /// tarde no debe pisarlo.
  bool _origenFijado = false;
  late bool _accesible = widget.accesibleInicial;
  late String _origenId = widget.origenId;

  @override
  void initState() {
    super.initState();
    _camara = CamaraAnimada(
      controller: _map,
      vsync: this,
      reducirMovimiento: () =>
          mounted && MediaQuery.disableAnimationsOf(context),
    );
    _quizaUsarMiUbicacion();
  }

  @override
  void didUpdateWidget(covariant RutaScreen old) {
    super.didUpdateWidget(old);
    // go_router reutiliza la pantalla al cambiar solo los parámetros de la
    // URL (p. ej. un enlace compartido abierto sobre otra ruta).
    if (old.origenId != widget.origenId) {
      _origenId = widget.origenId;
      _origenFijado = true;
    }
    if (old.accesibleInicial != widget.accesibleInicial) {
      _accesible = widget.accesibleInicial;
    }
  }

  @override
  void dispose() {
    _camara.dispose();
    _map.dispose();
    super.dispose();
  }

  /// Si el llamador no eligió un origen y ya hay permiso de ubicación concedido,
  /// usa la posición del usuario como origen. No dispara ningún diálogo.
  Future<void> _quizaUsarMiUbicacion() async {
    if (widget.origenId != 'lug_acceso_principal') return;
    if (!await UbicacionService.instance.permisoConcedido()) return;
    if (!mounted) return;
    final r = await ref.read(posicionUsuarioProvider.notifier).localizar();
    if (!mounted || !r.exito || _origenFijado) return;
    setState(() => _origenId = Lugar.idMiUbicacion);
  }

  Future<void> _editarOrigen(CampusData campus) async {
    final elegido = await mostrarSelectorOrigen(
      context,
      campus: campus,
      destinoId: widget.destinoId,
    );
    if (elegido != null && mounted) {
      setState(() {
        _origenId = elegido;
        _origenFijado = true;
      });
    }
  }

  /// Re-encuadra con animación cuando cambia la ruta (origen o modo accesible).
  void _encuadrarRuta(RutaCalculada? ruta) {
    if (ruta == null || ruta.puntos.length < 2) return;
    if (identical(ruta, _ultimaEncuadrada)) return;
    final primera = _ultimaEncuadrada == null;
    _ultimaEncuadrada = ruta;
    if (primera) return; // el mapa ya arranca encuadrado en la ruta inicial
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _camara.encuadrar(CameraFit.bounds(
        bounds: LatLngBounds.fromPoints(
            ruta.puntos.map((p) => p.toLatLng()).toList()),
        padding: const EdgeInsets.all(56),
        maxZoom: 18.5,
      ));
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(campusDataProvider);
    final motor = ref.watch(motorRutasProvider);
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    final destino = data.valueOrNull?.lugar(widget.destinoId);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cómo llegar'),
        actions: [
          if (destino != null)
            Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.ios_share),
                tooltip: 'Compartir',
                onPressed: () => compartir(
                  context,
                  titulo: 'Cómo llegar a ${destino.nombre} — UES Rutas',
                  ruta: '/ruta?destino=${widget.destinoId}',
                ),
              ),
            ),
        ],
      ),
      body: data.when(
        loading: () => const EsqueletoPantalla(),
        error: (e, _) => const EstadoVacio(
          icono: Icons.cloud_off_outlined,
          titulo: 'No pudimos cargar el campus',
          descripcion: 'Revisa tu conexión e inténtalo de nuevo.',
        ),
        data: (campus) {
          final pos = ref.watch(posicionUsuarioProvider);
          final origen = _origenId == Lugar.idMiUbicacion
              ? (pos != null
                  ? Lugar.miUbicacion(pos)
                  : campus.lugar('lug_acceso_principal'))
              : campus.lugar(_origenId);
          final destino = campus.lugar(widget.destinoId);
          if (origen == null || destino == null || motor == null) {
            return const EstadoVacio(
              icono: Icons.wrong_location_outlined,
              titulo: 'No se pudo trazar la ruta',
            );
          }

          final mismoLugar = yaEstasEnDestino(origen, destino);
          final ruta = mismoLugar
              ? null
              : ref.watch(rutaProvider(SolicitudRuta(
                  origenId: origen.id,
                  destinoId: destino.id,
                  accesible: _accesible,
                  origenLat: origen.punto.lat,
                  origenLng: origen.punto.lng,
                )));
          _encuadrarRuta(ruta);

          return Column(
            children: [
              SizedBox(
                height: MediaQuery.sizeOf(context).height * 0.4,
                child: MapaCampus(
                  data: campus,
                  controller: _map,
                  oscuro: oscuro,
                  ruta: ruta,
                  lugarDestacadoId: destino.id,
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  children: [
                    _OrigenDestino(
                      origen: origen,
                      destino: destino,
                      onEditarOrigen: () => _editarOrigen(campus),
                    ),
                    const SizedBox(height: 14),
                    if (mismoLugar)
                      const EstadoVacio(
                        icono: Icons.place_outlined,
                        titulo: 'Ya estás en tu destino',
                      )
                    else if (ruta == null)
                      const EsqueletoPantalla(filas: 2)
                    else if (ruta.sinRuta)
                      const EstadoVacio(
                        icono: Icons.error_outline,
                        titulo: 'Sin ruta disponible',
                        descripcion:
                            'No encontramos un camino peatonal entre estos dos '
                            'puntos.',
                      )
                    else
                      ..._detalleRuta(context, motor, origen, destino, ruta),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _detalleRuta(
    BuildContext context,
    MotorRutas motor,
    Lugar origen,
    Lugar destino,
    RutaCalculada ruta,
  ) {
    final cs = Theme.of(context).colorScheme;
    final pasos = motor.describir(ruta, origen: origen, destino: destino);
    final llegada = ruta.llegadaExterna;
    return [
      if (llegada != null) ...[
        _LlegarAlCampus(llegada: llegada),
        const SizedBox(height: 12),
      ],
      Row(
        children: [
          _Metrica(
            icono: Icons.straighten,
            valor: ruta.distancia,
            formatear: (v) => '${v.round()} m',
            etiqueta: llegada == null ? 'Distancia' : 'Dentro del campus',
          ),
          const SizedBox(width: 12),
          _Metrica(
            icono: Icons.schedule,
            valor: ruta
                .duracionPara(velocidadMarcha(ref.watch(settingsProvider),
                    accesible: _accesible))
                .inSeconds
                .toDouble(),
            formatear: (v) => duracionLegible(Duration(seconds: v.round())),
            etiqueta: 'Caminando',
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (llegada == null)
        Row(
          children: [
            Expanded(
              child: Presionable(
                child: FilledButton.icon(
                  onPressed: () => context.push(_urlNavegar(destino, origen)),
                  icon: const Icon(Icons.navigation),
                  label: const Text('Iniciar'),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Presionable(
                child: OutlinedButton.icon(
                  onPressed: () =>
                      context.push('${_urlNavegar(destino, origen)}&sim=1'),
                  icon: const Icon(Icons.play_circle_outline),
                  label: const Text('Vista previa'),
                ),
              ),
            ),
          ],
        ),
      const SizedBox(height: 16),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _accesible,
        onChanged: (v) => setState(() => _accesible = v),
        title: const Text('Ruta accesible'),
        subtitle: Text(
          'Evita escalones; prioriza rampas.',
          style: Theme.of(context)
              .textTheme
              .bodySmall
              ?.copyWith(color: cs.onSurfaceVariant),
        ),
        secondary: const Icon(Icons.accessible),
      ),
      if (_accesible && ruta.usaRampa)
        const _Aviso('Ruta sin escalones · usa rampa de acceso.'),
      if (!_accesible && ruta.usaEscaleras)
        const _Aviso(
          'Esta ruta incluye un escalón. Activa "Ruta accesible" para una '
          'alternativa.',
        ),
      const SizedBox(height: 16),
      const EncabezadoSeccion('Indicaciones'),
      const SizedBox(height: 4),
      ..._pasos(context, pasos),
    ];
  }

  String _urlNavegar(Lugar destino, Lugar origen) =>
      '/navegar?destino=${destino.id}&origen=${origen.id}'
      '${_accesible ? '&accesible=1' : ''}';

  List<Widget> _pasos(BuildContext context, List<PasoRuta> pasos) {
    final cs = Theme.of(context).colorScheme;
    return [
      for (var i = 0; i < pasos.length; i++)
        AparicionEscalonada(
          indice: i,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(pasos[i].icono, size: 18, color: cs.primary),
                    ),
                    if (i != pasos.length - 1)
                      Container(width: 2, height: 20, color: cs.outlineVariant),
                  ],
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(pasos[i].texto,
                        style: Theme.of(context).textTheme.bodyLarge),
                  ),
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

class _OrigenDestino extends StatelessWidget {
  const _OrigenDestino({
    required this.origen,
    required this.destino,
    required this.onEditarOrigen,
  });
  final Lugar origen;
  final Lugar destino;
  final VoidCallback onEditarOrigen;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return TarjetaUes(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          InkWell(
            onTap: onEditarOrigen,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
              child: _fila(
                context,
                Icons.trip_origin,
                'Desde',
                origen.nombre,
                trailing:
                    Icon(Icons.edit_outlined, size: 18, color: cs.primary),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 25),
            child: Align(
              alignment: Alignment.centerLeft,
              child: SizedBox(
                height: 12,
                child: VerticalDivider(width: 2, color: cs.outlineVariant),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: _fila(context, Icons.place, 'Hasta', destino.nombre),
          ),
        ],
      ),
    );
  }

  Widget _fila(BuildContext context, IconData i, String label, String value,
      {Widget? trailing}) {
    return Row(
      children: [
        Icon(i, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Text('$label  ',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                )),
        Expanded(
          child: Text(value,
              style: Theme.of(context).textTheme.titleSmall,
              overflow: TextOverflow.ellipsis),
        ),
        if (trailing != null) trailing,
      ],
    );
  }
}

/// Origen lejos del campus: la app guía desde el acceso; el trayecto por la
/// ciudad lo resuelve la app de mapas del teléfono.
class _LlegarAlCampus extends StatelessWidget {
  const _LlegarAlCampus({required this.llegada});
  final LlegadaExterna llegada;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return TarjetaUes(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.directions_car, size: 20, color: cs.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Primero llega al campus', style: tt.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      'Estás a ${distanciaLegible(llegada.distanciaRecta)} del '
                      '${llegada.acceso.nombre}. Desde ahí te guiamos dentro '
                      'del campus.',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Presionable(
              child: FilledButton.tonalIcon(
                onPressed: () =>
                    abrirIndicaciones(context, llegada.acceso.punto),
                icon: const Icon(Icons.map_outlined),
                label: const Text('Abrir en Mapas'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Metrica extends StatelessWidget {
  const _Metrica(
      {required this.icono,
      required this.valor,
      required this.formatear,
      required this.etiqueta});
  final IconData icono;
  final double valor;
  final String Function(double v) formatear;
  final String etiqueta;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Expanded(
      child: TarjetaUes(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icono, size: 18, color: cs.onSurfaceVariant),
            const SizedBox(height: 6),
            NumeroAnimado(
                valor: valor,
                formatear: formatear,
                estilo: Theme.of(context).textTheme.titleMedium),
            Text(etiqueta,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    )),
          ],
        ),
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, size: 18, color: cs.onSecondaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Text(texto,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSecondaryContainer,
                    )),
          ),
        ],
      ),
    );
  }
}
