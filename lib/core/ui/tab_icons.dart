import 'package:flutter/material.dart';

/// The five tab icons: consistent custom line icons on a 24 pt grid, 1.9 pt round strokes.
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
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    Path poly(List<(double, double)> pts) {
      final path = Path()..moveTo(pts.first.$1, pts.first.$2);
      for (final q in pts.skip(1)) {
        path.lineTo(q.$1, q.$2);
      }
      return path;
    }

    switch (glyph) {
      case TabGlyph.house:
        canvas.drawPath(poly([(3, 11), (12, 3.5), (21, 11)]), p);
        canvas.drawPath(poly([(5.5, 9.5), (5.5, 20), (18.5, 20), (18.5, 9.5)]), p);
        canvas.drawPath(poly([(10, 20), (10, 14.5), (14, 14.5), (14, 20)]), p);
      case TabGlyph.dumbbell:
        canvas.drawLine(const Offset(6.5, 12), const Offset(17.5, 12), p);
        canvas.drawLine(const Offset(6.5, 6.5), const Offset(6.5, 17.5), p);
        canvas.drawLine(const Offset(3.5, 9), const Offset(3.5, 15), p);
        canvas.drawLine(const Offset(17.5, 6.5), const Offset(17.5, 17.5), p);
        canvas.drawLine(const Offset(20.5, 9), const Offset(20.5, 15), p);
      case TabGlyph.heartPulse:
        final heart = Path()
          ..moveTo(12, 20.5)
          ..cubicTo(5, 15.5, 2.8, 11.8, 2.8, 8.6)
          ..cubicTo(2.8, 5.9, 4.9, 3.9, 7.5, 3.9)
          ..cubicTo(9.5, 3.9, 11.1, 4.9, 12, 6.6)
          ..cubicTo(12.9, 4.9, 14.5, 3.9, 16.5, 3.9)
          ..cubicTo(19.1, 3.9, 21.2, 5.9, 21.2, 8.6)
          ..cubicTo(21.2, 11.8, 19, 15.5, 12, 20.5);
        canvas.drawPath(heart, p);
        canvas.drawPath(poly([(6.5, 11.5), (9.5, 11.5), (11, 8.5), (13, 14), (14.5, 11.5), (17.5, 11.5)]), p..strokeWidth = 1.7);
      case TabGlyph.risingChart:
        canvas.drawPath(poly([(3.5, 17.5), (9, 12), (13, 15.5), (20, 7)]), p);
        canvas.drawPath(poly([(15, 7), (20, 7), (20, 12)]), p);
        canvas.drawLine(const Offset(3.5, 21), const Offset(20.5, 21), p);
      case TabGlyph.person:
        canvas.drawCircle(const Offset(12, 8), 3.8, p);
        final shoulders = Path()
          ..moveTo(4.5, 20.5)
          ..cubicTo(4.5, 16.4, 8, 14.4, 12, 14.4)
          ..cubicTo(16, 14.4, 19.5, 16.4, 19.5, 20.5);
        canvas.drawPath(shoulders, p);
    }
  }

  @override
  bool shouldRepaint(_TabIconPainter o) => o.glyph != glyph || o.color != color;
}
