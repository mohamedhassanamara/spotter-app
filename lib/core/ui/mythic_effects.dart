import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../theme/active_theme.dart';
import '../theme/theme_pack.dart';
import '../motion.dart';

/// Draws the active theme's mythic effect over the whole app (touches pass through). Nothing for any other theme.
class MythicAmbience extends StatelessWidget {
  const MythicAmbience({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemePack>(
        valueListenable: ActiveTheme.notifier,
        child: child,
        builder: (context, pack, child) {
          if (pack.effect == MythicEffect.none) return child!;
          return Stack(fit: StackFit.expand, children: [
            child!,
            Positioned.fill(child: IgnorePointer(child: MythicEffectLayer(effect: pack.effect, colors: pack.colors))),
          ]);
        },
      );
}

/// A mythic effect, sized to its parent. [contained]: drawn small inside a swatch (fewer, smaller particles, a tighter edge).
class MythicEffectLayer extends StatefulWidget {
  const MythicEffectLayer({super.key, required this.effect, required this.colors, this.contained = false});
  final MythicEffect effect;
  final ThemeColors colors;
  final bool contained;

  @override
  State<MythicEffectLayer> createState() => _MythicEffectLayerState();
}

class _MythicEffectLayerState extends State<MythicEffectLayer> with SingleTickerProviderStateMixin {
  /// Seconds since the effect started; a still moment under Reduce Motion.
  final _time = ValueNotifier<double>(2.4);
  late final Ticker _ticker = createTicker(_onTick);
  Duration _last = Duration.zero;

  void _onTick(Duration elapsed) {
    // About 30 frames a second: smooth enough for drifting light, half the work.
    if (elapsed - _last < const Duration(milliseconds: 32)) return;
    _last = elapsed;
    _time.value = 2.4 + elapsed.inMicroseconds / 1e6;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = reduceMotion(context);
    if (still && _ticker.isActive) {
      _ticker.stop();
    } else if (!still && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: CustomPaint(
          painter: switch (widget.effect) {
            MythicEffect.eclipse => _EclipsePainter(_time, widget.colors, widget.contained),
            MythicEffect.celestial => _CelestialPainter(_time, widget.colors, widget.contained),
            MythicEffect.none => null,
          },
          size: Size.infinite,
        ),
      );
}

/// One drifting particle's fixed traits.
class _Seed {
  _Seed(math.Random r)
      : x = r.nextDouble(),
        y = r.nextDouble(),
        speed = 0.35 + r.nextDouble() * 0.65,
        phase = r.nextDouble() * math.pi * 2,
        size = r.nextDouble(),
        hue = r.nextInt(3);
  final double x, y, speed, phase, size;
  final int hue;
}

List<_Seed> _seeds(int n, int seed) {
  final r = math.Random(seed);
  return [for (var i = 0; i < n; i++) _Seed(r)];
}

final _ember = _seeds(26, 11);
final _stars = _seeds(54, 7);

/// The point at [p] (0..1) along the edge of [rect], clockwise from the top-left.
Offset _onEdge(Rect rect, double p) {
  final w = rect.width, h = rect.height, per = 2 * (w + h);
  var d = (p % 1) * per;
  if (d < w) return Offset(rect.left + d, rect.top);
  d -= w;
  if (d < h) return Offset(rect.right, rect.top + d);
  d -= h;
  if (d < w) return Offset(rect.right - d, rect.bottom);
  d -= w;
  return Offset(rect.left, rect.bottom - d);
}

/// A four-pointed glint: two thin crossed rays and a soft core.
void _glint(Canvas canvas, Offset c, double len, Color color, double alpha) {
  final ray = Paint()
    ..blendMode = BlendMode.plus
    ..strokeCap = StrokeCap.round;
  for (final (dx, dy) in const [(1.0, 0.0), (0.0, 1.0)]) {
    ray
      ..shader = LinearGradient(colors: [color.withValues(alpha: 0), color.withValues(alpha: alpha), color.withValues(alpha: 0)])
          .createShader(Rect.fromCenter(center: c, width: dx * len * 2 + 1, height: dy * len * 2 + 1))
      ..strokeWidth = math.max(1, len * 0.08);
    canvas.drawLine(c - Offset(dx * len, dy * len), c + Offset(dx * len, dy * len), ray);
  }
  canvas.drawCircle(
    c,
    len * 0.35,
    Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(colors: [color.withValues(alpha: alpha), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: len * 0.35)),
  );
}

/// Eclipse: a corona of light turning around the screen's edge, a diamond-ring flare running along it, embers rising.
class _EclipsePainter extends CustomPainter {
  _EclipsePainter(this.time, this.c, this.contained) : super(repaint: time);
  final ValueNotifier<double> time;
  final ThemeColors c;
  final bool contained;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    final scale = contained ? 0.4 : 1.0;
    final edge = (Offset.zero & size).deflate(contained ? 1 : 1.5);
    final rr = RRect.fromRectAndRadius(edge, Radius.circular(contained ? 14 : 46));
    Shader sweepAt(double k) => SweepGradient(
          colors: [
            c.primary.withValues(alpha: 0),
            c.primary.withValues(alpha: 0.9 * k),
            c.xp.withValues(alpha: k),
            c.danger.withValues(alpha: 0.85 * k),
            c.primary.withValues(alpha: 0),
            c.hold.withValues(alpha: 0.5 * k),
            c.primary.withValues(alpha: 0),
          ],
          transform: GradientRotation(t * 0.35),
        ).createShader(edge);
    final sweep = sweepAt(1);
    // The corona: a soft glow kept close to the edge (at 45 %, so it frames the screen without washing it out), then a bright
    // thin rim.
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = sweepAt(0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9 * scale + 3
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * scale + 1.5)
        ..blendMode = BlendMode.plus,
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = sweep
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * scale + 0.8
        ..blendMode = BlendMode.plus,
    );

    // The diamond ring: a flare travelling the rim, pulsing.
    final flare = _onEdge(edge, t * 0.045);
    _glint(canvas, flare, (22 + 6 * math.sin(t * 3)) * scale, c.xp, 0.8);
    _glint(canvas, _onEdge(edge, t * 0.045 + 0.5), 11 * scale, c.primary, 0.5);

    // Embers rising from the bottom, swaying, fading as they climb.
    final n = contained ? 10 : _ember.length;
    for (var i = 0; i < n; i++) {
      final e = _ember[i];
      final travel = size.height + 40;
      final y = size.height + 20 - ((t * 38 * e.speed * (contained ? 0.5 : 1) + e.y * travel) % travel);
      final x = e.x * size.width + math.sin(t * 0.7 + e.phase) * 16 * scale;
      final life = (y / size.height).clamp(0.0, 1.0);
      final twinkle = 0.5 + 0.5 * math.sin(t * 2.2 * e.speed + e.phase);
      final color = [c.xp, c.primary, c.danger][e.hue];
      final r = (1.2 + e.size * 2.2) * (contained ? 0.6 : 1);
      canvas.drawCircle(
        Offset(x, y),
        r * 3,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [color.withValues(alpha: 0.55 * life * (0.4 + 0.6 * twinkle)), color.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: Offset(x, y), radius: r * 3)),
      );
    }
  }

  @override
  bool shouldRepaint(_EclipsePainter old) => old.c != c || old.contained != contained;
}

/// Celestial: gold light pouring from above in slow rays, a twinkling starfield with glints, shooting stars, a gold edge breathing.
class _CelestialPainter extends CustomPainter {
  _CelestialPainter(this.time, this.c, this.contained) : super(repaint: time);
  final ValueNotifier<double> time;
  final ThemeColors c;
  final bool contained;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = time.value;
    final w = size.width, h = size.height;
    final scale = contained ? 0.4 : 1.0;
    final gold = c.xp;
    final add = Paint()..blendMode = BlendMode.plus;

    // The aura and the rays from above.
    final top = Offset(w * 0.5, -h * 0.04);
    final aura = 0.16 + 0.05 * math.sin(t * 0.8);
    canvas.drawCircle(top, w * 0.95, add..shader = RadialGradient(colors: [gold.withValues(alpha: aura), gold.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: top, radius: w * 0.95)));
    for (var i = 0; i < 6; i++) {
      final a = math.pi / 2 + (i - 2.5) * 0.2 + math.sin(t * 0.25 + i * 1.7) * 0.05;
      final len = h * (0.55 + 0.1 * (i % 3));
      final spread = 0.035 + 0.01 * (i % 2);
      final ray = Path()
        ..moveTo(top.dx, top.dy)
        ..lineTo(top.dx + math.cos(a - spread) * len, top.dy + math.sin(a - spread) * len)
        ..lineTo(top.dx + math.cos(a + spread) * len, top.dy + math.sin(a + spread) * len)
        ..close();
      final alpha = 0.06 + 0.04 * math.sin(t * 0.9 + i);
      canvas.drawPath(
        ray,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [gold.withValues(alpha: alpha), gold.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: top, radius: len)),
      );
    }

    // The stars: most a soft point, the brightest with a glint.
    final n = contained ? 16 : _stars.length;
    for (var i = 0; i < n; i++) {
      final s = _stars[i];
      final p = Offset(s.x * w, s.y * h);
      final tw = math.pow(0.5 + 0.5 * math.sin(t * (0.8 + s.speed * 1.6) + s.phase), 2).toDouble();
      final color = [c.textPrimary, gold, c.hold][s.hue];
      if (s.size > 0.82) {
        _glint(canvas, p, (7 + 9 * tw) * scale + 2, color, 0.35 + 0.6 * tw);
      } else {
        final r = (0.7 + s.size * 1.5) * (contained ? 0.7 : 1);
        canvas.drawCircle(p, r * 2.4, Paint()
          ..blendMode = BlendMode.plus
          ..shader = RadialGradient(colors: [color.withValues(alpha: 0.15 + 0.5 * tw), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: p, radius: r * 2.4)));
      }
    }

    // A shooting star every few seconds, from the upper right down to the left.
    const every = 5.5, flight = 1.1;
    final k = (t / every).floor();
    final ph = (t - k * every) / flight;
    if (ph < 1) {
      final r = math.Random(k * 31 + 5);
      final start = Offset(w * (0.45 + 0.5 * r.nextDouble()), h * (0.05 + 0.3 * r.nextDouble()));
      final dir = Offset(-0.85, 0.5);
      final travel = (contained ? 70 : 260) * Curves.easeOut.transform(ph);
      final head = start + dir * travel;
      final tail = head - dir * ((contained ? 30 : 110) * (1 - ph * 0.5));
      final fade = ph < 0.8 ? 1.0 : (1 - ph) / 0.2;
      canvas.drawLine(
        tail,
        head,
        Paint()
          ..blendMode = BlendMode.plus
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.2 * scale + 0.6
          ..shader = LinearGradient(colors: [c.textPrimary.withValues(alpha: 0), c.textPrimary.withValues(alpha: 0.9 * fade)]).createShader(Rect.fromPoints(tail, head)),
      );
      _glint(canvas, head, 10 * scale + 2, gold, 0.9 * fade);
    }

    // The gold edge, breathing.
    final edge = (Offset.zero & size).deflate(contained ? 1 : 1.5);
    canvas.drawRRect(
      RRect.fromRectAndRadius(edge, Radius.circular(contained ? 14 : 46)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * scale + 2
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10 * scale + 2)
        ..blendMode = BlendMode.plus
        ..color = gold.withValues(alpha: 0.22 + 0.12 * math.sin(t * 1.1)),
    );
  }

  @override
  bool shouldRepaint(_CelestialPainter old) => old.c != c || old.contained != contained;
}
