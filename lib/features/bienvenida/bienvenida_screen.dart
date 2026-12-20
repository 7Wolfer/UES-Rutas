import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/movimiento.dart';
import '../../services/permisos_service.dart';
import '../ajustes/settings_controller.dart';
import 'bienvenida_controller.dart';

class _Pagina {
  const _Pagina(this.icono, this.titulo, this.texto);
  final IconData icono;
  final String titulo;
  final String texto;
}

const _paginas = [
  _Pagina(
    Icons.travel_explore_outlined,
    'Encuentra lo que buscas',
    'Edificios, aulas, laboratorios, baños y docentes del campus Hermosillo, '
        'en un mapa y un buscador que entiende cómo hablas.',
  ),
  _Pagina(
    Icons.directions_walk_outlined,
    'Llega sin perderte',
    'Te guiamos paso a paso por los andadores del campus, con referencias a '
        'los edificios que vas viendo.',
  ),
  _Pagina(
    Icons.accessible_forward_outlined,
    'Pensada para todas las personas',
    'Rutas accesibles que evitan escaleras, texto ajustable, alto contraste '
        'y compatibilidad con lector de pantalla.',
  ),
  _Pagina(
    Icons.shield_outlined,
    'Tu privacidad, primero',
    'Todo funciona sin darnos permisos. Si quieres, puedes activar la '
        'ubicación (para trazar rutas desde donde estás) y los avisos del '
        'campus. Puedes cambiarlo cuando quieras en Ajustes.',
  ),
];

/// Primera apertura: presenta la app y deja elegir (sin presionar) los
/// permisos de ubicación y avisos, explicándolos antes del diálogo del sistema.
class BienvenidaScreen extends ConsumerStatefulWidget {
  const BienvenidaScreen({super.key});

  @override
  ConsumerState<BienvenidaScreen> createState() => _BienvenidaScreenState();
}

class _BienvenidaScreenState extends ConsumerState<BienvenidaScreen> {
  final _controller = PageController();
  int _pagina = 0;
  bool _ubicacionActiva = false;
  bool _avisosActivos = false;

  bool get _ultima => _pagina == _paginas.length - 1;

  Future<void> _terminar() async {
    await marcarBienvenidaVista(ref);
    if (mounted) context.go('/');
  }

  Future<void> _siguiente() async {
    if (_ultima) return _terminar();
    await _controller.nextPage(
      duration: Movimiento.de(context, Movimiento.media),
      curve: Movimiento.estandar,
    );
  }

  /// Hoja que explica para qué se pide el permiso; solo si la persona acepta
  /// continuar se muestra el diálogo del sistema.
  Future<bool> _explicar(String titulo, String texto) async {
    final r = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(titulo, style: Theme.of(c).textTheme.titleLarge),
              const SizedBox(height: 8),
              Text(texto),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: const Text('Continuar'),
                ),
              ),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Ahora no'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return r ?? false;
  }

  Future<void> _activarUbicacion() async {
    final ok = await _explicar(
      'Usar tu ubicación',
      'La usamos solo mientras la app está abierta, para trazar rutas desde '
          'donde estás y mostrar tu punto en el mapa. No se guarda ni se '
          'comparte.',
    );
    if (!ok || !mounted) return;
    final r = await ref.read(permisosServiceProvider).pedirUbicacion();
    if (!mounted) return;
    setState(() => _ubicacionActiva = r == ResultadoPermiso.concedido);
  }

  Future<void> _activarAvisos() async {
    final ok = await _explicar(
      'Recibir avisos',
      'Te avisamos de cambios importantes en el campus: accesos cerrados, '
          'eventos y comunicados. Puedes elegir cuáles en Ajustes.',
    );
    if (!ok || !mounted) return;
    final r = await ref.read(permisosServiceProvider).pedirNotificaciones();
    if (!mounted) return;
    final activos = r == ResultadoPermiso.concedido;
    await ref.read(settingsProvider.notifier).setNotificaciones(activos);
    if (mounted) setState(() => _avisosActivos = activos);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _terminar,
                child: const Text('Omitir'),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _paginas.length,
                onPageChanged: (i) => setState(() => _pagina = i),
                itemBuilder: (c, i) {
                  final p = _paginas[i];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 480),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const SizedBox(height: 24),
                            Container(
                              width: 112,
                              height: 112,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: tema.colorScheme.primary
                                    .withValues(alpha: 0.10),
                              ),
                              child: Icon(p.icono,
                                  size: 52, color: tema.colorScheme.primary),
                            ),
                            const SizedBox(height: 32),
                            Text(p.titulo,
                                textAlign: TextAlign.center,
                                style: tema.textTheme.headlineSmall),
                            const SizedBox(height: 12),
                            Text(p.texto,
                                textAlign: TextAlign.center,
                                style: tema.textTheme.bodyLarge),
                            if (i == _paginas.length - 1) ...[
                              const SizedBox(height: 24),
                              OutlinedButton.icon(
                                onPressed:
                                    _ubicacionActiva ? null : _activarUbicacion,
                                icon: Icon(_ubicacionActiva
                                    ? Icons.check_circle_outline
                                    : Icons.my_location_outlined),
                                label: Text(_ubicacionActiva
                                    ? 'Ubicación activada'
                                    : 'Activar ubicación'),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton.icon(
                                onPressed:
                                    _avisosActivos ? null : _activarAvisos,
                                icon: Icon(_avisosActivos
                                    ? Icons.check_circle_outline
                                    : Icons.notifications_outlined),
                                label: Text(_avisosActivos
                                    ? 'Avisos activados'
                                    : 'Activar avisos'),
                              ),
                              TextButton(
                                onPressed: () =>
                                    context.push('/ajustes/permisos'),
                                child: const Text('Ver aviso de privacidad'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _paginas.length; i++)
                  AnimatedContainer(
                    duration: Movimiento.de(context, Movimiento.rapida),
                    margin: const EdgeInsets.all(4),
                    width: i == _pagina ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: i == _pagina
                          ? tema.colorScheme.primary
                          : tema.colorScheme.outlineVariant,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _siguiente,
                  child: Text(_ultima ? 'Empezar' : 'Siguiente'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
