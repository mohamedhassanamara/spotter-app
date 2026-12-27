import 'package:flutter/material.dart';

import '../../../core/theme/hub_palette.dart';

enum HubObject { store, backpack, gift }

/// A small drawn object for Profile's shortcuts, lit from the upper left like the badges and the season chests.
class HubArt extends StatelessWidget {
  const HubArt(this.object, {super.key, this.size = 46});
  final HubObject object;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: RepaintBoundary(child: CustomPaint(size: Size.square(size), painter: _HubPainter(object))));
}

/// Paints in a 48 × 48 box.
class _HubPainter extends CustomPainter {
  _HubPainter(this.object);
  final HubObject object;

  static RRect _r(double l, double t, double r, double b, double c) => RRect.fromLTRBR(l, t, r, b, Radius.circular(c));

  Paint _fill(Rect b, List<Color> c) => Paint()..shader = LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c).createShader(b);
  Paint _edge(Color c) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..strokeJoin = StrokeJoin.round
    ..color = c;

  void _box(Canvas canvas, RRect r, List<Color> c, Color edge) {
    canvas.drawRRect(r, _fill(r.outerRect, c));
    canvas.drawRRect(r, _edge(edge));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    canvas.drawOval(const Rect.fromLTRB(5, 41, 43, 47), Paint()..color = HubPalette.shadow);
    switch (object) {
      case HubObject.store:
        _store(canvas);
      case HubObject.backpack:
        _backpack(canvas);
      case HubObject.gift:
        _gift(canvas);
    }
  }

  void _store(Canvas canvas) {
    const p = HubPalette.purple, g = HubPalette.gold;
    _box(canvas, _r(8, 18, 40, 44, 2.5), [p[1], p[2]], p[3]);
    // The lit window and the door.
    _box(canvas, _r(11.5, 26, 24.5, 36, 1.5), [g[0], g[1]], p[3]);
    canvas.drawLine(const Offset(18, 26), const Offset(18, 36), _edge(p[3]));
    _box(canvas, _r(28, 26, 36.5, 44, 1.5), [p[2], p[3]], p[3]);
    canvas.drawCircle(const Offset(34, 35.5), 1.1, Paint()..color = g[1]);
    // The awning: five scallops, purple and cream in turn.
    for (var i = 0; i < 5; i++) {
      final top = 9.0 + i * 6, low = 4.0 + i * 8;
      final stripe = Path()
        ..moveTo(top, 5)
        ..lineTo(top + 6, 5)
        ..lineTo(low + 8, 18)
        ..arcToPoint(Offset(low, 18), radius: const Radius.circular(4))
        ..close();
      canvas.drawPath(stripe, _fill(Rect.fromLTRB(low, 5, low + 8, 22), i.isEven ? [p[0], p[1], p[2]] : HubPalette.cream));
      canvas.drawPath(stripe, _edge(p[3]));
    }
  }

  void _backpack(Canvas canvas) {
    const o = HubPalette.orange, g = HubPalette.gold;
    canvas.drawRRect(_r(18, 2.5, 30, 14, 5), _edge(o[2])..strokeWidth = 3);
    _box(canvas, _r(3.5, 24, 12, 39, 3.5), [o[1], o[2]], o[3]);
    _box(canvas, _r(36, 24, 44.5, 39, 3.5), [o[2], o[2]], o[3]);
    final body = RRect.fromLTRBAndCorners(8.5, 7, 39.5, 44, topLeft: const Radius.circular(13), topRight: const Radius.circular(13), bottomLeft: const Radius.circular(6), bottomRight: const Radius.circular(6));
    _box(canvas, body, [o[0], o[1], o[2]], o[3]);
    // The flap and its strap, then the pocket.
    final flap = RRect.fromLTRBAndCorners(8.5, 7, 39.5, 23, topLeft: const Radius.circular(13), topRight: const Radius.circular(13), bottomLeft: const Radius.circular(7), bottomRight: const Radius.circular(7));
    _box(canvas, flap, [o[0], o[1]], o[3]);
    _box(canvas, _r(13, 28, 35, 40.5, 4), [o[1], o[2]], o[3]);
    canvas.drawLine(const Offset(15.5, 32), const Offset(32.5, 32), _edge(o[3]));
    _box(canvas, _r(21.5, 17, 26.5, 27, 1.6), [g[0], g[1], g[2]], g[3]);
  }

  void _gift(Canvas canvas) {
    const r = HubPalette.red, g = HubPalette.gold;
    _box(canvas, _r(7, 21, 41, 44, 3), [r[1], r[2]], r[3]);
    _box(canvas, _r(20, 21, 28, 44, 0), [g[0], g[1], g[2]], g[3]);
    // The bow behind the lid.
    for (final m in const [-1.0, 1.0]) {
      final loop = Path()
        ..moveTo(24, 14)
        ..cubicTo(24 + 3 * m, 3, 24 + 15 * m, 0, 24 + 15 * m, 7.5)
        ..cubicTo(24 + 15 * m, 13, 24 + 8 * m, 14, 24, 14)
        ..close();
      canvas.drawPath(loop, _fill(const Rect.fromLTRB(9, 2, 39, 14), [g[0], g[1], g[2]]));
      canvas.drawPath(loop, _edge(g[3]));
      canvas.drawOval(Rect.fromCenter(center: Offset(24 + 9.5 * m, 7.8), width: 5, height: 3.4), Paint()..color = g[3].withValues(alpha: 0.6));
    }
    _box(canvas, _r(4, 13.5, 44, 22.5, 2.5), [r[0], r[1]], r[3]);
    _box(canvas, _r(19, 13.5, 29, 22.5, 1), [g[0], g[1]], g[3]);
  }

  @override
  bool shouldRepaint(_HubPainter old) => old.object != object;
}
