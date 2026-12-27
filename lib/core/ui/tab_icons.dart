import 'package:flutter/material.dart';

/// The five tab icons, all from the gym floor: a house with a dumbbell on it, a loaded barbell, a runner on the treadmill, the winged rank
/// emblem and a lifter flexing. Solid shapes on a 24 pt grid; the supporting parts in a softer tone.
enum TabGlyph { house, dumbbell, heartPulse, risingChart, person }

class TabIcon extends StatelessWidget {
  const TabIcon(this.glyph, {super.key, required this.color, this.size = 24});
  final TabGlyph glyph;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox(width: size, height: size, child: CustomPaint(painter: _TabIconPainter(glyph, color))),
      );
}

class _TabIconPainter extends CustomPainter {
  _TabIconPainter(this.glyph, this.color);
  final TabGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    canvas.scale(k);
    final full = Paint()..color = color;
    final soft = Paint()..color = color.withValues(alpha: color.a * 0.55);
    Path poly(List<(double, double)> pts, {bool close = false}) => Path()..addPolygon([for (final (x, y) in pts) Offset(x, y)], close);
    RRect bar(double l, double t, double r, double b, double c) => RRect.fromLTRBR(l, t, r, b, Radius.circular(c));
    Paint line(double w, {bool faint = false, bool clear = false}) => Paint()
      ..color = faint ? soft.color : color
      ..blendMode = clear ? BlendMode.clear : BlendMode.srcOver
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.saveLayer(const Rect.fromLTWH(-1, -1, 26, 26), Paint());
    switch (glyph) {
      case TabGlyph.house:
        final house = poly([(12, 2.6), (22, 11), (19.4, 11), (19.4, 20.8), (4.6, 20.8), (4.6, 11), (2, 11)], close: true);
        canvas.drawPath(house, full);
        canvas.drawPath(house, line(1.8));
        // The dumbbell, cut out of the front.
        canvas.drawLine(const Offset(8, 14.6), const Offset(16, 14.6), line(1.7, clear: true));
        for (final m in const [-1.0, 1.0]) {
          canvas.drawLine(Offset(12 + 3.3 * m, 11.7), Offset(12 + 3.3 * m, 17.5), line(1.9, clear: true));
          canvas.drawLine(Offset(12 + 5.8 * m, 13.2), Offset(12 + 5.8 * m, 16), line(1.5, clear: true));
        }
      case TabGlyph.dumbbell:
        canvas.drawRRect(bar(0, 11, 24, 13, 1), soft);
        for (final m in const [false, true]) {
          canvas.save();
          if (m) {
            canvas.translate(24, 0);
            canvas.scale(-1, 1);
          }
          canvas.drawRRect(bar(6.1, 2.6, 9.3, 21.4, 1.3), full);
          canvas.drawRRect(bar(2.3, 5.8, 5.2, 18.2, 1.2), full);
          canvas.restore();
        }
      case TabGlyph.heartPulse:
        // The treadmill: its deck and the console.
        canvas.drawPath(poly([(2.4, 22.2), (20.4, 22.2), (22, 9.6), (19.4, 9)]), line(1.7, faint: true));
        canvas.drawCircle(const Offset(13.6, 3.5), 2.5, full);
        canvas.drawPath(poly([(11.8, 8.6), (9.9, 13.2)]), line(3.7));
        canvas.drawPath(poly([(12.2, 8.2), (14.4, 11.2), (17.3, 10.6)]), line(1.9));
        canvas.drawPath(poly([(11, 8), (7, 8.3), (5.2, 11.2)]), line(1.9));
        canvas.drawPath(poly([(10.4, 13.6), (14.2, 15.4), (13.2, 19.6)]), line(2.3));
        canvas.drawPath(poly([(9.7, 13.4), (8, 17.2), (3.6, 17.8)]), line(2.3));
      case TabGlyph.risingChart:
        // The crystal, one side in the light, between its wings.
        canvas.drawPath(poly([(12, 1.4), (7.2, 5.8), (8.4, 15.6), (12, 22)], close: true), full);
        canvas.drawPath(poly([(12, 1.4), (16.8, 5.8), (15.6, 15.6), (12, 22)], close: true), soft);
        for (final m in const [-1.0, 1.0]) {
          double x(double d) => 12 + d * m;
          canvas.drawPath(poly([(x(6.1), 7), (x(12), 3.6), (x(11.2), 8.4), (x(5.7), 10.6)], close: true), full);
          canvas.drawPath(poly([(x(5.5), 11.9), (x(10.6), 10), (x(9.4), 13.8), (x(5.1), 15.2)], close: true), full);
          canvas.drawPath(poly([(x(4.8), 16.5), (x(8.4), 15.4), (x(7), 18.4), (x(3.2), 20)], close: true), full);
        }
      case TabGlyph.person:
        // Front double biceps.
        canvas.drawCircle(const Offset(12, 4.6), 2.9, full);
        final torso = Path()
          ..moveTo(6.4, 9.4)
          ..quadraticBezierTo(12, 7.6, 17.6, 9.4)
          ..quadraticBezierTo(17.8, 14.6, 15.2, 17.4)
          ..lineTo(15.4, 21.8)
          ..lineTo(8.6, 21.8)
          ..lineTo(8.8, 17.4)
          ..quadraticBezierTo(6.2, 14.6, 6.4, 9.4)
          ..close();
        canvas.drawPath(torso, full);
        for (final m in const [-1.0, 1.0]) {
          double x(double d) => 12 + d * m;
          canvas.drawPath(poly([(x(5), 10.9), (x(9.6), 11.2), (x(8.6), 5)]), line(2.7));
          canvas.drawCircle(Offset(x(7.4), 9.7), 1.9, full);
          canvas.drawCircle(Offset(x(8.4), 4.4), 1.6, full);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TabIconPainter o) => o.glyph != glyph || o.color != color;
}
