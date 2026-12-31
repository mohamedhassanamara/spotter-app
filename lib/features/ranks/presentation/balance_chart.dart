import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/domain/muscles.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../domain/rank_history.dart';
import '../domain/ranks.dart';

/// The six regions against each other: a hexagon with a ring per tier, the shape of today's ranks and, behind it, the shape of a
/// month ago. The rings start one tier under the weakest region, so that differences can be seen; a region that isn't ranked sits in the middle.
class BalanceChart extends StatelessWidget {
  const BalanceChart({super.key, required this.summary, this.past, this.onRegion});
  final RankSummary summary;
  final RankPoint? past;
  final ValueChanged<BodyRegion>? onRegion;

  /// Clockwise from the top, neighbours on the body next to each other.
  static const order = [BodyRegion.shoulders, BodyRegion.chest, BodyRegion.core, BodyRegion.legs, BodyRegion.back, BodyRegion.arms];

  /// The tiers the rings run between: from one under the weakest region up to the one above the strongest.
  static (int, int) range(Iterable<double> values) {
    if (values.isEmpty) return (0, 3);
    final from = math.max(0, (values.reduce(math.min) / 3).floor() - 1);
    final to = math.min(Tier.values.length, (values.reduce(math.max) / 3).floor() + 1);
    return (from, math.max(to, from + 2));
  }

  @override
  Widget build(BuildContext context) {
    final now = {for (final r in order) r: summary.regions[r]?.score};
    final before = past == null ? null : {for (final r in order) r: past!.regions[r]};
    final (from, to) = range([for (final s in now.values) ?s?.value]);
    double part(RankScore? s) => s == null ? 0 : ((s.value / 3 - from) / (to - from)).clamp(0.06, 1.0);
    final small = AppType.caption.copyWith(fontSize: 12, fontFamily: AppType.display, fontWeight: FontWeight.w700);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.15);
    return LayoutBuilder(builder: (context, box) {
      final labelW = scaler.scale(74.0);
      const labelH = 40.0;
      final w = box.maxWidth;
      final radius = math.min((w / 2 - labelW) / math.cos(math.pi / 6) - 10, 104.0);
      final h = radius * 2 + labelH * 2 + 8;
      final c = Offset(w / 2, h / 2);
      Offset at(int i, double r) => c + Offset(math.sin(i * math.pi / 3), -math.cos(i * math.pi / 3)) * r;
      return SizedBox(
        height: h,
        child: Stack(children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: DrawIn(
                builder: (_, t) => TweenAnimationBuilder<_Shape>(
                  tween: _ShapeTween(end: _Shape([for (final r in order) part(now[r])])),
                  duration: motion(context, Motion.slow),
                  curve: Motion.standard,
                  builder: (_, shape, _) => CustomPaint(
                    key: const ValueKey('balance-chart'),
                    painter: _BalancePainter(
                      center: c,
                      radius: radius,
                      now: [for (final v in shape.parts) v * t],
                      before: before == null ? null : [for (final r in order) part(before[r])],
                      rings: [for (var i = from + 1; i <= to; i++) ((i - from) / (to - from), tierColor(Tier.values[math.min(i, Tier.values.length - 1)]))],
                      dots: [for (final r in order) now[r] == null ? AppColors.textTertiary : tierColor(now[r]!.tier)],
                      color: summary.overall == null ? AppColors.primary : tierColor(summary.overall!.tier),
                      ghost: AppColors.textSecondary,
                      hole: AppColors.surface,
                    ),
                  ),
                ),
              ),
            ),
          ),
          for (final (i, r) in order.indexed)
            () {
              final p = at(i, radius + 9);
              final side = math.sin(i * math.pi / 3);
              final left = side.abs() < 0.1 ? p.dx - labelW / 2 : (side > 0 ? math.min(p.dx, w - labelW) : math.max(p.dx - labelW, 0.0));
              final top = i == 0 ? p.dy - labelH : (i == 3 ? p.dy : p.dy - labelH / 2);
              final align = side.abs() < 0.1 ? CrossAxisAlignment.center : (side > 0 ? CrossAxisAlignment.start : CrossAxisAlignment.end);
              final s = now[r];
              return Positioned(
                left: left,
                top: top,
                width: labelW,
                height: labelH,
                child: GestureDetector(
                  key: ValueKey('balance-${r.name}'),
                  behavior: HitTestBehavior.opaque,
                  onTap: onRegion == null ? null : () => onRegion!(r),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(textScaler: scaler),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: align, children: [
                      Text(r.label, maxLines: 1, style: AppType.bodyS.copyWith(fontSize: 13, fontWeight: FontWeight.w700)),
                      Text(s?.label ?? 'Unranked', maxLines: 1, style: small.copyWith(color: s == null ? AppColors.textTertiary : tierColor(s.tier))),
                    ]),
                  ),
                ),
              );
            }(),
        ]),
      );
    });
  }
}

class _Shape {
  const _Shape(this.parts);
  final List<double> parts;
}

class _ShapeTween extends Tween<_Shape> {
  _ShapeTween({super.end});
  @override
  _Shape lerp(double t) => _Shape([for (var i = 0; i < end!.parts.length; i++) ui.lerpDouble((begin ?? end!).parts[i], end!.parts[i], t)!]);
}

class _BalancePainter extends CustomPainter {
  _BalancePainter({required this.center, required this.radius, required this.now, required this.before, required this.rings, required this.dots, required this.color, required this.ghost, required this.hole});
  final Offset center;
  final double radius;
  final List<double> now;
  final List<double>? before;

  /// (share of the radius, tier color), inner ring first.
  final List<(double, Color)> rings;
  final List<Color> dots;
  final Color color, ghost, hole;

  Offset _at(int i, double part) => center + Offset(math.sin(i * math.pi / 3), -math.cos(i * math.pi / 3)) * radius * part;

  Path _path(List<double> parts) => Path()..addPolygon([for (var i = 0; i < 6; i++) _at(i, parts[i])], true);

  @override
  void paint(Canvas canvas, Size size) {
    // Outermost first: each tier's ring is filled over the one around it, so the rings read as steps.
    for (final (part, c) in rings.reversed) {
      final ring = _path(List.filled(6, part));
      canvas.drawPath(ring, Paint()..color = Color.alphaBlend(c.withValues(alpha: 0.07), hole));
      canvas.drawPath(ring, Paint()..color = c.withValues(alpha: 0.4)..style = PaintingStyle.stroke..strokeWidth = 1);
    }
    final spoke = Paint()..color = AppColors.outline..strokeWidth = 1;
    for (var i = 0; i < 6; i++) {
      canvas.drawLine(center, _at(i, 1), spoke);
    }
    final b = before;
    if (b != null) {
      final line = Paint()..color = ghost.withValues(alpha: 0.85)..style = PaintingStyle.stroke..strokeWidth = 1.5..strokeCap = StrokeCap.round;
      for (final m in _path(b).computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 8) {
          canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), line);
        }
      }
    }
    final shape = _path(now);
    canvas.drawPath(shape, Paint()..color = color.withValues(alpha: 0.24));
    canvas.drawPath(shape, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 7..strokeJoin = StrokeJoin.round..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)..color = color.withValues(alpha: 0.4));
    canvas.drawPath(shape, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 2.4..strokeJoin = StrokeJoin.round);
    for (var i = 0; i < 6; i++) {
      final p = _at(i, now[i]);
      canvas.drawCircle(p, 6.5, Paint()..color = hole);
      canvas.drawCircle(p, 4.5, Paint()..color = dots[i]);
    }
  }

  @override
  bool shouldRepaint(_BalancePainter old) => true;
}

/// "Now" and "A month ago", for the chart above.
class BalanceLegend extends StatelessWidget {
  const BalanceLegend({super.key, required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = AppType.caption.copyWith(color: AppColors.textSecondary);
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      Container(width: 16, height: 3, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
      const SizedBox(width: 6),
      Text('Now', style: style),
      const SizedBox(width: 18),
      for (var i = 0; i < 3; i++) Container(margin: const EdgeInsets.only(right: 3), width: 4, height: 2, color: AppColors.textSecondary),
      const SizedBox(width: 3),
      Text('A month ago', style: style),
    ]);
  }
}
