import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme/app_theme.dart';
import 'entrance.dart';

/// Slim, rounded progress bar. Mint by default (the tier color for rank). It moves from its old value (and color) to the new one.
class SProgressBar extends StatelessWidget {
  const SProgressBar({
    super.key,
    required this.value,
    this.ghost,
    this._color,
    this.gradient,
    this.height = 6,
    this._track,
    this.semanticLabel,
    this.animate = true,
  });

  final double value;

  /// Drawn faintly from [value] up to here: progress just won that the fill has yet to take. The caller animates it.
  final double? ghost;

  /// How faint the ghost is.
  static const ghostOpacity = 0.35;
  final Color? _color;
  Color get color => _color ?? AppColors.primary;

  /// False when the caller already animates [value] every frame.
  final bool animate;

  /// Replaces [color] with a two-color fill (rank bars).
  final (Color, Color)? gradient;
  final double height;
  final Color? _track;
  Color get track => _track ?? AppColors.surfaceTop;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final g = gradient;
    // The active theme's bar style: rounded (original), glowing, segmented in tens, or square-ended.
    final style = ActiveTheme.pack.bar;
    final r = BorderRadius.circular(style == BarStyle.square ? 1.5 : height);
    final fill = AnimatedContainer(
      duration: motion(context, Motion.medium),
      decoration: BoxDecoration(
        color: g == null ? color : null,
        gradient: g == null ? null : LinearGradient(colors: [g.$1, g.$2]),
        borderRadius: r,
        boxShadow: style == BarStyle.glow ? [BoxShadow(color: (g?.$1 ?? color).withValues(alpha: 0.65), blurRadius: height * 1.6)] : null,
      ),
    );
    final bar = SizedBox(
      height: height,
      child: AnimatedFill(
        value: value,
        animate: animate,
        builder: (_, v) => Stack(children: [
          Positioned.fill(child: DecoratedBox(decoration: BoxDecoration(color: track, borderRadius: r))),
          if (ghost case final g?)
            Positioned.fill(
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: math.max(v, g.clamp(0.0, 1.0)),
                child: DecoratedBox(decoration: BoxDecoration(color: (gradient?.$2 ?? color).withValues(alpha: ghostOpacity), borderRadius: r)),
              ),
            ),
          Positioned.fill(child: FractionallySizedBox(alignment: Alignment.centerLeft, widthFactor: v, child: fill)),
          if (style == BarStyle.segmented) Positioned.fill(child: CustomPaint(painter: _NotchPainter(AppColors.surface))),
        ]),
      ),
    );
    return Semantics(
      label: semanticLabel,
      value: '${(value.clamp(0.0, 1.0) * 100).round()}%',
      // A glowing bar lets its light spill past the track; the others are clipped to it.
      child: style == BarStyle.glow ? bar : ClipRRect(borderRadius: r, child: bar),
    );
  }
}

/// Thin gaps every tenth of a segmented bar, in the card's color.
class _NotchPainter extends CustomPainter {
  _NotchPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color;
    for (var i = 1; i < 10; i++) {
      final x = size.width * i / 10;
      canvas.drawRect(Rect.fromLTWH(x - 1, 0, 2, size.height), p);
    }
  }

  @override
  bool shouldRepaint(_NotchPainter old) => old.color != color;
}

/// Circular progress with a centered child; the arc moves from its old value to the new one.
class SRing extends StatelessWidget {
  const SRing({super.key, required this.value, this._color, this.size = 56, this.stroke = 6, this._track, this.child, this.animate = true});
  final double value;
  final Color? _color;
  Color get color => _color ?? AppColors.primary;
  final double size, stroke;
  final Color? _track;
  Color get track => _track ?? AppColors.surfaceTop;
  final Widget? child;

  /// False when the caller already animates [value] every frame (a ticking timer).
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: AnimatedFill(
        value: value,
        animate: animate,
        builder: (_, v) => CustomPaint(painter: _RingPainter(v, color, track, stroke), child: Center(child: child)),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.track, this.stroke);
  final double value, stroke;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, p..color = track);
    if (value > 0) canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * value, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.value != value || o.color != color || o.track != track || o.stroke != stroke;
}
