import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Minimal trend line.
class SparklinePainter extends CustomPainter {
  SparklinePainter(this.values, {this._color, this.progress = 1});
  final List<double> values;
  final Color? _color;
  Color get color => _color ?? AppColors.primary;

  /// 0 → 1: how much of the line is drawn (left to right); the end dot appears with the last stretch.
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final v = values.where((x) => x > 0).toList();
    if (v.length < 2) {
      if (v.length == 1) {
        canvas.drawCircle(Offset(size.width / 2, size.height / 2), 3, Paint()..color = color);
      }
      return;
    }
    final lo = v.reduce(math.min), hi = v.reduce(math.max);
    final span = (hi - lo) < 1e-6 ? 1.0 : hi - lo;
    // Room on the right for the end dot and its halo.
    final w = size.width - 5;
    final pts = [for (var i = 0; i < v.length; i++) Offset(w * i / (v.length - 1), hi - lo < 1e-6 ? size.height / 2 : size.height - 4 - (size.height - 8) * (v[i] - lo) / span)];
    // A soft curve through the points (control points at mid-x: it never overshoots a value).
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 0; i < pts.length - 1; i++) {
      final mid = (pts[i].dx + pts[i + 1].dx) / 2;
      path.cubicTo(mid, pts[i].dy, mid, pts[i + 1].dy, pts[i + 1].dx, pts[i + 1].dy);
    }
    var drawn = path;
    var headX = w;
    if (progress < 1) {
      final metric = path.computeMetrics().first;
      drawn = metric.extractPath(0, metric.length * progress);
      headX = metric.getTangentForOffset(metric.length * progress)?.position.dx ?? w;
    }
    // The area under the line fades out; the line itself brightens toward today.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, headX, size.height));
    canvas.drawPath(
      Path.from(path)
        ..lineTo(w, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [color.withValues(alpha: 0.22), color.withValues(alpha: 0)]).createShader(Offset.zero & size),
    );
    canvas.restore();
    canvas.drawPath(
      drawn,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(colors: [color.withValues(alpha: 0.45), color]).createShader(Offset.zero & size),
    );
    if (progress > 0.9) {
      final k = ((progress - 0.9) / 0.1).clamp(0.0, 1.0);
      canvas.drawCircle(pts.last, 6 * k, Paint()..color = color.withValues(alpha: 0.22));
      canvas.drawCircle(pts.last, 3 * k, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant SparklinePainter old) => old.values != values || old.color != color || old.progress != progress;
}
