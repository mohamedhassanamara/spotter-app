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

/// Follows [value]: the first time it is simply there (or comes from [from], for a celebration that counts up), and every change after
/// that moves from what is on screen right now to the new value. A change nobody can see (a hidden tab, a covered page) is held
/// back and plays when the screen is visible again. Under Reduce Motion it is always the value.
class FollowValue extends StatefulWidget {
  const FollowValue({super.key, required this.value, required this.builder, this.from, this.duration = Motion.slow});
  final double value;
  final double? from;
  final Duration duration;
  final Widget Function(BuildContext context, double value) builder;

  @override
  State<FollowValue> createState() => _FollowValueState();
}

class _FollowValueState extends State<FollowValue> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration, value: 1);
  late double _a = widget.from ?? widget.value, _b = _a;

  double get _shown => _a + (_b - _a) * Motion.enter.transform(_c.value);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(FollowValue old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final visible = TickerMode.valuesOf(context).enabled;
    if (reduceMotion(context)) {
      _a = _b = widget.value;
      _c.value = 1;
    } else if (_b != widget.value && visible) {
      _a = _shown;
      _b = widget.value;
      _c.duration = widget.duration;
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (context, _) => widget.builder(context, _shown));
}

/// A gain in two steps, for [t] 0..1: first `ahead` runs to the end (drawn faintly: what was won), then `fill` catches up with it.
({double ahead, double fill}) gainPhases(double t) => (
      ahead: Curves.easeOutCubic.transform((t / 0.45).clamp(0.0, 1.0)),
      fill: Curves.easeInOutCubic.transform(((t - 0.4) / 0.6).clamp(0.0, 1.0)),
    );

/// Reveals once how a value moved [from] → [to]: it stands at the old value, the difference shows faintly (`ghost`), then `fill` takes it.
/// A loss is the same backwards: `fill` drops first and the ghost of what was lost drains after it. Under Reduce Motion: the new value.
class GainReveal extends StatefulWidget {
  const GainReveal({super.key, required this.from, required this.to, required this.builder, this.delay = Duration.zero, this.duration = const Duration(milliseconds: 900)});
  final double from, to;

  /// How long the old value stands (at least until the card it is on has faded in).
  final Duration delay, duration;
  final Widget Function(BuildContext context, double fill, double ghost) builder;

  @override
  State<GainReveal> createState() => _GainRevealState();
}

class _GainRevealState extends State<GainReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.delay + widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.value = 1;
    } else if (!_started) {
      _c.forward();
    }
    _started = true;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final wait = widget.delay.inMilliseconds / _c.duration!.inMilliseconds;
          final p = gainPhases(((_c.value - wait) / (1 - wait)).clamp(0.0, 1.0));
          final a = widget.from + (widget.to - widget.from) * p.ahead, b = widget.from + (widget.to - widget.from) * p.fill;
          return widget.builder(context, math.min(a, b), math.max(a, b));
        },
      );
}

/// A number that counts from its old value to the new one. With [from] it also counts when it first appears (a result being revealed).
/// Tabular digits, so the width does not jitter. Under Reduce Motion it just shows the value.
class CountUpText extends StatelessWidget {
  const CountUpText(
    this.value, {
    super.key,
    this.from,
    this.style,
    this.decimals = 0,
    this.prefix = '',
    this.suffix = '',
    this.duration = Motion.slow,
    this.format,
    this.textAlign,
  });

  final num value;
  final double? from;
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
    return FollowValue(
      value: value.toDouble(),
      from: from,
      duration: duration,
      builder: (_, v) => Text('$prefix${fmt(decimals == 0 && format == null ? v.roundToDouble() : v)}$suffix', style: s, textAlign: textAlign),
    );
  }
}

/// The fill of a progress bar or ring: at its value when it first appears, then moving from the old value to the new one (never from
/// zero again).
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
    return animate ? FollowValue(value: v, duration: duration, builder: builder) : builder(context, v);
  }
}
