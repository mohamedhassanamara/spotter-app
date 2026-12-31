import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../domain/gear.dart';

/// A piece of gym equipment, drawn like the gear in the exercise pictures: flat, in two tones, steel and graphite, blue pads,
/// orange bands. The
/// colours are the pictures' own and hold on every theme.
class GearIcon extends StatelessWidget {
  const GearIcon(this.gear, {super.key, this.size = 56});
  final Gear gear;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: SizedBox.square(dimension: size, child: CustomPaint(painter: _GearPainter(gear))));
}

const _light = Color(0xFFC0C6CE), _steel = Color(0xFF969CA8), _plate = Color(0xFF727A8A), _dark = Color(0xFF565D6C), _deep = Color(0xFF434957);
const _blue = Color(0xFF6696E4), _navy = Color(0xFF4E78B4);
const _orange = Color(0xFFE8804F), _rust = Color(0xFFB9603A);
const _wood = Color(0xFFC9A27C), _woodDark = Color(0xFFA88260);

/// On a grid of 48.
class _GearPainter extends CustomPainter {
  _GearPainter(this.gear);
  final Gear gear;
  late Canvas c;

  Paint _fill(Color k) => Paint()..color = k;
  void _line(List<(double, double)> p, double w, Color k, {bool close = false, StrokeCap cap = StrokeCap.round}) =>
      _stroke(Path()..addPolygon([for (final (x, y) in p) Offset(x, y)], close), w, k, cap: cap);
  void _stroke(Path p, double w, Color k, {StrokeCap cap = StrokeCap.round}) => c.drawPath(
      p,
      Paint()
        ..color = k
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = cap
        ..strokeJoin = StrokeJoin.round);
  void _poly(List<(double, double)> p, Color k) => c.drawPath(Path()..addPolygon([for (final (x, y) in p) Offset(x, y)], true), _fill(k));
  void _box(double l, double t, double r, double b, double radius, Color k) => c.drawRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)), _fill(k));
  void _dot(double x, double y, double r, Color k) => c.drawCircle(Offset(x, y), r, _fill(k));
  void _ring(double x, double y, double r, double w, Color k) => _stroke(Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)), w, k);

  /// A box whose lower half lies in the shade.
  void _solid(double l, double t, double r, double b, double radius, Color top, Color under) {
    c.save();
    c.clipRRect(RRect.fromLTRBR(l, t, r, b, Radius.circular(radius)));
    c.drawRect(Rect.fromLTRB(l, t, r, b), _fill(top));
    c.drawRect(Rect.fromLTRB(l, t + (b - t) * 0.58, r, b), _fill(under));
    c.restore();
  }

  void _turned(double degrees, double x, double y, VoidCallback draw) {
    c.save();
    c.translate(x, y);
    c.rotate(degrees * math.pi / 180);
    c.translate(-x, -y);
    draw();
    c.restore();
  }

  void _mirrored(VoidCallback draw) {
    draw();
    c.save();
    c.translate(48, 0);
    c.scale(-1, 1);
    draw();
    c.restore();
  }

  /// A ball with light from the upper left.
  void _ball(double x, double y, double r, Color k, Color shade) {
    c.save();
    c.clipPath(Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)));
    _dot(x, y, r, shade);
    _dot(x - r * 0.22, y - r * 0.24, r * 0.98, k);
    c.restore();
  }

  void _disc(double x, double y, double r) {
    _dot(x, y, r, _dark);
    _dot(x, y, r * 0.86, _plate);
    _ring(x, y, r * 0.56, r * 0.09, _dark);
    _dot(x, y, r * 0.22, _light);
  }

  /// Plates at both ends of a bar at height [y].
  void _plates(double y) => _mirrored(() {
        _solid(7.6, y - 13, 11.6, y + 13, 1.8, _plate, _dark);
        _solid(4, y - 9, 7, y + 9, 1.5, _plate, _dark);
      });

  void _hexDumbbell(double x, double y, double k) {
    c.save();
    c.translate(x, y);
    c.scale(k);
    c.translate(-24, -24);
    _box(14, 21.8, 34, 26.2, 1.6, _light);
    _box(14, 24.4, 34, 26.2, 1, _steel);
    _mirrored(() {
      _poly(const [(6.5, 15), (13, 13), (16.5, 15), (16.5, 24), (4.5, 24), (4.5, 17.5)], _plate);
      _poly(const [(4.5, 24), (16.5, 24), (16.5, 33), (13, 35), (6.5, 33), (4.5, 30.5)], _dark);
    });
    c.restore();
  }

  void _bell(double x, double y, double k) {
    c.save();
    c.translate(x, y);
    c.scale(k);
    c.translate(-24, -24);
    _stroke(
        Path()
          ..moveTo(16.5, 25)
          ..cubicTo(12, 4.5, 36, 4.5, 31.5, 25),
        4.4,
        _steel);
    _ball(24, 30.5, 12.8, _plate, _dark);
    _box(17, 41, 31, 43.6, 1.2, _dark);
    _dot(24, 31, 5.4, _light);
    c.restore();
  }

  void _legs(List<(double, double)> p) => _line(p, 2.6, _plate);

  @override
  void paint(Canvas canvas, Size size) {
    c = canvas;
    c.save();
    c.scale(size.width / 48);
    switch (gear) {
      case Gear.barbell:
        _solid(1, 22.4, 47, 25.6, 1.2, _light, _steel);
        _plates(24);
      case Gear.ezBar:
        _line(const [(1, 24), (13, 24), (17, 20.6), (21, 26.4), (24, 24), (27, 26.4), (31, 20.6), (35, 24), (47, 24)], 2.8, _steel);
        _line(const [(1, 23.4), (13, 23.4), (17, 20), (21, 25.8), (24, 23.4), (27, 25.8), (31, 20), (35, 23.4), (47, 23.4)], 1.4, _light);
        _plates(24);
      case Gear.trapBar:
        _line(const [(17, 13), (31, 13), (39, 24), (31, 35), (17, 35), (9, 24)], 2.8, _light, close: true);
        _mirrored(() {
          _line(const [(9, 24), (1.6, 24)], 2.8, _light);
          _line(const [(17.4, 18.6), (17.4, 29.4)], 3, _dark);
          _line(const [(13, 18.6), (17.4, 18.6)], 2, _steel);
          _line(const [(13, 29.4), (17.4, 29.4)], 2, _steel);
          _solid(3.4, 14, 7.2, 34, 1.6, _plate, _dark);
        });
      case Gear.tricepsBar:
        _box(1, 22.6, 13, 25.4, 1.2, _light);
        _box(35, 22.6, 47, 25.4, 1.2, _light);
        c.drawRRect(
            RRect.fromLTRBR(13, 14, 35, 34, const Radius.circular(4)),
            Paint()
              ..color = _light
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.8);
        _line(const [(20.5, 15.4), (20.5, 32.6)], 3, _dark);
        _line(const [(27.5, 15.4), (27.5, 32.6)], 3, _dark);
        _plates(24);
      case Gear.landmine:
        _box(3, 38, 17, 42, 1.4, _dark);
        _line(const [(9, 37.4), (43, 11)], 3, _light);
        _dot(9, 37, 3.4, _steel);
        _turned(-38, 35, 17.2, () {
          _solid(31.4, 5.2, 35.4, 29.2, 1.8, _plate, _dark);
          _solid(36.2, 8.6, 39.2, 25.8, 1.5, _plate, _dark);
        });
      case Gear.smith:
        _box(5, 3.5, 43, 6.7, 1.4, _plate);
        _box(3, 42, 45, 45, 1.4, _plate);
        _mirrored(() {
          _box(8, 5, 11, 43, 1, _plate);
          _box(13, 6.7, 14.2, 42, 0.5, _light);
        });
        _solid(1, 22.6, 47, 25.6, 1, _light, _steel);
        _mirrored(() => _solid(2.6, 13.5, 6.6, 34.5, 1.7, _plate, _dark));
        _mirrored(() => _box(11.8, 21.2, 15.6, 26.8, 1.2, _blue));
      case Gear.dumbbells:
        _turned(-24, 24, 17, () => _hexDumbbell(24, 16.5, 0.78));
        _turned(-24, 24, 32, () => _hexDumbbell(24, 32.5, 0.78));
      case Gear.dumbbell:
        _turned(-24, 24, 24, () => _hexDumbbell(24, 24, 1));
      case Gear.kettlebells:
        _bell(33, 20, 0.72);
        _bell(16, 27, 0.78);
      case Gear.kettlebell:
        _bell(24, 24, 1);
      case Gear.plate:
        _disc(24, 24, 20);
      case Gear.cable:
        _box(7, 43, 27, 46, 1.2, _plate);
        _box(7, 2.5, 27, 5.5, 1.2, _plate);
        _box(9, 4, 11.4, 44, 0.8, _plate);
        _box(22.6, 4, 25, 44, 0.8, _plate);
        for (var i = 0; i < 5; i++) {
          _box(12.4, 25 + i * 3.6, 21.6, 28 + i * 3.6, 0.7, i == 0 ? _blue : _dark);
        }
        _line(const [(17, 6), (17, 25)], 1, _light);
        _line(const [(27, 10), (38.4, 24.5)], 1.2, _light);
        _dot(26, 9.4, 3.4, _steel);
        _dot(26, 9.4, 1.2, _deep);
        _line(const [(39, 25), (34.4, 32), (43.6, 32)], 1.8, _steel, close: true);
        _line(const [(34, 32.4), (44, 32.4)], 3.6, _light);
      case Gear.ropeHandle:
        _ring(24, 6.6, 3.2, 2, _steel);
        _stroke(
            Path()
              ..moveTo(12, 38)
              ..cubicTo(13, 25, 20, 17, 24, 11)
              ..cubicTo(28, 17, 35, 25, 36, 38),
            4.4,
            _wood);
        for (final (x, y) in const [(21, 15.6), (18, 20.4), (15.4, 25.8), (13.4, 31.6)]) {
          _line([(x - 1.7, y - 1), (x + 1.5, y + 1.4)], 1, _woodDark);
          _line([(48 - x + 1.7, y - 1), (48 - x - 1.5, y + 1.4)], 1, _woodDark);
        }
        _mirrored(() => _solid(8, 36.6, 16, 44.6, 3, _plate, _dark));
      case Gear.ankleStrap:
        _stroke(Path()..addOval(const Rect.fromLTRB(7, 18, 41, 38)), 8.4, _navy);
        _stroke(Path()..addArc(const Rect.fromLTRB(7, 18, 41, 38), 0.25, math.pi - 0.5), 8.4, _blue);
        _box(19, 32.6, 29, 43.4, 1.6, _dark);
        _ring(24, 9.4, 5, 2.4, _light);
        _box(20.6, 12.6, 27.4, 20, 1.2, _dark);
      case Gear.machine:
        _box(4, 42.4, 44, 45.4, 1.3, _plate);
        _box(5.4, 4, 8, 43, 0.9, _plate);
        _box(17, 4, 19.6, 43, 0.9, _plate);
        _box(4.4, 3, 20.6, 6, 1.2, _plate);
        for (var i = 0; i < 6; i++) {
          _box(8.8, 20 + i * 3.7, 16.2, 23.1 + i * 3.7, 0.7, i == 0 ? _blue : _dark);
        }
        _line(const [(12.5, 6), (12.5, 20)], 1, _light);
        _line(const [(18.4, 11), (33, 11), (39.6, 21)], 2.4, _steel);
        _line(const [(37, 22.6), (43, 18.8)], 3.6, _light);
        _line(const [(30, 43), (30, 33)], 2.8, _plate);
        _turned(8, 26, 24, () => _solid(23, 14.4, 27.8, 31, 2, _blue, _navy));
        _solid(23, 30.4, 39, 35.2, 2, _blue, _navy);
      case Gear.band:
        _turned(-28, 24, 24, () {
          _stroke(Path()..addRRect(RRect.fromLTRBR(5, 15, 43, 33, const Radius.circular(9))), 5, _rust);
          _stroke(
              Path()
                ..moveTo(14, 15)
                ..lineTo(34, 15)
                ..arcToPoint(const Offset(43, 24), radius: const Radius.circular(9)),
              5,
              _orange);
          _stroke(
              Path()
                ..moveTo(34, 33)
                ..lineTo(14, 33)
                ..arcToPoint(const Offset(5, 24), radius: const Radius.circular(9)),
              5,
              _orange);
        });
      case Gear.medicineBall:
        _ball(24, 24, 18, _blue, _navy);
        c.save();
        c.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(24, 24), radius: 18)));
        _stroke(
            Path()
              ..moveTo(4, 21)
              ..quadraticBezierTo(24, 31, 44, 21),
            9,
            _deep);
        c.drawOval(const Rect.fromLTRB(18.4, 21.6, 29.6, 30.4), _fill(_light));
        c.restore();
      case Gear.exerciseBall:
        _ball(24, 24, 20, _blue, _navy);
        c.save();
        c.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(24, 24), radius: 20)));
        for (final h in const [10.0, 24.0, 38.0]) {
          _stroke(Path()..addArc(Rect.fromCenter(center: Offset(24, h - 4), width: 56, height: 16), 0.3, math.pi - 0.6), 1.1, _navy);
        }
        c.restore();
      case Gear.halfBall:
        c.save();
        c.clipRect(const Rect.fromLTRB(0, 0, 48, 33));
        _ball(24, 33, 18.6, _blue, _navy);
        c.restore();
        _solid(2.6, 32, 45.4, 38, 2.6, _plate, _dark);
        _box(9, 38, 14, 40.6, 1, _dark);
        _box(34, 38, 39, 40.6, 1, _dark);
      case Gear.smallBall:
        _ball(24, 27, 11, _blue, _navy);
      case Gear.foamRoller:
        _turned(-20, 24, 24, () {
          _solid(5, 14.6, 40, 33.4, 3, _blue, _navy);
          for (final x in const [12.0, 19.0, 26.0]) {
            _box(x, 14.6, x + 1.6, 33.4, 0.6, _navy);
          }
          c.drawOval(const Rect.fromLTRB(33.6, 14.6, 44.6, 33.4), _fill(_plate));
          c.drawOval(const Rect.fromLTRB(36.2, 19.2, 42, 28.8), _fill(_deep));
        });
      case Gear.abWheel:
        _box(2, 21.6, 46, 26.4, 2, _light);
        _mirrored(() => _solid(2, 20, 13, 28, 2.6, _blue, _navy));
        _dot(24, 24, 15, _deep);
        _dot(24, 24, 11.6, _plate);
        _dot(24, 24, 3.4, _light);
      case Gear.bench:
        _legs(const [(12, 31), (12, 42)]);
        _legs(const [(37, 31), (37, 42)]);
        _legs(const [(7, 42.6), (17, 42.6)]);
        _legs(const [(32, 42.6), (42, 42.6)]);
        _legs(const [(12, 31.6), (37, 31.6)]);
        _line(const [(23, 31), (11.6, 17)], 2.4, _plate);
        _solid(20.6, 24.6, 44, 29.8, 2.2, _blue, _navy);
        _turned(52, 12, 17, () => _solid(0.6, 13.6, 24.6, 18.8, 2.2, _blue, _navy));
      case Gear.preacherBench:
        _legs(const [(6, 43), (42, 43)]);
        _legs(const [(12, 43), (12, 33)]);
        _legs(const [(33, 43), (33, 22)]);
        _solid(4, 28.4, 19.6, 33.6, 2.2, _blue, _navy);
        _turned(46, 30, 19, () => _solid(17.6, 14.6, 42.6, 21, 2.4, _blue, _navy));
        _line(const [(35.6, 9), (43, 9)], 2.4, _light);
      case Gear.backExtension:
        _legs(const [(4, 43), (44, 43)]);
        _legs(const [(9, 43), (31, 16)]);
        _legs(const [(27, 43), (27, 21)]);
        _turned(-51, 32, 14, () => _solid(24.6, 8, 41, 15, 2.6, _blue, _navy));
        _dot(12, 31.4, 4, _blue);
        _dot(12.8, 32.4, 2.4, _navy);
        _line(const [(6.4, 38.6), (12.4, 43)], 3, _light);
      case Gear.pullUpBar:
        _legs(const [(3, 44.4), (13, 44.4)]);
        _legs(const [(35, 44.4), (45, 44.4)]);
        _legs(const [(8, 44), (8, 7)]);
        _legs(const [(40, 44), (40, 7)]);
        _line(const [(6, 7), (42, 7)], 3.2, _light);
        _mirrored(() => _line(const [(13.6, 7), (19.4, 7)], 3.8, _blue));
      case Gear.lowBar:
        _legs(const [(3, 41), (13, 41)]);
        _legs(const [(35, 41), (45, 41)]);
        _legs(const [(8, 41), (8, 22)]);
        _legs(const [(40, 41), (40, 22)]);
        _line(const [(6, 22), (42, 22)], 3.2, _light);
        _mirrored(() => _line(const [(13.6, 22), (19.4, 22)], 3.8, _blue));
      case Gear.dipBars:
        _legs(const [(18, 38), (18, 16)]);
        _legs(const [(43, 38), (43, 16)]);
        _line(const [(15, 16), (45, 16)], 3, _steel);
        _legs(const [(5, 44), (5, 22)]);
        _legs(const [(30, 44), (30, 22)]);
        _legs(const [(5, 44), (18, 38)]);
        _legs(const [(30, 44), (43, 38)]);
        _line(const [(3, 22), (33, 22)], 3.4, _light);
        _line(const [(10, 22), (20, 22)], 4, _blue);
      case Gear.dipBelt:
        _stroke(
            Path()
              ..moveTo(5, 11)
              ..quadraticBezierTo(24, 24, 43, 11),
            9,
            _blue);
        _stroke(
            Path()
              ..moveTo(5, 14)
              ..quadraticBezierTo(24, 27, 43, 14),
            3,
            _navy);
        for (final (x, y) in const [(9.0, 18.0), (12.6, 22.0), (16.4, 25.6), (20.4, 28.6)]) {
          _ring(x, y, 1.7, 1.3, _light);
          _ring(48 - x, y, 1.7, 1.3, _light);
        }
        _disc(24, 35.4, 10);
      case Gear.armBlaster:
        _stroke(
            Path()
              ..moveTo(15, 22)
              ..cubicTo(13, 1, 35, 1, 33, 22),
            2.6,
            _dark);
        final shield = Path()
          ..moveTo(3, 21)
          ..quadraticBezierTo(24, 29, 45, 21)
          ..lineTo(45, 32)
          ..quadraticBezierTo(24, 41, 3, 32)
          ..close();
        c.drawPath(shield, _fill(_light));
        c.save();
        c.clipPath(shield);
        _stroke(
            Path()
              ..moveTo(3, 34)
              ..quadraticBezierTo(24, 43, 45, 34),
            8,
            _steel);
        c.restore();
        _mirrored(() => _solid(2, 19.6, 10, 33.6, 2.6, _blue, _navy));
      case Gear.step:
        _solid(3, 21, 45, 27, 2.4, _blue, _navy);
        _solid(6, 27, 14, 37, 1.2, _plate, _dark);
        _solid(34, 27, 42, 37, 1.2, _plate, _dark);
        _box(14, 27, 34, 30, 0.6, _dark);
      case Gear.box:
        _poly(const [(7, 16), (30, 16), (30, 43), (7, 43)], _wood);
        _poly(const [(7, 16), (15, 8), (41, 8), (30, 16)], const Color(0xFFDDBB97));
        _poly(const [(30, 16), (41, 8), (41, 34), (30, 43)], _woodDark);
        _box(14, 26, 23, 29.4, 1.7, _woodDark);
      case Gear.wall:
        c.save();
        c.clipRRect(RRect.fromLTRBR(5, 6, 43, 42, const Radius.circular(3)));
        c.drawRect(const Rect.fromLTRB(5, 6, 43, 42), _fill(_deep));
        for (var row = 0; row < 4; row++) {
          for (var i = 0; i < 4; i++) {
            final x = 5 + i * 13.4 - (row.isOdd ? 6.7 : 0), y = 6 + row * 9.25;
            _box(x, y, x + 12, y + 8.05, 0.8, (row + i).isEven ? _steel : _plate);
          }
        }
        c.restore();
      case Gear.straps:
        _ring(24, 5.4, 2.6, 2, _light);
        _line(const [(24, 8), (13, 32)], 2.6, _orange);
        _line(const [(24, 8), (35, 32)], 2.6, _rust);
        for (final x in const [13.0, 35.0]) {
          _line([(x, 31), (x - 5, 41), (x + 5, 41)], 1.8, _steel, close: true);
          _line([(x - 5, 41.4), (x + 5, 41.4)], 4.4, _light);
        }
      case Gear.rings:
        for (final x in const [13.0, 35.0]) {
          _line([(x, 2.6), (x, 24)], 2.6, _rust);
          _box(x - 2.6, 13, x + 2.6, 17, 0.8, _light);
          _ring(x, 33, 8, 3.6, _wood);
          _stroke(Path()..addArc(Rect.fromCircle(center: Offset(x, 33), radius: 8), 0.3, math.pi - 0.6), 3.6, _woodDark);
        }
      case Gear.towel:
        _box(3, 8, 45, 11, 1.5, _steel);
        _poly(const [(25, 9), (36, 9), (36, 35), (25, 35)], _rust);
        _box(11, 7, 32, 42, 1.6, _orange);
        _box(11, 33, 32, 35.6, 0.4, _light);
        _box(11, 37, 32, 38.2, 0.4, _light);
      case Gear.battleRopes:
        _box(2, 19, 8, 29, 1.4, _dark);
        for (final (y, k) in const [(18.0, _woodDark), (28.0, _wood)]) {
          _stroke(
              Path()
                ..moveTo(6, 24)
                ..cubicTo(12, y - 14, 18, y - 10, 22, y)
                ..cubicTo(26, y + 12, 33, y + 10, 38, y),
              3.6,
              k);
          _line([(37.6, y + 0.4), (43.6, y - 4.6)], 4.6, _dark);
        }
      case Gear.climbingRope:
        _box(12, 2.6, 36, 5.8, 1.4, _plate);
        _line(const [(24, 6), (24, 43)], 5.4, _wood);
        for (var y = 9.0; y < 43; y += 4.2) {
          _line([(21.8, y + 1.6), (26.2, y - 1)], 1.1, _woodDark);
        }
        _box(20, 39.6, 28, 46, 2.6, _woodDark);
      case Gear.wristRoller:
        _line(const [(24, 14), (24, 31)], 1.4, _light);
        _solid(4, 8.6, 44, 14.6, 2.8, _plate, _dark);
        _box(20.6, 8, 27.4, 15.2, 1, _light);
        _disc(24, 35.6, 9.6);
      case Gear.sledgehammer:
        _turned(38, 24, 24, () {
          _box(22.2, 10, 25.8, 47, 1.7, _wood);
          _box(24.4, 10, 25.8, 47, 0.7, _woodDark);
          _solid(12, 3, 36, 14, 1.8, _plate, _dark);
          _box(12, 3, 15, 14, 1.2, _light);
          _box(33, 3, 36, 14, 1.2, _light);
        });
      case Gear.tire:
        for (var i = 0; i < 18; i++) {
          _turned(i * 20, 24, 24, () => _box(21.8, 2.4, 26.2, 8, 1, _dark));
        }
        _dot(24, 24, 19.4, _dark);
        _ring(24, 24, 14, 1.4, _plate);
        _dot(24, 24, 10.4, _plate);
        _dot(24, 24, 8, _deep);
      case Gear.pole:
        _box(14, 42, 34, 45.4, 1.6, _dark);
        _box(17, 2.6, 31, 5.4, 1.2, _dark);
        _box(21.6, 4, 26.4, 43, 1, _light);
        _box(24.4, 4, 26.4, 43, 0.8, _steel);
      case Gear.powerRack:
        _box(8, 4, 40, 7.6, 1.2, _dark);
        _mirrored(() {
          _box(8, 5, 12.4, 44, 1.2, _plate);
          _box(10.6, 5, 12.4, 44, 0.8, _dark);
          _box(5, 41.4, 16, 45, 1.4, _deep);
          _box(7.4, 29.6, 17, 32.4, 1.3, _orange);
        });
        _box(2, 24.8, 46, 27.6, 1.2, _light);
        _mirrored(() => _solid(2.6, 17, 6.4, 35.4, 1.6, _plate, _dark));
      case Gear.balanceBoard:
        _ball(24, 32, 9, _blue, _navy);
        _turned(-9, 24, 21, () => _solid(4, 19, 44, 23.6, 2.2, _wood, _woodDark));
      case Gear.slidingDisc:
        c.drawOval(const Rect.fromLTRB(4, 19, 44, 37), _fill(_navy));
        c.drawOval(const Rect.fromLTRB(4, 15, 44, 33), _fill(_blue));
        _stroke(Path()..addOval(const Rect.fromLTRB(11, 18.4, 37, 29.6)), 1.6, _navy);
      case Gear.armSlings:
        _box(3, 5, 45, 8.4, 1.6, _light);
        _mirrored(() {
          _line(const [(14, 8), (8.6, 30)], 2, _dark);
          _line(const [(14, 8), (19.4, 30)], 2, _plate);
          _stroke(Path()..moveTo(8.6, 29)..quadraticBezierTo(9, 40, 14, 40)..quadraticBezierTo(19, 40, 19.4, 29), 5, _dark);
          _box(11.6, 4.4, 16.4, 9, 1, _deep);
        });
      case Gear.bodyweight:
        // The figure of the pictures: skin, light top, graphite shorts.
        const skin = Color(0xFFF2BA90), shade = Color(0xFFC99470);
        _mirrored(() {
          _line(const [(17.4, 15.6), (13.4, 22), (11.6, 28.4)], 4, skin);
          _line(const [(21, 29), (19.8, 37), (19.4, 43)], 4.8, skin);
          _line(const [(18.6, 44.6), (16.4, 44.6)], 2.8, _dark);
        });
        _box(22, 9.6, 26, 14, 1, shade);
        _poly(const [(16, 13.4), (21.4, 12.2), (26.6, 12.2), (32, 13.4), (31, 20), (29, 26), (19, 26), (17, 20)], _light);
        _poly(const [(19, 25.6), (29, 25.6), (30.4, 34), (25, 34), (24, 30), (23, 34), (17.6, 34)], _dark);
        _dot(24, 6.8, 4.2, skin);
        c.drawPath(Path()..addArc(Rect.fromCircle(center: const Offset(24, 6.4), radius: 4.5), math.pi, math.pi), _fill(const Color(0xFF5C4033)));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_GearPainter o) => o.gear != gear;
}
