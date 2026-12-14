import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../data/providers.dart';
import 'animaciones.dart';
import 'hapticos.dart';

/// Estructura principal: las cuatro pestañas (Mapa · Explorar · Avisos ·
/// Perfil) con la barra inferior. Cada pestaña conserva su estado y su pila
/// de navegación; las pantallas de detalle (ruta, ficha, docente…) se abren
/// encima, a pantalla completa.
class EstructuraPestanas extends ConsumerWidget {
  const EstructuraPestanas({super.key, required this.shell});

  final StatefulNavigationShell shell;

  static const destinos =
      <({String etiqueta, IconData icono, IconData activo})>[
    (etiqueta: 'Mapa', icono: LucideIcons.map, activo: Icons.map),
    (
      etiqueta: 'Explorar',
      icono: LucideIcons.compass,
      activo: LucideIcons.compass
    ),
    (
      etiqueta: 'Avisos',
      icono: LucideIcons.bell,
      activo: LucideIcons.bell,
    ),
    (
      etiqueta: 'Perfil',
      icono: LucideIcons.user,
      activo: LucideIcons.user,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final noLeidos = ref.watch(avisosNoLeidosProvider);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: TransicionPestanas(indice: shell.currentIndex, child: shell),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: cs.outlineVariant)),
        ),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) {
            unawaited(
                ref.read(hapticosProvider).sentir(EventoHaptico.seleccion));
            // Tocar la pestaña activa regresa a su pantalla inicial.
            shell.goBranch(i, initialLocation: i == shell.currentIndex);
          },
          destinations: [
            for (final (i, d) in destinos.indexed)
              NavigationDestination(
                icon: _icono(d.icono, i == 2 ? noLeidos : 0),
                selectedIcon: _icono(d.activo, i == 2 ? noLeidos : 0),
                label: d.etiqueta,
                tooltip: i == 2 && noLeidos > 0
                    ? 'Avisos, $noLeidos sin leer'
                    : d.etiqueta,
              ),
          ],
        ),
      ),
    );
  }

  Widget _icono(IconData icono, int cuenta) {
    if (cuenta <= 0) return Icon(icono);
    return Badge(
      label: InsigniaLatido(
        cuenta: cuenta,
        child: Text(cuenta > 99 ? '99+' : '$cuenta'),
      ),
      child: Icon(icono),
    );
  }
}
