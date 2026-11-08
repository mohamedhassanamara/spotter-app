import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../motion.dart';

/// Staggered entrance: the child fades in and slides up a little, [index] x 40 ms after the first item. It plays once, when the item first
/// appears (a rebuild, or scrolling it away and back, does not replay it). Items from the 11th on appear without animation, so a long list never waits.
/// Under Reduce Motion the child is just there.
class Entrance extends StatefulWidget {
  const Entrance({super.key, this.index = 0, this.dy = 14, required this.child});
  final int index;
  final double dy;
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.index < 10;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (reduceMotion(context) || widget.index >= 10) return widget.child;
    return widget.child
        .animate(delay: Motion.stagger * widget.index)
        .fadeIn(duration: Motion.medium, curve: Motion.enter)
        .move(begin: Offset(0, widget.dy), end: Offset.zero, duration: Motion.medium, curve: Motion.enter);
  }
}

/// A number that counts up to [value] when it first appears and again whenever it changes (from the old value to the new one).
/// Tabular digits, so the width does not jitter. Under Reduce Motion it just shows the value.
class CountUpText extends StatelessWidget {
  const CountUpText(
    this.value, {
    super.key,
    this.style,
    this.decimals = 0,
    this.prefix = '',
    this.suffix = '',
    this.duration = Motion.slow,
    this.format,
    this.textAlign,
  });

  final num value;
  final TextStyle? style;
  final int decimals;
  final String prefix, suffix;
  final Duration duration;

  /// Overrides the default formatting (`value.toStringAsFixed(decimals)`).
  final String Function(double)? format;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style;
    final s = base.merge(style).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    String fmt(double v) => format != null ? format!(v) : v.toStringAsFixed(decimals);
    if (reduceMotion(context)) return Text('$prefix${fmt(value.toDouble())}$suffix', style: s, textAlign: textAlign);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Motion.enter,
      builder: (_, v, _) => Text('$prefix${fmt(decimals == 0 && format == null ? v.roundToDouble() : v)}$suffix', style: s, textAlign: textAlign),
    );
  }
}

/// Fraction fill from 0 on first appearance, and between values afterwards. Used by the progress bar and the ring.
class AnimatedFill extends StatelessWidget {
  const AnimatedFill({super.key, required this.value, required this.builder, this.duration = Motion.slow, this.animate = true});

  /// False when the value is already animated by its owner (a ticking controller): then it is drawn as is.
  final bool animate;
  final double value;
  final Widget Function(BuildContext context, double value) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final v = value.isNaN ? 0.0 : math.min(1.0, math.max(0.0, value));
    if (!animate || reduceMotion(context)) return builder(context, v);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: v),
      duration: duration,
      curve: Motion.enter,
      builder: (ctx, t, _) => builder(ctx, t),
    );
  }
}
