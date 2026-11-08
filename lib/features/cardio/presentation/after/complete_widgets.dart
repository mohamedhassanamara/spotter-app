import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/max_hr.dart';

/// A ring that draws itself, then a checkmark that draws itself inside it. [t] runs 0 → 1.
class CheckRingPainter extends CustomPainter {
  CheckRingPainter(this.t, {this.color = AppColors.primary});
  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 6;
    final ring = Curves.easeOut.transform((t / 0.6).clamp(0.0, 1.0));
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 7..color = color.withValues(alpha: 0.15));
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * ring, false, Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeWidth = 7..color = color);
    final tick = Curves.easeOut.transform(((t - 0.55) / 0.45).clamp(0.0, 1.0));
    if (tick > 0) {
      final path = Path()
        ..moveTo(c.dx - r * 0.38, c.dy + r * 0.02)
        ..lineTo(c.dx - r * 0.1, c.dy + r * 0.3)
        ..lineTo(c.dx + r * 0.42, c.dy - r * 0.28);
      final m = path.computeMetrics().first;
      canvas.drawPath(m.extractPath(0, m.length * tick), Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round..strokeWidth = 9..color = color);
    }
  }

  @override
  bool shouldRepaint(CheckRingPainter old) => old.t != t;
}

/// The time-in-zone ring: fills up to [pct] (0–100) as [t] runs 0 → 1; the percentage counts up in the middle.
class ZoneRingPainter extends CustomPainter {
  ZoneRingPainter(this.t, this.pct, {this.color = AppColors.warning});
  final double t;
  final double pct;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 8;
    canvas.drawCircle(c, r, Paint()..style = PaintingStyle.stroke..strokeWidth = 12..color = AppColors.outline);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      2 * math.pi * (pct / 100).clamp(0.0, 1.0) * Curves.easeOutCubic.transform(t.clamp(0.0, 1.0)),
      false,
      Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeWidth = 12..color = color,
    );
  }

  @override
  bool shouldRepaint(ZoneRingPainter old) => old.t != t || old.pct != pct;
}

/// The heart-rate graph: the target zone shaded behind the line, the line drawn left to right as [t] runs 0 → 1.
class HrGraphPainter extends CustomPainter {
  HrGraphPainter({required this.samples, required this.start, required this.end, required this.zoneLow, required this.zoneHigh, required this.t});
  final List<HrSample> samples;
  final DateTime start;
  final DateTime end;
  final int zoneLow;
  final int zoneHigh;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (samples.isEmpty) return;
    final totalSec = math.max(1, end.difference(start).inSeconds);
    final bpms = [for (final s in samples) s.bpm];
    final lo = math.min(bpms.reduce(math.min), zoneLow.toDouble()) - 8;
    final hi = math.max(bpms.reduce(math.max), zoneHigh.toDouble()) + 8;
    double y(double bpm) => size.height - (bpm - lo) / (hi - lo) * size.height;
    double x(DateTime d) => (d.difference(start).inMilliseconds / 1000 / totalSec).clamp(0.0, 1.0) * size.width;

    // The target zone band.
    canvas.drawRect(Rect.fromLTRB(0, y(zoneHigh.toDouble()), size.width, y(zoneLow.toDouble())), Paint()..color = AppColors.primary.withValues(alpha: 0.16));
    final label = TextPainter(text: TextSpan(text: '$zoneLow–$zoneHigh bpm', style: const TextStyle(color: AppColors.textSecondary, fontSize: 10)), textDirection: TextDirection.ltr)..layout();
    label.paint(canvas, Offset(4, y(zoneHigh.toDouble()) + 2));

    // Downsample to about one point per 4 px so a long session stays smooth and cheap.
    final step = math.max(1, (samples.length / (size.width / 4)).floor());
    final path = Path();
    var first = true;
    for (var i = 0; i < samples.length; i += step) {
      final p = Offset(x(samples[i].at), y(samples[i].bpm));
      first ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      first = false;
    }
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width * Curves.easeInOut.transform(t.clamp(0.0, 1.0)), size.height));
    canvas.drawPath(path, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..strokeJoin = StrokeJoin.round..color = Colors.white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(HrGraphPainter old) => old.t != t || old.samples != samples || old.zoneLow != zoneLow || old.zoneHigh != zoneHigh;
}

/// A number that counts up from 0 as [t] runs 0 → 1.
String countUp(num value, double t, {int decimals = 0}) => (value * Curves.easeOut.transform(t.clamp(0.0, 1.0))).toStringAsFixed(decimals);
