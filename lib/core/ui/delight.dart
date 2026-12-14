import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../motion.dart';
import '../theme/app_theme.dart';

/// The small one-shot animations behind the app's moments: things that pop in, open, burst and shine. All of them play once and
/// stop (nothing here loops), and under Reduce Motion each one is simply its end state.

/// Content that opens and closes: the height animates ([Motion.medium]) while the content fades. Closed, the child is not in the
/// tree; while it closes it is still the same child (it keeps its state and its keys), clipped to the shrinking height.
class SExpand extends StatefulWidget {
  const SExpand({super.key, required this.open, required this.child, this.alignment = Alignment.topCenter});
  final bool open;
  final Widget child;
  final Alignment alignment;

  @override
  State<SExpand> createState() => _SExpandState();
}

class _SExpandState extends State<SExpand> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.medium, value: widget.open ? 1 : 0)
    ..addStatusListener((s) {
      // Fully closed: the child leaves the tree.
      if (s == AnimationStatus.dismissed && mounted) setState(() {});
    });

  @override
  void didUpdateWidget(SExpand old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    if (reduceMotion(context)) {
      _c.value = widget.open ? 1 : 0;
    } else if (widget.open) {
      _c.forward();
    } else {
      _c.reverse();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.open && _c.isDismissed) return const SizedBox(width: double.infinity);
    final size = CurvedAnimation(parent: _c, curve: Motion.standard);
    return SizeTransition(
      sizeFactor: size,
      alignment: widget.alignment,
      child: FadeTransition(opacity: CurvedAnimation(parent: _c, curve: const Interval(0.3, 1, curve: Curves.easeOut)), child: widget.child),
    );
  }
}

/// A chevron that turns half a circle when [open] changes (expand / collapse).
class TurnChevron extends StatelessWidget {
  const TurnChevron({super.key, required this.open, this.color, this.size = 24});
  final bool open;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => AnimatedRotation(
        turns: open ? 0.5 : 0,
        duration: motion(context, Motion.medium),
        curve: Motion.standard,
        child: Icon(Icons.expand_more_rounded, color: color, size: size),
      );
}

/// Pops its child in once, when it first appears: from [from] to full size on the soft spring, fading in. [delay] holds it back.
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.from = 0.6, this.delay = Duration.zero, this.duration = Motion.slow});
  final Widget child;
  final double from;
  final Duration delay, duration;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    final total = delay + duration;
    final start = delay.inMicroseconds / total.inMicroseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, v, child) {
        final t = ((v - start) / (1 - start)).clamp(0.0, 1.0);
        return Opacity(
          opacity: Curves.easeOut.transform((t * 3).clamp(0.0, 1.0)),
          child: Transform.scale(scale: from + (1 - from) * Motion.springSoft.transform(t), child: child),
        );
      },
      child: child,
    );
  }
}

/// Fades its child in once (and lifts it [dy] pixels into place), after [delay]. For things that appear late on a screen,
/// like a Continue button at the end of a show: the space is the child's from the start, so nothing jumps.
class FadeUp extends StatelessWidget {
  const FadeUp({super.key, required this.child, this.delay = Duration.zero, this.dy = 10, this.duration = Motion.medium});
  final Widget child;
  final Duration delay, duration;
  final double dy;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return child;
    final total = delay + duration;
    final start = delay.inMicroseconds / total.inMicroseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, v, child) {
        final t = Motion.enter.transform(((v - start) / (1 - start)).clamp(0.0, 1.0));
        return Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * dy), child: child));
      },
      child: child,
    );
  }
}

/// A burst behind (or over) its child: a ring that expands and fades, and a handful of sparks thrown outward that fall a little.
/// It plays once each time [trigger] changes to a new non-null value (and on first build when [playOnBuild]). Painted outside
/// the child's bounds, never hit-tested, and nothing at all under Reduce Motion.
class Burst extends StatefulWidget {
  const Burst({super.key, required this.child, this.trigger, this.playOnBuild = false, this._color, this.radius = 44, this.sparks = 10, this.delay = Duration.zero});
  final Widget child;

  /// Change it to play again.
  final Object? trigger;
  final bool playOnBuild;
  final Color? _color;
  Color get color => _color ?? AppColors.primary;

  /// How far the ring and the sparks travel from the child's center.
  final double radius;
  final int sparks;
  final Duration delay;

  @override
  State<Burst> createState() => _BurstState();
}

class _BurstState extends State<Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.emphasized + widget.delay);
  int _seed = 0;

  @override
  void initState() {
    super.initState();
    if (widget.playOnBuild) WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  void didUpdateWidget(Burst old) {
    super.didUpdateWidget(old);
    if (widget.trigger != null && widget.trigger != old.trigger) _play();
  }

  void _play() {
    if (!mounted || reduceMotion(context)) return;
    _seed++;
    _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.delay.inMicroseconds / _c.duration!.inMicroseconds;
    return CustomPaint(
      foregroundPainter: _BurstPainter(
        animation: _c,
        start: start,
        color: widget.color,
        radius: widget.radius,
        sparks: widget.sparks,
        seed: _seed,
        style: ActiveTheme.pack.celebration,
      ),
      child: widget.child,
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.animation, required this.start, required this.color, required this.radius, required this.sparks, required this.seed, required this.style})
      : super(repaint: animation);
  final Animation<double> animation;
  final double start, radius;
  final Color color;
  final int sparks, seed;

  /// The theme's celebration: sparks (original), confetti, embers or coins, in its colors.
  final CelebrationStyle style;

  Color _pieceColor(math.Random rnd) =>
      style.colors.isEmpty ? Color.lerp(color, AppColors.textPrimary, rnd.nextDouble() * 0.5)! : style.colors[rnd.nextInt(style.colors.length)];

  @override
  void paint(Canvas canvas, Size size) {
    final v = animation.value;
    if (v <= start || v >= 1) return;
    final t = (v - start) / (1 - start);
    final c = size.center(Offset.zero);
    final out = Curves.easeOutCubic.transform(t);
    final fade = 1 - Curves.easeIn.transform(t);
    final base = math.min(size.width, size.height) / 2;
    canvas.drawCircle(
      c,
      base + (radius - base) * out,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1 + 3 * fade
        ..color = color.withValues(alpha: 0.7 * fade),
    );
    final rnd = math.Random(seed * 7919 + 13);
    final spark = Paint()..strokeCap = StrokeCap.round;
    final n = style.effect == CelebrationEffect.sparks ? sparks : sparks + 4;
    for (var i = 0; i < n; i++) {
      final a = (i + rnd.nextDouble() * 0.6) * 2 * math.pi / n;
      final reach = radius * (0.75 + rnd.nextDouble() * 0.6);
      final d = base * 0.6 + (reach - base * 0.6) * out;
      final pieceColor = _pieceColor(rnd).withValues(alpha: fade);
      switch (style.effect) {
        case CelebrationEffect.sparks:
          // Thrown outward, then a little gravity.
          final p = c + Offset(math.cos(a), math.sin(a)) * d + Offset(0, 10 * t * t);
          final len = (3 + rnd.nextDouble() * 4) * fade;
          spark
            ..strokeWidth = 2.2 * fade + 0.4
            ..color = pieceColor;
          canvas.drawLine(p, p + Offset(math.cos(a), math.sin(a)) * len, spark);
        case CelebrationEffect.confetti:
          // Paper squares that tumble as they fall.
          final p = c + Offset(math.cos(a), math.sin(a)) * d + Offset(0, 22 * t * t);
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.rotate(a + t * 6 * (rnd.nextBool() ? 1 : -1));
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 5, height: 3), Paint()..color = pieceColor);
          canvas.restore();
        case CelebrationEffect.embers:
          // Glowing dots that drift up instead of falling.
          final p = c + Offset(math.cos(a) * d * 0.8, math.sin(a) * d * 0.5 - 26 * t);
          canvas.drawCircle(p, 2.4 * fade + 0.6, Paint()..color = pieceColor);
          canvas.drawCircle(p, 5 * fade + 1, Paint()..color = pieceColor.withValues(alpha: 0.25 * fade));
        case CelebrationEffect.coins:
          // Coins spinning out (an ellipse that narrows and widens) with a highlight.
          final p = c + Offset(math.cos(a), math.sin(a)) * d + Offset(0, 16 * t * t);
          final w = 7 * (0.3 + 0.7 * math.cos(t * 10 + i).abs());
          canvas.drawOval(Rect.fromCenter(center: p, width: w, height: 7), Paint()..color = pieceColor);
          canvas.drawOval(Rect.fromCenter(center: p - const Offset(0.8, 0.8), width: w * 0.45, height: 2.4), Paint()..color = AppColors.textPrimary.withValues(alpha: 0.6 * fade));
      }
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.seed != seed || old.color != color || old.style != style;
}

/// One pass of light sweeping across its child (a card that deserves a second look: a personal record, a new badge). Plays once on
/// first build, after [delay], and again whenever [trigger] changes.
class Shine extends StatefulWidget {
  const Shine({super.key, required this.child, this.delay = Duration.zero, this.trigger, this.playOnBuild = true, this.radius = Radii.card, this.strength = 0.16});
  final Widget child;

  /// False: only a [trigger] change plays it.
  final bool playOnBuild;
  final Duration delay;
  final Object? trigger;

  /// Corner radius of the child (the light is clipped to it).
  final double radius;
  final double strength;

  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> with SingleTickerProviderStateMixin {
  static const _sweep = Duration(milliseconds: 900);
  late final AnimationController _c = AnimationController(vsync: this, duration: _sweep + widget.delay);

  @override
  void initState() {
    super.initState();
    if (widget.playOnBuild) WidgetsBinding.instance.addPostFrameCallback((_) => _play());
  }

  @override
  void didUpdateWidget(Shine old) {
    super.didUpdateWidget(old);
    if (widget.trigger != null && widget.trigger != old.trigger) _play();
  }

  void _play() {
    if (mounted && !reduceMotion(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final start = widget.delay.inMicroseconds / _c.duration!.inMicroseconds;
    return CustomPaint(
      foregroundPainter: _ShinePainter(animation: _c, start: start, radius: widget.radius, strength: widget.strength),
      child: widget.child,
    );
  }
}

class _ShinePainter extends CustomPainter {
  _ShinePainter({required this.animation, required this.start, required this.radius, required this.strength}) : super(repaint: animation);
  final Animation<double> animation;
  final double start, radius, strength;

  @override
  void paint(Canvas canvas, Size size) {
    final v = animation.value;
    if (v <= start || v >= 1) return;
    final t = Curves.easeInOut.transform((v - start) / (1 - start));
    final band = size.width * 0.45;
    final x = -band + (size.width + band * 2) * t;
    final rect = Offset.zero & size;
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.textPrimary.withValues(alpha: 0), AppColors.textPrimary.withValues(alpha: strength), AppColors.textPrimary.withValues(alpha: 0)],
        ).createShader(Rect.fromLTWH(x - band / 2, 0, band, size.height)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ShinePainter old) => false;
}

/// A line that draws itself from left to right when it first appears (sparklines, small trends): [builder] gets 0 → 1.
class DrawIn extends StatelessWidget {
  const DrawIn({super.key, required this.builder, this.duration = Motion.emphasized, this.delay = Duration.zero});
  final Widget Function(BuildContext context, double progress) builder;
  final Duration duration, delay;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context)) return builder(context, 1);
    final total = delay + duration;
    final start = delay.inMicroseconds / total.inMicroseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      builder: (context, v, _) => builder(context, Motion.standard.transform(((v - start) / (1 - start)).clamp(0.0, 1.0))),
    );
  }
}

/// A quick bump of its child whenever [trigger] changes (a number that just changed, a label that just turned): up to [scale]
/// and back on the spring. Nothing on first build.
class Bump extends StatefulWidget {
  const Bump({super.key, required this.trigger, required this.child, this.scale = 1.14});
  final Object? trigger;
  final Widget child;
  final double scale;

  @override
  State<Bump> createState() => _BumpState();
}

class _BumpState extends State<Bump> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: Motion.springDuration, value: 1);

  @override
  void didUpdateWidget(Bump old) {
    super.didUpdateWidget(old);
    if (widget.trigger != old.trigger && !reduceMotion(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        // Starts enlarged and springs back to rest.
        builder: (context, child) => Transform.scale(scale: 1 + (widget.scale - 1) * (1 - Motion.spring.transform(_c.value)), child: child),
        child: widget.child,
      );
}
