import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'entrance.dart';

/// Slim, rounded progress bar. Mint by default (the tier color for rank). Fills from 0 when it first appears.
class SProgressBar extends StatelessWidget {
  const SProgressBar({
    super.key,
    required this.value,
    this.color = AppColors.primary,
    this.gradient,
    this.height = 6,
    this.track = AppColors.surfaceTop,
    this.semanticLabel,
    this.animate = true,
  });

  final double value;
  final Color color;

  /// False when the caller already animates [value] every frame.
  final bool animate;

  /// Replaces [color] with a two-color fill (rank bars).
  final (Color, Color)? gradient;
  final double height;
  final Color track;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final g = gradient;
    return Semantics(
      label: semanticLabel,
      value: '${(value.clamp(0.0, 1.0) * 100).round()}%',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: SizedBox(
          height: height,
          child: AnimatedFill(
            value: value,
            animate: animate,
            builder: (_, v) => Stack(children: [
              Positioned.fill(child: ColoredBox(color: track)),
              Positioned.fill(
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: g == null ? color : null,
                      gradient: g == null ? null : LinearGradient(colors: [g.$1, g.$2]),
                      borderRadius: BorderRadius.circular(height),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Circular progress with a centered child; the arc grows from 0 when it first appears.
class SRing extends StatelessWidget {
  const SRing({super.key, required this.value, this.color = AppColors.primary, this.size = 56, this.stroke = 6, this.track = AppColors.surfaceTop, this.child, this.animate = true});
  final double value;
  final Color color;
  final double size, stroke;
  final Color track;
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
