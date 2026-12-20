import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../design_system/widgets.dart';
import '../../services/permisos_service.dart';
import '../../services/ubicacion_service.dart';
import 'aviso_privacidad.dart';

/// Ajustes → Permisos y privacidad: estado de cada permiso (se vuelve a
/// consultar al regresar a la app) y aviso de privacidad en borrador.
class PermisosPrivacidadScreen extends ConsumerStatefulWidget {
  const PermisosPrivacidadScreen({super.key});

  @override
  ConsumerState<PermisosPrivacidadScreen> createState() =>
      _PermisosPrivacidadScreenState();
}

class _PermisosPrivacidadScreenState
    extends ConsumerState<PermisosPrivacidadScreen>
    with WidgetsBindingObserver {
  EstadoPermiso? _ubicacion;
  EstadoPermiso? _avisos;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _consultar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _consultar();
  }

  Future<void> _consultar() async {
    final permisos = ref.read(permisosServiceProvider);
    final u = await permisos.estadoUbicacion();
    final a = await permisos.estadoNotificaciones();
    if (!mounted) return;
    setState(() {
      _ubicacion = u;
      _avisos = a;
    });
  }

  Future<void> _abrirAjustes() async {
    final abierto = await UbicacionService.instance.abrirAjustesApp();
    if (!abierto && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content:
              Text('Abre los ajustes de tu dispositivo y busca esta app.')));
    }
  }

  Future<void> _pedirUbicacion() async {
    await ref.read(permisosServiceProvider).pedirUbicacion();
    await _consultar();
  }

  Future<void> _pedirAvisos() async {
    await ref.read(permisosServiceProvider).pedirNotificaciones();
    await _consultar();
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Permisos y privacidad')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            20, 12, 20, 32 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          const EncabezadoSeccion('Permisos'),
          const SizedBox(height: 8),
          Text(
            'La app funciona sin ningún permiso. Actívalos solo si quieres '
            'esas funciones; puedes cambiarlos cuando quieras.',
            style:
                tema.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          _FilaPermiso(
            icono: Icons.my_location_outlined,
            titulo: 'Ubicación',
            explicacion:
                'Para mostrar tu punto en el mapa y trazar rutas desde donde '
                'estás. Solo mientras la app está abierta.',
            estado: _ubicacion,
            onPermitir: _pedirUbicacion,
            onAjustes: _abrirAjustes,
          ),
          const SizedBox(height: 12),
          _FilaPermiso(
            icono: Icons.notifications_outlined,
            titulo: 'Avisos del campus',
            explicacion:
                'Para avisarte de accesos cerrados, eventos y comunicados.',
            estado: _avisos,
            onPermitir: _pedirAvisos,
            onAjustes: _abrirAjustes,
          ),
          const SizedBox(height: 28),
          const EncabezadoSeccion('Aviso de privacidad'),
          const SizedBox(height: 8),
          TarjetaUes(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, color: cs.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(avisoBorrador, style: tema.textTheme.titleSmall),
                ),
              ],
            ),
          ),
          for (final s in avisoPrivacidad) ...[
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(s.titulo, style: tema.textTheme.titleSmall),
            ),
            const SizedBox(height: 4),
            Text(s.texto,
                style: tema.textTheme.bodyMedium
                    ?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}

class _FilaPermiso extends StatelessWidget {
  const _FilaPermiso({
    required this.icono,
    required this.titulo,
    required this.explicacion,
    required this.estado,
    required this.onPermitir,
    required this.onAjustes,
  });

  final IconData icono;
  final String titulo;
  final String explicacion;
  final EstadoPermiso? estado;
  final VoidCallback onPermitir;
  final VoidCallback onAjustes;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final cs = tema.colorScheme;
    final (etiqueta, accion) = switch (estado) {
      null => ('Consultando…', null),
      EstadoPermiso.concedido => ('Permitido', null),
      EstadoPermiso.noConcedido => ('No permitido', 'Permitir'),
      EstadoPermiso.bloqueado => ('Bloqueado en el sistema', 'Abrir ajustes'),
      EstadoPermiso.noDisponible => ('No disponible en este dispositivo', null),
    };
    return TarjetaUes(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconoCuadro(icono),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo, style: tema.textTheme.titleSmall),
                const SizedBox(height: 2),
                Text('Estado: $etiqueta',
                    style:
                        tema.textTheme.labelLarge?.copyWith(color: cs.primary)),
                const SizedBox(height: 4),
                Text(explicacion,
                    style: tema.textTheme.bodySmall
                        ?.copyWith(color: cs.onSurfaceVariant)),
                if (accion != null) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: estado == EstadoPermiso.bloqueado
                        ? onAjustes
                        : onPermitir,
                    child: Text(accion),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
