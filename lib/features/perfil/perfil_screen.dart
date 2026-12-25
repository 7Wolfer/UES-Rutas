import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../core/animaciones.dart';
import '../../core/brand.dart';
import '../../core/config.dart';
import '../../design_system/widgets.dart';
import '../atencion/atencion.dart';

/// Pestaña "Perfil": sesión, trámites, atención y ajustes.
class PerfilScreen extends StatelessWidget {
  const PerfilScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final secciones = <Widget>[
      const _TarjetaSesion(),
      const _Seccion(titulo: 'Universidad', items: [
        _Opcion(
          icono: Icons.calendar_view_week_outlined,
          titulo: 'Mi horario',
          subtitulo: 'Tus clases, la próxima y cómo llegar',
          ruta: '/horario',
        ),
        _Opcion(
          icono: Icons.badge_outlined,
          titulo: 'Credencialización',
          subtitulo: 'Credencial digital, calendario y requisitos',
          ruta: '/credencializacion',
        ),
      ]),
      const _Seccion(titulo: 'Atención', items: [
        _Opcion(
          icono: Icons.chat_outlined,
          titulo: 'Escribir por WhatsApp',
          subtitulo: 'Dudas sobre trámites y servicios',
          alTocar: Atencion.whatsApp,
        ),
        _Opcion(
          icono: Icons.call_outlined,
          titulo: 'Llamar a Atención',
          alTocar: Atencion.llamar,
        ),
      ]),
      const _Seccion(titulo: 'App', items: [
        _Opcion(
          icono: Icons.tune,
          titulo: 'Ajustes',
          subtitulo: 'Tema, tamaño de letra, accesibilidad',
          ruta: '/ajustes',
        ),
        if (AppConfig.mostrarCatalogoDiseno)
          _Opcion(
            icono: Icons.palette_outlined,
            titulo: 'Sistema de diseño',
            ruta: '/catalogo',
          ),
      ]),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Column(
          children: [
            SvgPicture.asset('assets/brand/ues_isotipo.svg',
                height: 28, excludeFromSemantics: true),
            const SizedBox(height: 8),
            Text(
              'UES Rutas · versión ${AppConfig.version}\n'
              'Prototipo de prácticas profesionales · no oficial',
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    ];

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          const SliverAppBar.medium(title: Text('Perfil')),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverList.separated(
              itemCount: secciones.length,
              separatorBuilder: (_, __) => const SizedBox(height: 20),
              itemBuilder: (context, i) =>
                  AparicionEscalonada(indice: i, child: secciones[i]),
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaSesion extends StatelessWidget {
  const _TarjetaSesion();

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final oscuro = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: oscuro
              ? const [Color(0xFF4A0C22), Color(0xFF2C0814)]
              : const [UesBrand.vino, UesBrand.vinoOscuro],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                child: const Icon(Icons.person_outline_rounded,
                    color: Colors.white, size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('¡Hola!',
                        style: tt.titleLarge?.copyWith(color: Colors.white)),
                    Text(
                      'Entra con tu correo institucional para ver tu '
                      'credencial y tus avisos.',
                      style: tt.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.88)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (AppConfig.authEnabled) ...[
            const SizedBox(height: 16),
            Presionable(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: UesBrand.vino,
                  minimumSize: const Size(0, 48),
                ),
                onPressed: () => context.push('/auth'),
                icon: const Icon(Icons.login),
                label: const Text('Iniciar sesión'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({required this.titulo, required this.items});

  final String titulo;
  final List<_Opcion> items;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EncabezadoSeccion(titulo),
        TarjetaUes(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              for (final (i, o) in items.indexed) ...[
                if (i > 0)
                  Divider(height: 1, indent: 64, color: cs.outlineVariant),
                o,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Opcion extends StatelessWidget {
  const _Opcion({
    required this.icono,
    required this.titulo,
    this.subtitulo,
    this.ruta,
    this.alTocar,
  });

  final IconData icono;
  final String titulo;
  final String? subtitulo;
  final String? ruta;
  final Future<void> Function(BuildContext context)? alTocar;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      leading: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: cs.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icono, size: 20, color: cs.primary),
      ),
      title: Text(titulo, style: Theme.of(context).textTheme.titleSmall),
      subtitle: subtitulo == null ? null : Text(subtitulo!),
      trailing: Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
      onTap: () {
        if (ruta != null) {
          context.push(ruta!);
        } else {
          alTocar?.call(context);
        }
      },
    );
  }
}
