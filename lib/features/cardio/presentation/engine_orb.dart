import 'dart:math' as math;

import 'package:flutter/material.dart';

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

/// The living flame orb of the Engine, drawn in code (no assets): one look per tier, [level] orbit rings, a heat gauge around it.
/// [t] (0–1, looping) animates the pulse, the sway, the swirl and the particles; a calm static picture is just a fixed [t].
class EngineOrbPainter extends CustomPainter {
  EngineOrbPainter({required this.tier, required this.level, required this.heat, required this.t, this.scale = 1, this.glow = 1, this.shock = -1, this.gauge = true});
  final EngineTier tier;

  /// 1–3, or null for Supernova.
  final int? level;

  /// 0–100: the heat gauge fill.
  final double heat;
  final double t;

  /// Overall size of the orb (the rank-up collapse and burst), the brightness, and the shockwave progress (0–1; negative = none).
  final double scale;
  final double glow;
  final double shock;
  final bool gauge;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final c = Offset(size.width / 2, size.height / 2);
    final r = s * 0.2 * scale;
    final color = engineColor(tier);
    final tau = 2 * math.pi;

    // Heat gauge: track + fill, from the top, clockwise.
    if (gauge) {
      final gr = s * 0.45;
      final rect = Rect.fromCircle(center: c, radius: gr);
      canvas.drawArc(rect, 0, tau, false, Paint()..style = PaintingStyle.stroke..strokeWidth = s * 0.025..color = Colors.white.withValues(alpha: 0.10));
      canvas.drawArc(
        rect,
        -math.pi / 2,
        tau * (heat / 100).clamp(0.0, 1.0),
        false,
        Paint()..style = PaintingStyle.stroke..strokeWidth = s * 0.025..strokeCap = StrokeCap.round..color = color,
      );
    }

    // Orbit rings: one per level.
    for (var i = 0; i < (level ?? 0); i++) {
      canvas.drawCircle(c, s * (0.29 + i * 0.045), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.4..color = color.withValues(alpha: 0.28 + 0.1 * glow));
    }

    // Halo.
    final pulse = 0.5 + 0.5 * math.sin(t * tau);
    canvas.drawCircle(
      c,
      r * (tier == EngineTier.spark ? 2.6 : 2.2),
      Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.38 * glow), color.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: c, radius: r * 2.4)),
    );

    switch (tier) {
      case EngineTier.spark:
        canvas.drawCircle(c, r * 0.22, Paint()..color = Colors.white.withValues(alpha: glow.clamp(0.0, 1.0)));
        canvas.drawCircle(c, r * 0.4, Paint()..color = color.withValues(alpha: 0.7 * glow)..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.25));
        for (var i = 0; i < 14; i++) {
          final life = (t + _rand(i)) % 1.0;
          final ang = _rand(i + 40) * tau;
          final dist = r * (0.4 + life * 1.9);
          canvas.drawCircle(c + Offset(math.cos(ang), math.sin(ang)) * dist, r * 0.045 * (1 - life) + 0.5, Paint()..color = color.withValues(alpha: (1 - life) * 0.9 * glow));
        }
      case EngineTier.ember:
        final k = 1 + 0.06 * math.sin(t * tau);
        final rr = r * 0.78 * k;
        canvas.drawCircle(c, rr, Paint()..shader = RadialGradient(colors: [const Color(0xFFFFB066), const Color(0xFFFF5A2B), const Color(0xFF8E1F0E)], stops: const [0, 0.55, 1]).createShader(Rect.fromCircle(center: c, radius: rr)));
        final crack = Paint()..style = PaintingStyle.stroke..strokeWidth = rr * 0.06..color = const Color(0xFF3A0B05).withValues(alpha: 0.7);
        for (var i = 0; i < 4; i++) {
          final a = _rand(i + 5) * tau;
          canvas.drawLine(c + Offset(math.cos(a), math.sin(a)) * rr * 0.2, c + Offset(math.cos(a + 0.3), math.sin(a + 0.3)) * rr * 0.85, crack);
        }
        canvas.drawCircle(c, rr * 0.9, Paint()..color = const Color(0xFFFF8A3D).withValues(alpha: 0.22 * pulse)..maskFilter = MaskFilter.blur(BlurStyle.normal, rr * 0.4));
      case EngineTier.flame:
        _flame(canvas, c, r * 1.25, const [Color(0xFFFFD36B), Color(0xFFFF8A1F), Color(0xFFE5481A)], 0);
        _flame(canvas, c + Offset(0, r * 0.18), r * 0.7, const [Color(0xFFFFFFFF), Color(0xFFFFE08A), Color(0xFFFFA83D)], 0);
      case EngineTier.blaze:
        const tongues = [(-0.62, 0.78), (0.6, 0.82), (-0.3, 1.0), (0.32, 1.02), (0.0, 1.35)];
        for (final (i, e) in tongues.indexed) {
          final sway = math.sin(t * tau + i * 1.3) * 0.12;
          _flame(canvas, c + Offset(e.$1 * r * 0.75, r * 0.2), r * e.$2 * 1.15, const [Color(0xFFFFF0A0), Color(0xFFFFB92E), Color(0xFFFF6A1A)], e.$1 * 0.25 + sway);
        }
        _flame(canvas, c + Offset(0, r * 0.3), r * 0.7, const [Color(0xFFFFFFFF), Color(0xFFFFF2A8), Color(0xFFFFC93D)], 0);
      case EngineTier.inferno:
        canvas.drawCircle(c, r * 1.35, Paint()..shader = RadialGradient(colors: [const Color(0xFF14040A), const Color(0xFF6E0C14), const Color(0xFFD42A2A), const Color(0xFFFF6A2A)], stops: const [0, 0.42, 0.8, 1]).createShader(Rect.fromCircle(center: c, radius: r * 1.35)));
        final swirl = Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeWidth = r * 0.1;
        for (var arm = 0; arm < 3; arm++) {
          final path = Path();
          for (var i = 0; i <= 28; i++) {
            final f = i / 28;
            final a = t * tau * 0.7 + arm * tau / 3 + f * 3.2;
            final rad = r * (0.25 + f * 1.05);
            final p = c + Offset(math.cos(a), math.sin(a)) * rad;
            i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(path, swirl..color = Color.lerp(const Color(0xFFFF6A2A), const Color(0xFFD42A2A), arm / 3.0)!.withValues(alpha: 0.75));
        }
        canvas.drawCircle(c, r * 0.36, Paint()..color = const Color(0xFF0B0205));
      case EngineTier.nova:
        final rot = t * tau * 0.25;
        for (var i = 0; i < 12; i++) {
          final a = rot + i * tau / 12;
          final len = r * (i.isEven ? 2.1 : 1.45);
          final w = r * (i.isEven ? 0.09 : 0.06);
          final tip = c + Offset(math.cos(a), math.sin(a)) * len;
          final n = Offset(-math.sin(a), math.cos(a)) * w;
          canvas.drawPath(Path()..moveTo(c.dx + n.dx, c.dy + n.dy)..lineTo(tip.dx, tip.dy)..lineTo(c.dx - n.dx, c.dy - n.dy)..close(), Paint()..color = Colors.white.withValues(alpha: 0.55 * glow)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.2));
        }
        canvas.drawCircle(c, r * 0.8, Paint()..shader = const RadialGradient(colors: [Colors.white, Color(0xFFCDEBFF), Color(0xFF8CC8FF)], stops: [0, 0.5, 1]).createShader(Rect.fromCircle(center: c, radius: r * 0.8)));
      case EngineTier.supernova:
        // The expanding shockwave ring, looping.
        final ring = (t * 1.0) % 1.0;
        canvas.drawCircle(c, r * (0.9 + ring * 2.2), Paint()..style = PaintingStyle.stroke..strokeWidth = r * 0.1 * (1 - ring)..color = const Color(0xFFE6D6FF).withValues(alpha: (1 - ring) * 0.8 * glow));
        for (var i = 0; i < 10; i++) {
          final a = t * tau + i * tau / 10;
          final p = c + Offset(math.cos(a) * r * 1.9, math.sin(a) * r * 1.2);
          canvas.drawCircle(p, r * 0.08, Paint()..color = Colors.white.withValues(alpha: 0.85 * glow));
        }
        canvas.drawCircle(c, r * 0.85, Paint()..shader = const RadialGradient(colors: [Colors.white, Color(0xFFEBDDFF), Color(0xFF9B6BFF)], stops: [0, 0.45, 1]).createShader(Rect.fromCircle(center: c, radius: r * 0.85)));
    }

    // Rank-up shockwave.
    if (shock >= 0) {
      canvas.drawCircle(c, s * 0.08 + shock * s * 0.8, Paint()..style = PaintingStyle.stroke..strokeWidth = s * 0.03 * (1 - shock)..color = Colors.white.withValues(alpha: (1 - shock) * 0.9));
    }
  }

  /// A teardrop flame whose base sits at [base]'s centre line; [height] is its length, [sway] a lean in radians.
  void _flame(Canvas canvas, Offset base, double height, List<Color> colors, double sway) {
    final w = height * 0.42;
    canvas.save();
    canvas.translate(base.dx, base.dy + height * 0.32);
    canvas.rotate(sway);
    final path = Path()
      ..moveTo(0, -height)
      ..cubicTo(w * 0.15, -height * 0.7, w, -height * 0.35, w, -height * 0.05)
      ..cubicTo(w, height * 0.22, w * 0.5, height * 0.3, 0, height * 0.3)
      ..cubicTo(-w * 0.5, height * 0.3, -w, height * 0.22, -w, -height * 0.05)
      ..cubicTo(-w, -height * 0.35, -w * 0.15, -height * 0.7, 0, -height)
      ..close();
    canvas.drawPath(path, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors.reversed.toList()).createShader(Rect.fromLTWH(-w, -height, w * 2, height * 1.3)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(EngineOrbPainter old) =>
      old.t != t || old.tier != tier || old.level != level || old.heat != heat || old.scale != scale || old.glow != glow || old.shock != shock || old.gauge != gauge;
}

/// The Engine orb. Animated unless Reduce Motion is on: then a calm, static picture.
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
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.of(context).disableAnimations || !widget.animate;
    if (still) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          painter: EngineOrbPainter(tier: widget.rank.tier, level: widget.rank.level, heat: widget.rank.heat, t: still ? 0.25 : _c.value, gauge: widget.gauge),
        ),
      ),
    );
  }
}

/// Small version for cards (no gauge).
class EngineOrbPlaceholder extends StatelessWidget {
  const EngineOrbPlaceholder({super.key, required this.rank, this.size = 72});
  final EngineRank rank;
  final double size;

  @override
  Widget build(BuildContext context) => EngineOrb(rank: rank, size: size, gauge: false);
}
