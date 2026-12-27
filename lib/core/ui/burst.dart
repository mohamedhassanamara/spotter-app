import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../motion.dart';
import '../theme/app_theme.dart';
import 'particles.dart';

/// How much a moment is worth. The same three levels everywhere, so a set never looks like a record, and a record never like a new tier.
enum BurstPower {
  /// A set ticked: a ring and a few sparks, gone in half a second.
  subtle(Duration(milliseconds: 480), 0),

  /// A record, a level, a claim, a new division: rays, two waves, a flash.
  medium(Duration(milliseconds: 720), 0.5),

  /// A new tier, full screen.
  big(Duration(milliseconds: 1050), 1);

  const BurstPower(this.duration, this.strength);
  final Duration duration;
  final double strength;
}

/// The impact behind every celebration of the app: when [trigger] changes, a shockwave leaves the child (`shaders/impact.frag`), sparks of
/// the theme's own kind are thrown from its edge and fall, and the bigger ones flash. [onImpact] runs on the very frame it hits: give it
/// the haptic. Nothing ticks once the last spark is gone; under Reduce Motion there is only [onImpact].
class Burst extends StatefulWidget {
  const Burst({
    super.key,
    required this.child,
    this.trigger,
    this.playOnBuild = false,
    this._color,
    this.radius = 44,
    this.sparks = 10,
    this.delay = Duration.zero,
    this.power = BurstPower.subtle,
    this.onImpact,
    this.edge,
  });
  final Widget child;

  /// Where the wave starts, from the center; the child's own edge unless what is hit is smaller than its box.
  final double? edge;

  /// Change it to play again.
  final Object? trigger;
  final bool playOnBuild;
  final Color? _color;
  Color get color => _color ?? AppColors.primary;

  /// How far the wave travels from the child's center.
  final double radius;
  final int sparks;
  final Duration delay;
  final BurstPower power;
  final VoidCallback? onImpact;

  /// Loads the shader ahead of the first burst.
  static Future<void> preload() async => _program ??= await (_loading ??= ui.FragmentProgram.fromAsset('shaders/impact.frag'));
  static Future<ui.FragmentProgram>? _loading;
  /// Every burst is a little different; a picture in a test must not be.
  static int? testSeed;

  static ui.FragmentProgram? _program;

  @override
  State<Burst> createState() => _BurstState();
}

class _BurstState extends State<Burst> with SingleTickerProviderStateMixin {
  Ticker? _ticker;
  ParticlePool? _pool;
  ui.FragmentShader? _shader;
  final _frame = ValueNotifier(0);

  /// Seconds since the impact (negative while [Burst.delay] runs); null when nothing plays.
  double? _t;
  Duration _last = Duration.zero;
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
    if (!mounted) return;
    if (reduceMotion(context)) {
      widget.onImpact?.call();
      return;
    }
    if (_shader == null) {
      Burst.preload().then((_) {
        if (mounted) _shader ??= Burst._program!.fragmentShader();
      });
    }
    _seed++;
    _t = -widget.delay.inMicroseconds / 1e6;
    final ticker = _ticker ??= createTicker(_tick);
    if (!ticker.isActive) {
      _last = Duration.zero;
      ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, 0.05);
    _last = now;
    final before = _t;
    _pool?.step(dt);
    if (before != null) {
      final t = _t = before + dt;
      if (before <= 0 && t > 0) _hit();
      if (t > widget.power.duration.inMicroseconds / 1e6) _t = null;
    }
    if (_t == null && (_pool?.isEmpty ?? true)) _ticker!.stop();
    _frame.value++;
  }

  void _hit() {
    widget.onImpact?.call();
    if (widget.sparks <= 0) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final pool = _pool ??= ParticlePool(capacity: math.max(24, widget.sparks * 2), seed: Burst.testSeed);
    final c = box.size.center(Offset.zero), edge = (widget.edge ?? box.size.shortestSide / 2) * 0.64;
    // Even around the circle, uneven in everything else; each starts at the edge of what was hit.
    final n = widget.sparks, rnd = math.Random(_seed * 7919 + 13);
    for (var i = 0; i < n; i++) {
      final a = (i + rnd.nextDouble() * 0.9) * 2 * math.pi / n;
      pool.emit(_spec(a), c + Offset(math.cos(a), math.sin(a)) * edge);
    }
  }

  ParticleSpec _spec(double a) {
    final style = ActiveTheme.pack.celebration;
    final colors = style.colors.isEmpty ? [widget.color, Color.lerp(widget.color, AppColors.textPrimary, 0.45)!, Color.lerp(widget.color, AppColors.textPrimary, 0.8)!] : style.colors;
    final r = widget.radius, big = widget.power.strength, k = 0.75 + 0.25 * (r / 60).clamp(0.6, 3.0);
    final angle = (a - 0.12, a + 0.12);
    final long = 0.42 + 0.75 * big;
    return switch (style.effect) {
      // Thrown hard, stopped by the air, then falling.
      CelebrationEffect.sparks => ParticleSpec(shape: ParticleShape.streak, colors: colors, size: (9 * k, 19 * k), life: (long * 0.6, long * 1.2), speed: (r * 2.6, r * 6.4), angle: angle, gravity: 160 + 260 * big, drag: 4.4, shrink: 0.75),
      CelebrationEffect.confetti => ParticleSpec(shape: ParticleShape.confetti, colors: colors, size: (4.5 * k, 8 * k), life: (long, long * 1.9), speed: (r * 2.4, r * 6.2), angle: angle, spin: const (4, 11), gravity: 300, drag: 3.6, turbulence: 140, shrink: 0.1),
      CelebrationEffect.embers => ParticleSpec(colors: colors, size: (3 * k, 7 * k), life: (long, long * 1.8), speed: (r * 1.2, r * 4), angle: angle, gravity: -60, drag: 3, turbulence: 220, shrink: 0.8),
      CelebrationEffect.coins => ParticleSpec(shape: ParticleShape.coin, colors: colors, size: (6 * k, 10 * k), life: (long, long * 1.6), speed: (r * 2.4, r * 5.4), angle: angle, spin: const (5, 12), gravity: 420, drag: 2.8, shrink: 0.1),
    };
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _shader?.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _WavePainter(this), foregroundPainter: _SparkPainter(this), child: widget.child);
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.s) : super(repaint: s._frame);
  final _BurstState s;

  @override
  void paint(Canvas canvas, Size size) {
    final t = s._t, shader = s._shader;
    if (t == null || t <= 0 || shader == null) return;
    final w = s.widget, r = w.radius;
    final side = r * 2.7;
    final hot = Color.lerp(w.color, AppColors.textPrimary, 0.7)!;
    var i = 0;
    for (final v in [
      side, side, r, //
      ((w.edge ?? size.shortestSide / 2) / r).clamp(0.05, 0.7), (t / (w.power.duration.inMicroseconds / 1e6)).clamp(0.0, 1.0), s._seed % 97 + 0.5, w.power.strength,
      w.color.r, w.color.g, w.color.b, hot.r, hot.g, hot.b,
    ]) {
      shader.setFloat(i++, v.toDouble());
    }
    canvas.save();
    canvas.translate(size.width / 2 - side / 2, size.height / 2 - side / 2);
    canvas.drawRect(Offset.zero & Size.square(side), Paint()..shader = shader);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WavePainter old) => old.s != s;
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.s) : super(repaint: s._frame);
  final _BurstState s;

  @override
  void paint(Canvas canvas, Size size) {
    final t = s._t, power = s.widget.power;
    // The flash: full on the frame of the impact, gone in 130 ms.
    if (t != null && t > 0 && t < 0.13 && power != BurstPower.subtle) {
      final a = math.pow(1 - t / 0.13, 1.6) * (0.35 + 0.3 * power.strength);
      final c = size.center(Offset.zero), r = s.widget.radius * 0.8;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [AppColors.textPrimary.withValues(alpha: a.toDouble()), s.widget.color.withValues(alpha: a * 0.5), s.widget.color.withValues(alpha: 0)], stops: const [0, 0.45, 1])
              .createShader(Rect.fromCircle(center: c, radius: r)),
      );
    }
    s._pool?.paint(canvas);
  }

  @override
  bool shouldRepaint(_SparkPainter old) => old.s != s;
}

/// Strikes its child onto the screen like a medal: after [delay] it comes down from above in 170 ms, lands on the frame of the [Burst] (and
/// of [onImpact]), and springs from the hit. Several in a row, each with a later [delay], land one after the other. The child has its room
/// from the start. Under Reduce Motion it is simply there.
class Strike extends StatefulWidget {
  const Strike({super.key, required this.child, this.delay = Duration.zero, this._color, this.radius = 44, this.sparks = 12, this.power = BurstPower.subtle, this.onImpact, this.from = 2.1});
  final Widget child;
  final Duration delay;
  final Color? _color;
  final double radius, from;
  final int sparks;
  final BurstPower power;
  final VoidCallback? onImpact;

  static const fall = Duration(milliseconds: 170);

  @override
  State<Strike> createState() => _StrikeState();
}

class _StrikeState extends State<Strike> with SingleTickerProviderStateMixin {
  static const _spring = Duration(milliseconds: 420);
  late final Duration _total = widget.delay + Strike.fall + _spring;
  late final AnimationController _c = AnimationController(vsync: this, duration: _total);
  late final double _starts = widget.delay.inMicroseconds / _total.inMicroseconds, _lands = (widget.delay + Strike.fall).inMicroseconds / _total.inMicroseconds;
  bool _started = false, _landed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotion(context)) {
      _c.value = 1;
      _landed = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onImpact?.call());
      return;
    }
    _c.addListener(() {
      if (!_landed && _c.value >= _lands) setState(() => _landed = true);
    });
    _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Burst(
        trigger: _landed && !_c.isCompleted ? true : null,
        color: widget._color,
        radius: widget.radius,
        sparks: widget.sparks,
        power: widget.power,
        onImpact: widget.onImpact,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) {
            final fall = ((_c.value - _starts) / (_lands - _starts)).clamp(0.0, 1.0);
            final after = ((_c.value - _lands) / (1 - _lands)).clamp(0.0, 1.0);
            final scale = fall < 1 ? widget.from + (0.88 - widget.from) * Curves.easeIn.transform(fall) : 0.88 + 0.12 * Curves.elasticOut.transform(after);
            return Opacity(opacity: Curves.easeOut.transform(math.min(1, fall * 1.6)), child: Transform.scale(scale: scale, child: child));
          },
          child: widget.child,
        ),
      );
}
