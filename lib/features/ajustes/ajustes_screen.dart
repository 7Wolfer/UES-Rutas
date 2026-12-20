import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config.dart';
import '../../design_system/widgets.dart';
import 'settings_controller.dart';

class AjustesScreen extends ConsumerWidget {
  const AjustesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final ctrl = ref.read(settingsProvider.notifier);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustes'),
        leading: regresoAPerfil(context),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            20, 12, 20, 32 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          const EncabezadoSeccion('Accesibilidad y apariencia'),
          const SizedBox(height: 8),
          Text('Tema', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                  value: ThemeMode.system,
                  label: Text('Sistema'),
                  tooltip: 'Según el sistema'),
              ButtonSegment(value: ThemeMode.light, label: Text('Claro')),
              ButtonSegment(value: ThemeMode.dark, label: Text('Oscuro')),
            ],
            selected: {s.themeMode},
            onSelectionChanged: (v) => ctrl.setThemeMode(v.first),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Text('Tamaño del texto',
                  style: Theme.of(context).textTheme.titleSmall),
              const Spacer(),
              Text('${(s.textScale * 100).round()}%',
                  style: Theme.of(context).textTheme.labelLarge),
            ],
          ),
          Slider(
            value: s.textScale,
            min: 0.85,
            max: 1.5,
            divisions: 13,
            label: '${(s.textScale * 100).round()}%',
            semanticFormatterCallback: (v) => '${(v * 100).round()} por ciento',
            onChanged: (v) => ctrl.setTextScale(v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: s.highContrast,
            onChanged: ctrl.setHighContrast,
            title: const Text('Alto contraste'),
            subtitle: const Text('Aumenta el contraste de bordes y texto.'),
          ),
          const SizedBox(height: 8),
          Text('Ritmo al caminar',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 4),
          Text(
            'Cambia el tiempo estimado de las rutas. En automático se usa '
            'ritmo lento en rutas accesibles y normal en las demás.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          SegmentedButton<VelocidadPreferida>(
            showSelectedIcon: false,
            segments: [
              for (final v in VelocidadPreferida.values)
                ButtonSegment(value: v, label: Text(v.etiqueta)),
            ],
            selected: {s.velocidad},
            onSelectionChanged: (v) => ctrl.setVelocidad(v.first),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: s.vibracion,
            onChanged: ctrl.setVibracion,
            title: const Text('Vibración'),
            subtitle: const Text('Respuesta táctil al elegir lugares y rutas.'),
          ),
          const SizedBox(height: 24),
          const EncabezadoSeccion('Cuenta'),
          const SizedBox(height: 8),
          TarjetaUes(
            child: Row(
              children: [
                const IconoCuadro(Icons.badge_outlined),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppConfig.authEnabled
                            ? 'Inicia sesión con tu correo institucional'
                            : 'Inicio de sesión institucional',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        AppConfig.authEnabled
                            ? 'Guarda favoritos y tu horario.'
                            : 'Pendiente: falta que el área de TI de la UES '
                                'defina la API para validar correo o matrícula. '
                                'Por ahora la app funciona sin cuenta.',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                      ),
                      if (AppConfig.authEnabled) ...[
                        const SizedBox(height: 10),
                        FilledButton(
                          onPressed: () => context.push('/auth'),
                          child: const Text('Continuar'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const EncabezadoSeccion('Acerca de'),
          const SizedBox(height: 4),
          if (AppConfig.mostrarCatalogoDiseno)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const IconoCuadro(Icons.palette_outlined),
              title: const Text('Sistema de diseño UES'),
              subtitle: const Text('Colores, tipografía y componentes'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/catalogo'),
            ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: IconoCuadro(Icons.dataset_outlined),
            title: Text('Datos de prueba'),
            subtitle: Text(
                'Edificios, aulas y docentes son ejemplos para la demo. Se '
                'reemplazan con el catálogo real y los planos de la UES.'),
          ),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: IconoCuadro(Icons.info_outline),
            title: Text('Versión'),
            subtitle: Text(
                '${AppConfig.nombreApp} ${AppConfig.version} · avance de prácticas'),
          ),
        ],
      ),
    );
  }
}
