import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../haptics.dart';
import '../motion.dart';
import '../theme/app_theme.dart';

/// Fable idea "Pick it up": something precious (a rank badge) can be picked up and turned in the light. Press and hold: it lifts
/// (a haptic), then it leans toward the finger in 3D while a highlight slides over it; let go and it springs back flat.
/// With [immediate] a plain drag does it (for screens that do not scroll). It never changes what a tap or a scroll does, and under
/// Reduce Motion it does nothing.
class Tilt extends StatefulWidget {
  const Tilt({super.key, required this.child, this.immediate = false, this.maxAngle = 0.38, this.lift = 1.08});
  final Widget child;

  /// True: a drag tilts at once (no long press). Only where nothing scrolls under it.
  final bool immediate;

  /// The lean at the edge of the child, in radians.
  final double maxAngle;

  /// How much it grows while held.
  final double lift;

  @override
  State<Tilt> createState() => _TiltState();
}

class _TiltState extends State<Tilt> with TickerProviderStateMixin {
  /// The lean, -1..1 on each axis (x: toward the right edge, y: toward the bottom edge).
  late final AnimationController _x = AnimationController.unbounded(vsync: this);
  late final AnimationController _y = AnimationController.unbounded(vsync: this);
  late final AnimationController _held = AnimationController(vsync: this, duration: Motion.fast);

  @override
  void initState() {
    super.initState();
    // Created now, not on first use: a controller must never be born in dispose().
    _x.value = 0;
    _y.value = 0;
    _held.value = 0;
  }

  void _grab(Offset local) {
    Haptics.tap();
    _held.forward();
    _lean(local);
  }

  void _lean(Offset local) {
    final size = context.size;
    if (size == null || size.isEmpty) return;
    _x.value = ((local.dx / size.width) * 2 - 1).clamp(-1.4, 1.4);
    _y.value = ((local.dy / size.height) * 2 - 1).clamp(-1.4, 1.4);
  }

  void _release() {
    _held.reverse();
    for (final c in [_x, _y]) {
      c.animateWith(SpringSimulation(Motion.springSoftDescription, c.value, 0, 0, tolerance: const Tolerance(distance: 0.002, velocity: 0.02)));
    }
  }

  @override
  void dispose() {
    _x.dispose();
    _y.dispose();
    _held.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return widget.child;
    final tilted = AnimatedBuilder(
      animation: Listenable.merge([_x, _y, _held]),
      builder: (context, child) {
        final x = _x.value, y = _y.value;
        final h = Motion.enter.transform(_held.value);
        final m = Matrix4.identity()
          ..setEntry(3, 2, 0.0016) // perspective
          ..rotateX(-y * widget.maxAngle)
          ..rotateY(x * widget.maxAngle)
          ..scaleByDouble(1 + (widget.lift - 1) * h, 1 + (widget.lift - 1) * h, 1, 1);
        return Transform(
          transform: m,
          alignment: Alignment.center,
          // The light stays where it is: as the object leans, the highlight slides to the side that faces it.
          child: ShaderMask(
            blendMode: BlendMode.srcATop,
            shaderCallback: (rect) => RadialGradient(
              center: Alignment(-x * 0.9, -y * 0.9),
              radius: 0.75,
              colors: [AppColors.textPrimary.withValues(alpha: 0.34 * h), AppColors.textPrimary.withValues(alpha: 0)],
            ).createShader(rect),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
    return widget.immediate
        ? GestureDetector(
            onPanStart: (d) => _grab(d.localPosition),
            onPanUpdate: (d) => _lean(d.localPosition),
            onPanEnd: (_) => _release(),
            onPanCancel: _release,
            child: tilted,
          )
        : GestureDetector(
            onLongPressStart: (d) => _grab(d.localPosition),
            onLongPressMoveUpdate: (d) => _lean(d.localPosition),
            onLongPressEnd: (_) => _release(),
            onLongPressCancel: _release,
            child: tilted,
          );
  }
}
