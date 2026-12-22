import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/motion.dart';
import '../../../core/ui/entrance.dart';
import '../domain/engine_rank.dart';

/// Colour of each Engine tier.
Color engineColor(EngineTier t) => switch (t) {
      EngineTier.spark => const Color(0xFFFFE9A8),
      EngineTier.ember => const Color(0xFFFF6B3D),
      EngineTier.flame => const Color(0xFFFF9A2E),
      EngineTier.blaze => const Color(0xFFFFC53D),
      EngineTier.inferno => const Color(0xFFD42A2A),
      EngineTier.nova => const Color(0xFF9FD8FF),
      EngineTier.supernova => const Color(0xFFD2B8FF),
    };

double _rand(int seed) {
  final x = math.sin(seed * 12.9898 + 78.233) * 43758.5453;
  return x - x.floorToDouble();
}

/// A tier's look, as numbers for `shaders/orb.frag`: the ball's size against the picture, its crown of flames, its plasma and its four tones.
class _OrbLook {
  const _OrbLook(this.size, {this.crown = 0, this.rise = 0, this.grain = 1.6, this.swirl = 0, this.cracks = 0, this.rays = 0, this.heat = 0, required this.tones});
  final double size, crown, rise, grain, swirl, cracks, rays, heat;
  final List<Color> tones;

  static _OrbLook of(EngineTier t) => switch (t) {
        EngineTier.spark => const _OrbLook(0.42, crown: 0.34, grain: 1.1, heat: 0.3, tones: [Color(0xFFFFB84D), Color(0xFFFFD978), Color(0xFFFFF0C2), Color(0xFFFFFFFF)]),
        EngineTier.ember => const _OrbLook(0.86, crown: 0.05, grain: 2.3, cracks: 1, tones: [Color(0xFF7A1D0D), Color(0xFFC23A16), Color(0xFFFF7A33), Color(0xFFFFD08A)]),
        EngineTier.flame => const _OrbLook(0.74, crown: 0.95, rise: 1, grain: 1.5, tones: [Color(0xFFE5481A), Color(0xFFFF8A1F), Color(0xFFFFC24A), Color(0xFFFFF3CF)]),
        EngineTier.blaze => const _OrbLook(0.88, crown: 0.92, rise: 1, grain: 1.7, heat: 0.08, tones: [Color(0xFFFF6A1A), Color(0xFFFFA82B), Color(0xFFFFDC5E), Color(0xFFFFFBE6)]),
        EngineTier.inferno => const _OrbLook(1.12, crown: 0.42, grain: 1.5, swirl: 1, tones: [Color(0xFF6E0C14), Color(0xFFD42A2A), Color(0xFFFF6A2A), Color(0xFFFFC27A)]),
        EngineTier.nova => const _OrbLook(0.8, crown: 0.1, grain: 1.4, rays: 1.5, heat: 0.16, tones: [Color(0xFF4E9BE8), Color(0xFF9FD8FF), Color(0xFFDDF2FF), Color(0xFFFFFFFF)]),
        EngineTier.supernova => const _OrbLook(0.9, crown: 0.5, grain: 1.6, rays: 0.95, heat: 0.12, tones: [Color(0xFF7A45E8), Color(0xFFB08CFF), Color(0xFFE6D6FF), Color(0xFFFFFFFF)]),
      };
}

/// The living orb of the Engine: one look per tier ([_OrbLook], drawn by a shader), [level] orbit rings with a moon on each, and a heat
/// gauge around it. [t] is time in units of 4 s and only grows; a calm static picture is just a fixed [t].
class EngineOrbPainter extends CustomPainter {
  EngineOrbPainter({required this.shader, required this.tier, required this.level, required this.heat, required this.t, this.scale = 1, this.glow = 1, this.gauge = true, this.rings = 1, super.repaint});

  /// Null for the first few milliseconds of the app: only the gauge and the rings then.
  final ui.FragmentShader? shader;
  final EngineTier tier;

  /// 1–3, or null for Supernova.
  final int? level;

  /// 0–100: the heat gauge fill.
  final double heat;
  final double Function() t;

  /// Size and brightness of the ball (the rank-up collapses and lights it), and how far the rings have opened.
  final double scale, glow, rings;
  final bool gauge;

  static ui.FragmentProgram? _program;
  static Future<ui.FragmentProgram>? _loading;
  static Future<void> preload() async => _program ??= await (_loading ??= ui.FragmentProgram.fromAsset('shaders/orb.frag'));
  static ui.FragmentShader? newShader() => _program?.fragmentShader();

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final c = Offset(size.width / 2, size.height / 2);
    final look = _OrbLook.of(tier);
    final color = engineColor(tier);
    final r = s * 0.2 * scale;
    final time = t();
    const tau = 2 * math.pi;

    // Heat gauge: track + fill, from the top, clockwise.
    if (gauge) {
      final rect = Rect.fromCircle(center: c, radius: s * 0.45);
      canvas.drawArc(rect, 0, tau, false, Paint()..style = PaintingStyle.stroke..strokeWidth = s * 0.025..color = Colors.white.withValues(alpha: 0.10));
      canvas.drawArc(
        rect,
        -math.pi / 2,
        tau * (heat / 100).clamp(0.0, 1.0),
        false,
        Paint()..style = PaintingStyle.stroke..strokeWidth = s * 0.025..strokeCap = StrokeCap.round..color = color,
      );
    }

    // The far half of the orbits passes behind the ball, the near half in front of it.
    if (rings > 0) _orbits(canvas, c, s, color, time, front: false);

    final sh = shader;
    if (sh != null && scale > 0) {
      // Room for the tallest flames, the rays and the glow.
      final side = s * 1.24;
      var i = 0;
      void f(double v) => sh.setFloat(i++, v);
      f(side);
      f(side);
      f(time * 4);
      f(math.max(r * look.size, 0.5));
      f(glow);
      f(look.crown);
      f(look.rise);
      f(look.grain);
      f(look.swirl);
      f(look.cracks);
      f(look.rays);
      f(look.heat + (glow - 1) * 0.5);
      for (final k in look.tones) {
        f(k.r);
        f(k.g);
        f(k.b);
      }
      canvas.save();
      canvas.translate(c.dx - side / 2, c.dy - side / 2);
      canvas.drawRect(Offset.zero & Size.square(side), Paint()..shader = sh);
      canvas.restore();
    }

    // Sparks that leave the smallest and the largest.
    if (tier == EngineTier.spark || tier == EngineTier.supernova) {
      final n = tier == EngineTier.spark ? 14 : 22;
      for (var i = 0; i < n; i++) {
        final turns = time * (0.7 + 0.6 * _rand(i + 90)) + _rand(i);
        final life = turns - turns.floorToDouble();
        // Each time round it leaves in another direction.
        final ang = _rand(i + 40 + turns.floor() * 17) * tau, dist = r * (0.45 + life * 2.1);
        canvas.drawCircle(c + Offset(math.cos(ang), math.sin(ang)) * dist, r * 0.05 * (1 - life) + 0.4, Paint()..color = Color.lerp(Colors.white, color, life)!.withValues(alpha: (1 - life) * 0.9 * glow.clamp(0.0, 1.0)));
      }
    }

    if (rings > 0) _orbits(canvas, c, s, color, time, front: true);
  }

  /// One tilted ring per level, each with its moon.
  void _orbits(Canvas canvas, Offset c, double s, Color color, double time, {required bool front}) {
    for (var i = 0; i < (level ?? 0); i++) {
      final rx = s * (0.31 + i * 0.042) * rings, ry = rx * 0.34;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(-0.35 + i * 0.35);
      final box = Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2);
      canvas.drawArc(box, front ? 0 : math.pi, math.pi, false, Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = color.withValues(alpha: (front ? 0.55 : 0.22) * rings.clamp(0.0, 1.0)));
      final a = time * 2 * math.pi * (0.32 - i * 0.07) + i * 2.1;
      if ((math.sin(a) >= 0) == front) {
        canvas.drawCircle(Offset(math.cos(a) * rx, math.sin(a) * ry), s * 0.011, Paint()..color = Color.lerp(color, Colors.white, 0.6)!.withValues(alpha: front ? 1 : 0.45));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(EngineOrbPainter old) =>
      old.shader != shader || old.tier != tier || old.level != level || old.heat != heat || old.scale != scale || old.glow != glow || old.rings != rings || old.gauge != gauge;
}

/// The Engine orb. Animated unless Reduce Motion is on: then a calm, static picture. The gauge follows the heat.
class EngineOrb extends StatefulWidget {
  const EngineOrb({super.key, required this.rank, this.size = 220, this.gauge = true, this.animate = true});
  final EngineRank rank;
  final double size;
  final bool gauge;
  final bool animate;

  @override
  State<EngineOrb> createState() => _EngineOrbState();
}

class _EngineOrbState extends State<EngineOrb> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((now) => _t.value = _from + now.inMicroseconds / 4e6);
  final _t = ValueNotifier(0.25);
  double _from = 0.25;
  ui.FragmentShader? _shader = EngineOrbPainter.newShader();

  @override
  void initState() {
    super.initState();
    if (_shader == null) {
      EngineOrbPainter.preload().then((_) {
        if (mounted) setState(() => _shader = EngineOrbPainter.newShader());
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(EngineOrb old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    final moves = widget.animate && !reduceMotion(context);
    if (moves && !_ticker.isActive) {
      _from = _t.value;
      _ticker.start();
    } else if (!moves && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox.square(
          dimension: widget.size,
          child: FollowValue(
            value: widget.rank.heat,
            builder: (_, heat) => CustomPaint(
              painter: EngineOrbPainter(shader: _shader, tier: widget.rank.tier, level: widget.rank.level, heat: heat, t: () => _t.value, gauge: widget.gauge, repaint: _t),
            ),
          ),
        ),
      );
}

/// Small version for cards (no gauge).
class EngineOrbPlaceholder extends StatelessWidget {
  const EngineOrbPlaceholder({super.key, required this.rank, this.size = 72});
  final EngineRank rank;
  final double size;

  @override
  Widget build(BuildContext context) => EngineOrb(rank: rank, size: size, gauge: false);
}
