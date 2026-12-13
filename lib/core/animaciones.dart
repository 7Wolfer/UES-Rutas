import 'package:flutter/material.dart';

import 'movimiento.dart';

/// Aparición suave de un elemento de lista: se desvanece y sube 8 px, con un
/// pequeño retraso según su posición (`indice`) para que la lista "se
/// acomode" de arriba abajo. Solo se escalonan los primeros 8; el resto
/// entra junto con el octavo. Con "reducir movimiento" aparece de inmediato.
class AparicionEscalonada extends StatelessWidget {
  const AparicionEscalonada({
    super.key,
    required this.indice,
    required this.child,
  });

  final int indice;
  final Widget child;

  static const _paso = 35; // ms entre elementos
  static const _base = 220; // ms de cada aparición
  static const _maxEscalonados = 8;

  @override
  Widget build(BuildContext context) {
    if (Movimiento.reducido(context)) return child;
    final retraso = indice.clamp(0, _maxEscalonados) * _paso;
    final total = _base + retraso;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(retraso / total, 1, curve: Movimiento.entrada),
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 8 * (1 - t)),
          child: child,
        ),
      ),
    );
  }
}

/// Fundido corto al cambiar de pestaña. Las pestañas viven en un
/// `IndexedStack` (conservan su estado), así que en lugar de cruzar dos
/// pantallas se hace aparecer la nueva desde casi transparente.
class TransicionPestanas extends StatefulWidget {
  const TransicionPestanas({
    super.key,
    required this.indice,
    required this.child,
  });

  final int indice;
  final Widget child;

  @override
  State<TransicionPestanas> createState() => _TransicionPestanasState();
}

class _TransicionPestanasState extends State<TransicionPestanas>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Movimiento.rapida,
    value: 1,
  );
  late final Animation<double> _opacidad = Tween<double>(begin: 0.4, end: 1)
      .animate(CurvedAnimation(parent: _c, curve: Movimiento.entrada));
  late final Animation<Offset> _desliz = Tween<Offset>(
    begin: const Offset(0, 0.012),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _c, curve: Movimiento.entrada));

  @override
  void didUpdateWidget(TransicionPestanas old) {
    super.didUpdateWidget(old);
    if (old.indice != widget.indice && !Movimiento.reducido(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacidad,
      child: SlideTransition(position: _desliz, child: widget.child),
    );
  }
}

/// Insignia numérica que "late" una vez cuando el número sube (llega un
/// aviso nuevo). Con "reducir movimiento" solo cambia el número.
class InsigniaLatido extends StatefulWidget {
  const InsigniaLatido({super.key, required this.cuenta, required this.child});

  final int cuenta;
  final Widget child;

  @override
  State<InsigniaLatido> createState() => _InsigniaLatidoState();
}

class _InsigniaLatidoState extends State<InsigniaLatido>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: Movimiento.media);
  late final Animation<double> _escala = TweenSequence<double>([
    TweenSequenceItem(tween: Tween(begin: 1, end: 1.25), weight: 40),
    TweenSequenceItem(tween: Tween(begin: 1.25, end: 1), weight: 60),
  ]).animate(CurvedAnimation(parent: _c, curve: Movimiento.estandar));

  @override
  void didUpdateWidget(InsigniaLatido old) {
    super.didUpdateWidget(old);
    if (widget.cuenta > old.cuenta && !Movimiento.reducido(context)) {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _escala, child: widget.child);
}
