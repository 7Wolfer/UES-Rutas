import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/brand.dart';
import '../core/movimiento.dart';

/// Campo de búsqueda universal (aula, edificio, servicio, docente).
class CampoBusqueda extends StatelessWidget {
  const CampoBusqueda({
    super.key,
    this.controller,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.hintText = 'Buscar edificio, servicio o docente',
  });

  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final String hintText;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    Widget campo(bool conTexto) => TextField(
          controller: c,
          autofocus: autofocus,
          textInputAction: TextInputAction.search,
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: const Icon(Icons.search),
            suffixIcon: AnimatedSwitcher(
              duration: Movimiento.de(context, Movimiento.rapida),
              transitionBuilder: (child, a) =>
                  ScaleTransition(scale: a, child: child),
              child: conTexto
                  ? IconButton(
                      key: const ValueKey('limpiar'),
                      icon: const Icon(Icons.close),
                      tooltip: 'Limpiar',
                      onPressed: () {
                        c?.clear();
                        onChanged?.call('');
                      },
                    )
                  : const SizedBox.shrink(key: ValueKey('vacio')),
            ),
          ),
        );
    // La "X" escucha al controlador: aparece y desaparece con el texto.
    if (c == null) return campo(false);
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: c,
      builder: (context, v, _) => campo(v.text.isNotEmpty),
    );
  }
}

/// Encoge ligeramente a su hijo mientras se presiona (respuesta táctil).
/// No interfiere con el ripple ni con la semántica del hijo.
class Presionable extends StatefulWidget {
  const Presionable({super.key, required this.child, this.escala = 0.96});

  final Widget child;
  final double escala;

  @override
  State<Presionable> createState() => _PresionableState();
}

class _PresionableState extends State<Presionable> {
  bool _abajo = false;

  void _poner(bool v) {
    if (_abajo != v) setState(() => _abajo = v);
  }

  @override
  Widget build(BuildContext context) {
    if (Movimiento.reducido(context)) return widget.child;
    return Listener(
      onPointerDown: (_) => _poner(true),
      onPointerUp: (_) => _poner(false),
      onPointerCancel: (_) => _poner(false),
      child: AnimatedScale(
        scale: _abajo ? widget.escala : 1,
        duration: Movimiento.presion,
        curve: Movimiento.estandar,
        child: widget.child,
      ),
    );
  }
}

/// Número que cambia con una transición suave (distancias, minutos).
class NumeroAnimado extends StatelessWidget {
  const NumeroAnimado({
    super.key,
    required this.valor,
    required this.formatear,
    this.estilo,
    this.duracion = Movimiento.lenta,
  });

  final double valor;
  final String Function(double v) formatear;
  final TextStyle? estilo;
  final Duration duracion;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: formatear(valor),
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: valor),
        duration: Movimiento.de(context, duracion),
        curve: Movimiento.entrada,
        builder: (context, v, _) => Text(formatear(v), style: estilo),
      ),
    );
  }
}

/// Bloque gris con brillo que recorre mientras algo carga. El brillo se
/// detiene solo (y no corre con "reducir movimiento" ni en pruebas).
class EsqueletoCarga extends StatefulWidget {
  const EsqueletoCarga({
    super.key,
    this.ancho = double.infinity,
    this.alto = 14,
    this.radio = 8,
  });

  final double ancho;
  final double alto;
  final double radio;

  @override
  State<EsqueletoCarga> createState() => _EsqueletoCargaState();
}

class _EsqueletoCargaState extends State<EsqueletoCarga>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );
  int _ciclos = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Movimiento.buclesPermitidos(context) &&
        !_c.isAnimating &&
        _ciclos < 6) {
      _c
        ..addStatusListener(_alTerminar)
        ..forward(from: 0);
    }
  }

  void _alTerminar(AnimationStatus s) {
    if (s != AnimationStatus.completed) return;
    _ciclos++;
    if (_ciclos < 6 && mounted) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final base = cs.surfaceContainerHighest;
    final brillo = Color.lerp(base, cs.surface, 0.6)!;
    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final x = -1.5 + 3 * _c.value;
          return Container(
            width: widget.ancho,
            height: widget.alto,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(widget.radio),
              gradient: LinearGradient(
                begin: Alignment(x - 0.6, 0),
                end: Alignment(x + 0.6, 0),
                colors: [base, brillo, base],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Marcador de posición de una pantalla completa mientras carga el campus:
/// reemplaza al spinner con bloques que anticipan el contenido.
class EsqueletoPantalla extends StatelessWidget {
  const EsqueletoPantalla({super.key, this.filas = 4});

  final int filas;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cargando',
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const EsqueletoCarga(ancho: 180, alto: 22),
            const SizedBox(height: 16),
            for (var i = 0; i < filas; i++) ...[
              const EsqueletoCarga(alto: 56, radio: 16),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

/// Insignia "Accesible" para espacios sin barreras.
class PastillaAccesible extends StatelessWidget {
  const PastillaAccesible({super.key, this.compacta = false});

  final bool compacta;

  @override
  Widget build(BuildContext context) {
    // En oscuro el azul institucional no contrasta: se usa uno claro.
    final azul = Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF9CC0FF)
        : const Color(0xFF2457A6);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compacta ? 6 : 10,
        vertical: compacta ? 2 : 4,
      ),
      decoration: BoxDecoration(
        color: azul.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.accessible, size: 15, color: azul),
          if (!compacta) ...[
            const SizedBox(width: 4),
            Text(
              'Accesible',
              style: Theme.of(context)
                  .textTheme
                  .labelMedium
                  ?.copyWith(color: azul, fontWeight: FontWeight.w700),
            ),
          ],
        ],
      ),
    );
  }
}

/// Avatar circular con iniciales para docentes (mientras no hay foto).
class AvatarDocente extends StatelessWidget {
  const AvatarDocente({super.key, required this.iniciales, this.radio = 24});

  final String iniciales;
  final double radio;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radio,
      backgroundColor: UesBrand.vino.withValues(alpha: 0.12),
      child: Text(
        iniciales,
        style: TextStyle(
          color: UesBrand.vino,
          fontWeight: FontWeight.w700,
          fontSize: radio * 0.7,
        ),
      ),
    );
  }
}

/// Chip de categoría con punto de color.
class ChipCategoria extends StatelessWidget {
  const ChipCategoria({
    super.key,
    required this.etiqueta,
    required this.color,
    this.icono,
    this.seleccionado = false,
    this.onTap,
  });

  final String etiqueta;
  final Color color;
  final IconData? icono;
  final bool seleccionado;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: seleccionado
          ? color.withValues(alpha: 0.16)
          : Theme.of(context).chipTheme.backgroundColor,
      shape: StadiumBorder(
        side: BorderSide(
          color: seleccionado ? color : cs.outlineVariant,
          width: seleccionado ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icono != null)
                Icon(icono, size: 16, color: color)
              else
                Container(
                  width: 9,
                  height: 9,
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                ),
              const SizedBox(width: 6),
              Text(
                etiqueta,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Encabezado de sección con estilo Montserrat.
class EncabezadoSeccion extends StatelessWidget {
  const EncabezadoSeccion(this.texto, {super.key, this.accion});

  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              texto.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          if (accion != null) accion!,
        ],
      ),
    );
  }
}

/// Tarjeta táctil genérica (borde, radio 20, sin sombra).
class TarjetaUes extends StatelessWidget {
  const TarjetaUes({super.key, required this.child, this.onTap, this.padding});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: Theme.of(context).cardTheme.color ?? cs.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cs.outlineVariant),
          ),
          child: Padding(
            padding: padding ?? const EdgeInsets.all(16),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Estado vacío / sin resultados / error.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    this.descripcion,
    this.accion,
  });

  final IconData icono;
  final String titulo;
  final String? descripcion;

  /// Botón opcional (p. ej. "Reintentar" / "Ir al inicio").
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Círculo vino suave: da calidez sin imágenes externas.
            ExcludeSemantics(
              child: Container(
                key: const ValueKey('estado_vacio_circulo'),
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: cs.primary.withValues(alpha: 0.10),
                  shape: BoxShape.circle,
                ),
                child: Icon(icono, size: 40, color: cs.primary),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              titulo,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (descripcion != null) ...[
              const SizedBox(height: 4),
              Text(
                descripcion!,
                textAlign: TextAlign.center,
                style: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
            if (accion != null) ...[
              const SizedBox(height: 20),
              accion!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Un control de la cápsula del mapa (ver [GrupoControlesMapa]).
@immutable
class ControlMapa {
  const ControlMapa({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.activo = false,
    this.cargando = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool activo;
  final bool cargando;
}

/// Controles del mapa agrupados en una sola cápsula vertical (filtro, vista,
/// mi ubicación), en lugar de botones redondos sueltos.
class GrupoControlesMapa extends StatelessWidget {
  const GrupoControlesMapa({super.key, required this.controles});

  final List<ControlMapa> controles;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: cs.surface,
      elevation: 4,
      shadowColor: Colors.black38,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (i, c) in controles.indexed) ...[
            if (i > 0)
              Container(width: 24, height: 1, color: cs.outlineVariant),
            Tooltip(
              message: c.tooltip,
              child: InkWell(
                onTap: c.cargando ? null : c.onTap,
                child: AnimatedContainer(
                  duration: Movimiento.de(context, Movimiento.rapida),
                  width: 48,
                  height: 48,
                  color: c.activo
                      ? cs.primary.withValues(alpha: 0.14)
                      : Colors.transparent,
                  child: AnimatedSwitcher(
                    duration: Movimiento.de(context, Movimiento.rapida),
                    transitionBuilder: TransicionesUes.fadeThrough,
                    child: c.cargando
                        ? const Padding(
                            key: ValueKey('cargando'),
                            padding: EdgeInsets.all(14),
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : Icon(c.icon,
                            key: ValueKey(c.icon),
                            size: 22,
                            color: c.activo ? cs.primary : cs.onSurfaceVariant),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Handle de arrastre para hojas inferiores.
class HandleHoja extends StatelessWidget {
  const HandleHoja({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8),
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.outlineVariant,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

/// Ícono de opción dentro de un cuadro redondeado con el color al 10 %
/// (docs/DISENO.md). Decorativo: el texto de al lado lo describe.
class IconoCuadro extends StatelessWidget {
  const IconoCuadro(this.icono, {super.key, this.color, this.tamano = 40});

  final IconData icono;

  /// Por omisión, el vino (`primary`).
  final Color? color;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return ExcludeSemantics(
      child: Container(
        width: tamano,
        height: tamano,
        decoration: BoxDecoration(
          color: c.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icono, color: c, size: tamano * 0.5),
      ),
    );
  }
}

/// Flecha de regreso para pantallas que pueden abrirse por enlace directo:
/// si no hay a dónde volver (`canPop` falso) lleva a Perfil. Devuelve `null`
/// cuando el AppBar ya pone su propia flecha.
Widget? regresoAPerfil(BuildContext context) {
  if (Navigator.of(context).canPop()) return null;
  return IconButton(
    icon: const Icon(Icons.arrow_back),
    tooltip: 'Regresar',
    onPressed: () => GoRouter.maybeOf(context)?.go('/perfil'),
  );
}
