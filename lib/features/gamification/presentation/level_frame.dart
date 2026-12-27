import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/motion.dart';
import '../../../core/theme/level_border_palette.dart';
import '../../../core/ui/ui.dart';
import '../domain/level_borders.dart';

/// The level border around [child] (the level ring): [LevelBorder.forLevel]. [size] is the whole frame, ornaments included; the child
/// sits in the middle at [childSize]. Animated borders (shimmer, flames, rainbow, orbiting sparks) loop unless [animate] is off or the
/// system asks for less motion.
class LevelFrame extends StatefulWidget {
  const LevelFrame({super.key, required this.level, required this.size, required this.child, this.childSize, this.animate = true, this.border});
  final int level;
  final double size;
  final double? childSize;
  final Widget child;
  final bool animate;

  /// Draws this border instead of the level's own (the gallery).
  final LevelBorder? border;

  @override
  State<LevelFrame> createState() => _LevelFrameState();
}

class _LevelFrameState extends State<LevelFrame> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 4));

  LevelBorder get _border => widget.border ?? LevelBorder.forLevel(widget.level);

  void _sync() {
    final run = widget.animate && _border.ornaments.animated && !reduceMotion(context);
    if (run && !_c.isAnimating) {
      _c.repeat();
    } else if (!run && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(LevelFrame old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = _border;
    final inner = widget.childSize ?? widget.size * 0.66;
    return Semantics(
      label: '${b.name} level border',
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) => CustomPaint(
            key: ValueKey('level-border-${b.name.toLowerCase()}'),
            painter: LevelBorderPainter(b, t: _c.value, behind: true, inner: inner / widget.size),
            foregroundPainter: LevelBorderPainter(b, t: _c.value, behind: false, inner: inner / widget.size),
            child: child,
          ),
          child: Center(child: SizedBox.square(dimension: inner, child: widget.child)),
        ),
      ),
    );
  }
}

/// Draws a [LevelBorder] in a square: [behind] the child (wings, flames, spikes) or over it (the bands, gems, crest, crown, sparks).
/// [inner] is the child's diameter as a fraction of the square; the band sits just outside it. [t] (0..1, looping) drives animation.
/// The level number on a plain disc, for the middle of a [LevelFrame] (no progress ring: it would fight the border).
class LevelBadge extends StatelessWidget {
  const LevelBadge({super.key, required this.level, required this.size, this.label = false});
  final int level;
  final double size;

  /// Shows "LVL" above the number (big badges).
  final bool label;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(center: const Alignment(-0.3, -0.4), radius: 0.9, colors: [t.raised, t.card]),
      ),
      alignment: Alignment.center,
      // Large text shrinks back to the disc.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (label) Text('LVL', style: t.label.copyWith(fontSize: size * 0.12, color: t.textSecondary)),
        Text('$level', style: (label ? AppType.displayL : t.number).copyWith(height: 1, fontSize: size * (label ? 0.4 : 0.36))),
      ]),
      ),
    );
  }
}

class LevelBorderPainter extends CustomPainter {
  LevelBorderPainter(this.border, {required this.t, required this.behind, this.inner = 0.66});
  final LevelBorder border;
  final double t;
  final bool behind;
  final double inner;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final c = size.center(Offset.zero);
    final o = border.ornaments;
    final col = border.colors;
    final bandW = s * (0.035 + 0.012 * o.rings);
    final r = s * inner / 2 + bandW / 2 - s * 0.005;

    if (behind) {
      if (o.flames) _flames(canvas, c, r, s, col);
      if (o.wings) _wings(canvas, c, r, s, col);
      if (o.spikes > 0) _spikes(canvas, c, r + bandW / 2, s, o.spikes, col);
      return;
    }

    // The band: a metallic sweep (or the rainbow), with inner and outer edges.
    final rect = Rect.fromCircle(center: c, radius: r);
    final rotation = o.prism ? t * 2 * math.pi : 0.0;
    final shader = o.prism
        ? SweepGradient(colors: LevelBorderPalette.prism, transform: GradientRotation(rotation)).createShader(rect)
        : SweepGradient(colors: [col.main, col.light, col.main, col.dark, col.main], stops: const [0, 0.2, 0.45, 0.75, 1], transform: const GradientRotation(-math.pi / 3)).createShader(rect);
    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = bandW
      ..shader = shader);
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, s * 0.008)
      ..color = col.dark;
    canvas.drawCircle(c, r - bandW / 2, edge);
    canvas.drawCircle(c, r + bandW / 2, edge);
    if (o.rings >= 2) {
      canvas.drawCircle(c, r, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, s * 0.006)
        ..color = col.light.withValues(alpha: 0.7));
    }
    if (o.rings >= 3) {
      canvas.drawCircle(c, r + bandW / 2 + s * 0.018, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1, s * 0.012)
        ..color = col.main.withValues(alpha: 0.85));
    }

    if (o.shimmer) {
      final a = t * 2 * math.pi - math.pi / 2;
      canvas.drawArc(rect, a, 0.6, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = bandW * 0.7
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          startAngle: a,
          endAngle: a + 0.6,
          colors: [col.light.withValues(alpha: 0), col.light, col.light.withValues(alpha: 0)],
        ).createShader(rect));
    }

    if (o.rivets > 0) {
      for (var i = 0; i < o.rivets; i++) {
        final a = -math.pi / 2 + (i + 0.5) * 2 * math.pi / o.rivets;
        final p = c + Offset(math.cos(a), math.sin(a)) * r;
        canvas.drawCircle(p, bandW * 0.28, Paint()..color = col.dark);
        canvas.drawCircle(p - Offset(bandW * 0.06, bandW * 0.06), bandW * 0.16, Paint()..color = col.light);
      }
    }
    if (o.laurel) _laurel(canvas, c, r + bandW / 2, s, col);
    if (o.gems > 0) _gems(canvas, c, r, bandW, o.gems, col);
    if (o.crown) {
      _crown(canvas, c, r + bandW / 2, s, col);
    } else if (o.crest) {
      _crest(canvas, c, r + bandW / 2, s, col);
    }
    if (o.orbit > 0) _orbit(canvas, c, r + bandW + s * 0.04, s, o.orbit, col);
  }

  void _gems(Canvas canvas, Offset c, double r, double bandW, int n, ({Color main, Color light, Color dark, Color accent}) col) {
    // Gems spread over the lower half (and the top when there are many).
    for (var i = 0; i < n; i++) {
      final a = math.pi / 2 + (i - (n - 1) / 2) * (2 * math.pi / math.max(n, 6));
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      final g = bandW * 0.55;
      final path = Path()
        ..moveTo(p.dx, p.dy - g)
        ..lineTo(p.dx + g * 0.75, p.dy)
        ..lineTo(p.dx, p.dy + g)
        ..lineTo(p.dx - g * 0.75, p.dy)
        ..close();
      canvas.drawPath(path, Paint()..color = col.accent);
      canvas.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, g * 0.18)
        ..color = col.dark);
      canvas.drawCircle(p - Offset(g * 0.2, g * 0.3), g * 0.18, Paint()..color = col.light.withValues(alpha: 0.9));
    }
  }

  void _crest(Canvas canvas, Offset c, double r, double s, ({Color main, Color light, Color dark, Color accent}) col) {
    final top = c.dy - r;
    final w = s * 0.11, h = s * 0.08;
    final path = Path()
      ..moveTo(c.dx - w, top + h * 0.2)
      ..lineTo(c.dx, top - h)
      ..lineTo(c.dx + w, top + h * 0.2)
      ..lineTo(c.dx, top - h * 0.25)
      ..close();
    canvas.drawPath(path, Paint()..color = col.main);
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, s * 0.008)
      ..color = col.dark);
  }

  void _crown(Canvas canvas, Offset c, double r, double s, ({Color main, Color light, Color dark, Color accent}) col) {
    final base = c.dy - r + s * 0.01;
    final w = s * 0.13, h = s * 0.11;
    final path = Path()
      ..moveTo(c.dx - w, base)
      ..lineTo(c.dx - w * 1.05, base - h * 0.75)
      ..lineTo(c.dx - w * 0.5, base - h * 0.35)
      ..lineTo(c.dx, base - h)
      ..lineTo(c.dx + w * 0.5, base - h * 0.35)
      ..lineTo(c.dx + w * 1.05, base - h * 0.75)
      ..lineTo(c.dx + w, base)
      ..close();
    canvas.drawPath(path, Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [col.light, col.main, col.dark])
          .createShader(Rect.fromLTRB(c.dx - w, base - h, c.dx + w, base)));
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, s * 0.008)
      ..color = col.dark);
    for (final p in [Offset(c.dx, base - h), Offset(c.dx - w * 1.05, base - h * 0.75), Offset(c.dx + w * 1.05, base - h * 0.75)]) {
      canvas.drawCircle(p, s * 0.016, Paint()..color = col.accent);
    }
  }

  void _laurel(Canvas canvas, Offset c, double r, double s, ({Color main, Color light, Color dark, Color accent}) col) {
    final leaf = Paint()..color = col.main;
    final vein = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.6, s * 0.005)
      ..color = col.dark;
    for (final side in [-1.0, 1.0]) {
      for (var i = 0; i < 5; i++) {
        final a = math.pi / 2 + side * (0.45 + i * 0.27);
        final p = c + Offset(math.cos(a), math.sin(a)) * (r + s * 0.03);
        canvas.save();
        canvas.translate(p.dx, p.dy);
        canvas.rotate(a + side * 0.9);
        final rect = Rect.fromCenter(center: Offset.zero, width: s * 0.075, height: s * 0.032);
        canvas.drawOval(rect, leaf);
        canvas.drawLine(rect.centerLeft, rect.centerRight, vein);
        canvas.restore();
      }
    }
  }

  void _wings(Canvas canvas, Offset c, double r, double s, ({Color main, Color light, Color dark, Color accent}) col) {
    for (final side in [-1.0, 1.0]) {
      for (var f = 0; f < 3; f++) {
        final len = s * (0.17 - f * 0.035);
        final y = c.dy - s * 0.06 + f * s * 0.06;
        final x0 = c.dx + side * (r - s * 0.02);
        final path = Path()
          ..moveTo(x0, y - s * 0.03)
          ..quadraticBezierTo(x0 + side * len * 0.6, y - s * 0.09, x0 + side * len, y - s * 0.05 + f * s * 0.01)
          ..quadraticBezierTo(x0 + side * len * 0.55, y + s * 0.012, x0, y + s * 0.03)
          ..close();
        canvas.drawPath(path, Paint()..color = Color.lerp(col.light, col.main, f / 2)!);
        canvas.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.8, s * 0.006)
          ..color = col.dark);
      }
    }
  }

  void _spikes(Canvas canvas, Offset c, double r, double s, int n, ({Color main, Color light, Color dark, Color accent}) col) {
    for (var i = 0; i < n; i++) {
      final a = -math.pi / 2 + (i + 0.5) * 2 * math.pi / n;
      final dir = Offset(math.cos(a), math.sin(a));
      final perp = Offset(-dir.dy, dir.dx);
      final base = c + dir * (r - s * 0.01);
      final tip = c + dir * (r + s * (i.isEven ? 0.075 : 0.05));
      final path = Path()
        ..moveTo((base + perp * s * 0.025).dx, (base + perp * s * 0.025).dy)
        ..lineTo(tip.dx, tip.dy)
        ..lineTo((base - perp * s * 0.025).dx, (base - perp * s * 0.025).dy)
        ..close();
      canvas.drawPath(path, Paint()
        ..shader = LinearGradient(colors: [col.light, col.main]).createShader(Rect.fromPoints(base, tip)));
    }
  }

  void _flames(Canvas canvas, Offset c, double r, double s, ({Color main, Color light, Color dark, Color accent}) col) {
    const n = 14;
    for (var i = 0; i < n; i++) {
      // Flames along the bottom and sides, flickering on their own beat.
      final a = math.pi / 2 + (i - (n - 1) / 2) * 0.33;
      final dir = Offset(math.cos(a), math.sin(a));
      final flick = 0.75 + 0.25 * math.sin((t * 2 * math.pi * 3) + i * 1.7);
      final up = Offset(dir.dx * 0.35, -1);
      final base = c + dir * r;
      final h = s * 0.16 * flick * (0.6 + 0.4 * (1 - (a - math.pi / 2).abs() / 2.4).clamp(0.0, 1.0));
      final tip = base + up * h;
      final w = s * 0.045;
      final path = Path()
        ..moveTo(base.dx - w, base.dy)
        ..quadraticBezierTo(base.dx - w * 0.6, base.dy - h * 0.6, tip.dx, tip.dy)
        ..quadraticBezierTo(base.dx + w * 0.6, base.dy - h * 0.6, base.dx + w, base.dy)
        ..close();
      canvas.drawPath(path, Paint()
        ..shader = LinearGradient(begin: Alignment.bottomCenter, end: Alignment.topCenter, colors: [col.main, col.accent.withValues(alpha: 0.85), col.light.withValues(alpha: 0)])
            .createShader(Rect.fromPoints(tip, base + Offset(w, 0))));
    }
  }

  void _orbit(Canvas canvas, Offset c, double r, double s, int n, ({Color main, Color light, Color dark, Color accent}) col) {
    for (var i = 0; i < n; i++) {
      final a = t * 2 * math.pi + i * 2 * math.pi / n;
      final p = c + Offset(math.cos(a), math.sin(a)) * r;
      final glow = s * 0.022;
      canvas.drawCircle(p, glow * 1.8, Paint()..color = col.accent.withValues(alpha: 0.25));
      final star = Path();
      for (var k = 0; k < 8; k++) {
        final rr = k.isEven ? glow : glow * 0.4;
        final ang = k * math.pi / 4 + a;
        final q = p + Offset(math.cos(ang), math.sin(ang)) * rr;
        k == 0 ? star.moveTo(q.dx, q.dy) : star.lineTo(q.dx, q.dy);
      }
      star.close();
      canvas.drawPath(star, Paint()..color = col.light);
    }
  }

  @override
  bool shouldRepaint(LevelBorderPainter old) => old.t != t || old.border != border || old.behind != behind || old.inner != inner;
}
