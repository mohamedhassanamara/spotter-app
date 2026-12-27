import 'package:flutter/material.dart';

/// The five tab icons: solid two-tone shapes on a 24 pt grid, the main part in full colour and the second part in a lighter tone of it.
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
    final soft = Paint()..color = color.withValues(alpha: color.a * 0.5);
    RRect bar(double l, double t, double r, double b, [double c = 1.4]) => RRect.fromLTRBR(l, t, r, b, Radius.circular(c));

    /// Lines cut out of what is already drawn.
    void cut(Path path, double width) => canvas.drawPath(
        path,
        Paint()
          ..blendMode = BlendMode.clear
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);

    canvas.saveLayer(const Rect.fromLTWH(-1, -1, 26, 26), Paint());
    switch (glyph) {
      case TabGlyph.house:
        // Soft walls with a doorway under one solid roof.
        final walls = Path()
          ..addRRect(bar(4.6, 9, 19.4, 21.4, 2.6))
          ..addRRect(bar(9.7, 14.6, 14.3, 23, 1.6))
          ..fillType = PathFillType.evenOdd;
        canvas.save();
        canvas.clipRect(const Rect.fromLTRB(0, 0, 24, 21.4));
        canvas.drawPath(walls, soft);
        canvas.restore();
        final roof = Path()
          ..moveTo(2.9, 11.6)
          ..lineTo(12, 3.9)
          ..lineTo(21.1, 11.6);
        final under = Path()
          ..moveTo(12, 3.4)
          ..lineTo(20.6, 11)
          ..lineTo(3.4, 11)
          ..close();
        canvas.drawPath(under, full);
        canvas.drawPath(
            roof,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.8
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round);
      case TabGlyph.dumbbell:
        // Lifted at an angle: solid big plates, soft small plates and bar.
        canvas.translate(12, 12);
        canvas.rotate(-0.62);
        canvas.translate(-12, -12);
        canvas.drawRRect(bar(8.8, 10.7, 15.2, 13.3, 0.6), soft);
        for (final (l, r) in const [(4.4, 8.6), (15.4, 19.6)]) {
          canvas.drawRRect(bar(l, 5, r, 19, 1.7), full);
        }
        for (final (l, r) in const [(0.9, 3.7), (20.3, 23.1)]) {
          canvas.drawRRect(bar(l, 8, r, 16, 1.3), soft);
        }
      case TabGlyph.heartPulse:
        final heart = Path()
          ..moveTo(12, 21.4)
          ..cubicTo(4.6, 16.4, 1.8, 12.4, 1.8, 8.6)
          ..cubicTo(1.8, 5.3, 4.3, 3, 7.3, 3)
          ..cubicTo(9.3, 3, 11, 4, 12, 5.7)
          ..cubicTo(13, 4, 14.7, 3, 16.7, 3)
          ..cubicTo(19.7, 3, 22.2, 5.3, 22.2, 8.6)
          ..cubicTo(22.2, 12.4, 19.4, 16.4, 12, 21.4)
          ..close();
        canvas.drawPath(heart, full);
        cut(
            Path()
              ..moveTo(0, 12)
              ..lineTo(7.6, 12)
              ..lineTo(9.8, 8.2)
              ..lineTo(13, 15.4)
              ..lineTo(15, 12)
              ..lineTo(24, 12),
            1.7);
      case TabGlyph.risingChart:
        canvas.drawRRect(bar(2.6, 14, 7.4, 21.2, 1.6), soft);
        canvas.drawRRect(bar(9.6, 9, 14.4, 21.2, 1.6), soft);
        canvas.drawRRect(bar(16.6, 2.8, 21.4, 21.2, 1.6), full);
      case TabGlyph.person:
        canvas.drawCircle(const Offset(12, 7.4), 4.7, full);
        canvas.drawPath(
            Path()
              ..moveTo(3.4, 20)
              ..cubicTo(3.4, 16, 7.2, 13.8, 12, 13.8)
              ..cubicTo(16.8, 13.8, 20.6, 16, 20.6, 20)
              ..quadraticBezierTo(20.6, 21.6, 19, 21.6)
              ..lineTo(5, 21.6)
              ..quadraticBezierTo(3.4, 21.6, 3.4, 20)
              ..close(),
            soft);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TabIconPainter o) => o.glyph != glyph || o.color != color;
}
