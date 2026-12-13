import 'dart:math' as math;
import 'dart:ui' show Picture, PictureRecorder;

import 'package:flutter/rendering.dart';

import '../../../core/theme/mascot_palette.dart';
import 'mascot_pose.dart';

typedef _P = MascotPalette;

/// Draws one concept of Spotter in [pose]. The figure is authored in a 100 × 100 box and scaled to the canvas.
/// [effectT] (0..1, looping) drives the particles; [rankColor] tints the rank-up glow; [talk] (0..1) opens the mouth while speaking.
class MascotPainter extends CustomPainter {
  MascotPainter({
    required this.concept,
    required this.pose,
    this.effectT = 0.35,
    this.rankColor = _P.spark,
    this.talk = 0,
  });

  final MascotConcept concept;
  final MascotPose pose;
  final double effectT;
  final Color rankColor;
  final double talk;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 100;
    canvas.save();
    canvas.translate((size.width - 100 * s) / 2, (size.height - 100 * s) / 2);
    canvas.scale(s);
    final p = talk > 0 ? pose.copyWith(mouthOpen: math.max(pose.mouthOpen, talk * 0.7)) : pose;
    if (p.effect == MascotEffect.rankGlow) _rankGlow(canvas, rankColor, effectT);

    // Ground shadow (stays on the ground while the figure hops).
    final shadowW = 54 * (1 - (p.lift / 30).clamp(0.0, 0.5));
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 97), width: shadowW, height: 5), Paint()..color = _P.shadow);

    canvas.save();
    canvas.translate(50, 95 - p.lift);
    canvas.rotate(p.tilt);
    canvas.scale(1 - p.stretch * 0.6, 1 + p.stretch);
    canvas.translate(-50, -95);
    canvas.drawPicture(_body(concept));
    switch (concept) {
      case MascotConcept.blob:
        _blob(canvas, p);
      case MascotConcept.coach:
        _coach(canvas, p);
      case MascotConcept.robot:
        _robot(canvas, p);
    }
    canvas.restore();

    switch (p.effect) {
      case MascotEffect.sparks:
        _sparks(canvas, effectT);
      case MascotEffect.confetti:
        _confetti(canvas, effectT);
      case MascotEffect.rankGlow:
        _star(canvas, const Offset(50, 1), 6 + 1.5 * math.sin(effectT * 2 * math.pi), rankColor);
        _sparks(canvas, effectT, color: rankColor);
      case MascotEffect.zzz:
        _zzz(canvas, effectT);
      case MascotEffect.sweat:
        _sweat(canvas, Offset(concept == MascotConcept.coach ? 21 : 18, (concept == MascotConcept.coach ? 40 : 30) + 3 * effectT));
      case MascotEffect.thought:
        _thought(canvas, effectT);
      case MascotEffect.none:
        break;
    }
    canvas.restore();
  }

  /// The parts that never move relative to the body (shell, gear, shading), recorded once per concept and replayed under
  /// the pose's transform every frame: only the face and arms are drawn live.
  static final _bodies = <MascotConcept, Picture>{};
  static Picture _body(MascotConcept c) => _bodies[c] ??= () {
        final rec = PictureRecorder();
        final canvas = Canvas(rec);
        switch (c) {
          case MascotConcept.blob:
            _blobStatic(canvas);
          case MascotConcept.coach:
            _coachStatic(canvas);
          case MascotConcept.robot:
            _robotStatic(canvas);
        }
        return rec.endRecording();
      }();

  // ───────────────────────────── Concept A: blob buddy ─────────────────────────────

  static final _blobBody = Path()
    ..moveTo(50, 12)
    ..cubicTo(74, 12, 88, 36, 88, 62)
    ..cubicTo(88, 84, 74, 93, 50, 93)
    ..cubicTo(26, 93, 12, 84, 12, 62)
    ..cubicTo(12, 36, 26, 12, 50, 12)
    ..close();

  static void _blobStatic(Canvas c) {
    final feet = Paint()..color = _P.mintDeep;
    c.drawOval(Rect.fromCenter(center: const Offset(36, 92), width: 18, height: 8), feet);
    c.drawOval(Rect.fromCenter(center: const Offset(64, 92), width: 18, height: 8), feet);

    c.drawPath(
      _blobBody,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_P.mintLight, _P.mint, _P.mintShade],
          stops: [0, 0.4, 1],
        ).createShader(const Rect.fromLTWH(12, 12, 76, 81)),
    );
    c.drawPath(_blobBody, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = _P.mintDeep);

    // Headband, curved around the head, with a knot on the right.
    c.save();
    c.clipPath(_blobBody);
    final band = Path()
      ..moveTo(4, 33)
      ..quadraticBezierTo(50, 17, 96, 33);
    c.drawPath(band, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = _P.coral);
    c.drawPath(band, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = _P.stripe);
    c.restore();
    final tails = Paint()..color = _P.coralShade;
    c.drawPath(Path()..moveTo(85, 25)..lineTo(98, 19)..quadraticBezierTo(98, 25, 95, 28)..close(), tails);
    c.drawPath(Path()..moveTo(85, 29)..lineTo(97, 34)..quadraticBezierTo(94, 38, 91, 37)..close(), tails);
    c.drawCircle(const Offset(86, 28), 3.8, Paint()..color = _P.coral);

    // Gloss.
    c.drawOval(Rect.fromCenter(center: const Offset(28, 46), width: 7, height: 12), Paint()..color = _P.shine.withValues(alpha: 0.28));

  }

  void _blob(Canvas c, MascotPose p) {
    _brows(c, const Offset(38, 41), const Offset(62, 41), p, len: 10, width: 3.4, color: _P.ink);
    _eye(c, const Offset(38, 54), 8, 9.5, p, lid: _P.mint, outline: _P.mintDeep);
    _eye(c, const Offset(62, 54), 8, 9.5, p, lid: _P.mint, outline: _P.mintDeep);
    _blush(c, const Offset(25, 67), const Offset(75, 67), 9, 5, p.blush);
    _mouth(c, const Offset(50, 71), 17 * p.mouthWidth, p);

    const chin = Offset(-22, 6);
    _arm(c, const Offset(15, 68), -1, _hand(p.handL, chin), width: 6, color: _P.mint, outline: _P.mintDeep);
    _arm(c, const Offset(85, 68), 1, _hand(p.handR, chin), width: 6, color: _P.mint, outline: _P.mintDeep);
  }

  // ───────────────────────────── Concept B: human coach ─────────────────────────────

  static final _jacket = Path()
    ..moveTo(31, 70)
    ..quadraticBezierTo(33, 64, 42, 63)
    ..lineTo(58, 63)
    ..quadraticBezierTo(67, 64, 69, 70)
    ..lineTo(67, 89)
    ..quadraticBezierTo(50, 92, 33, 89)
    ..close();
  static final _capDome = Path()
    ..moveTo(24, 33)
    ..cubicTo(24, 10, 76, 10, 76, 33)
    ..close();

  static void _coachStatic(Canvas c) {
    // Legs (joggers) and shoes.
    final pants = Paint()..color = _P.plate;
    c.drawRRect(RRect.fromLTRBR(38.5, 84, 48, 95, const Radius.circular(3)), pants);
    c.drawRRect(RRect.fromLTRBR(52, 84, 61.5, 95, const Radius.circular(3)), pants);
    for (final x in [42.0, 58.0]) {
      c.drawRRect(RRect.fromLTRBR(x - 7, 92, x + 6, 98, const Radius.circular(3)), Paint()..color = _P.sclera);
      c.drawRect(Rect.fromLTRB(x - 7, 96.5, x + 6, 98), Paint()..color = _P.mintShade);
    }

    // Track jacket: mint, zip, collar.
    c.drawPath(
      _jacket,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_P.mint, _P.mintShade],
        ).createShader(const Rect.fromLTRB(31, 63, 69, 92)),
    );
    c.drawPath(_jacket, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = _P.mintDeep);
    c.drawLine(const Offset(50, 67), const Offset(50, 90), Paint()
      ..strokeWidth = 1.3
      ..color = _P.mintDeep);
    // Side stripes.
    final stripe = Paint()
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = _P.stripe;
    c.drawLine(const Offset(36, 70), const Offset(35, 86), stripe);
    c.drawLine(const Offset(64, 70), const Offset(65, 86), stripe);

    // Neck and collar.
    c.drawRect(const Rect.fromLTRB(45, 58, 55, 66), Paint()..color = _P.skinShade);
    final collar = Paint()..color = _P.mintDeep;
    c.drawPath(Path()..moveTo(42, 63)..lineTo(50, 69)..lineTo(46, 62)..close(), collar);
    c.drawPath(Path()..moveTo(58, 63)..lineTo(50, 69)..lineTo(54, 62)..close(), collar);

    // Ears.
    for (final x in [25.5, 74.5]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 43), width: 9, height: 11), Paint()..color = _P.skin);
      c.drawOval(Rect.fromCenter(center: Offset(x, 43), width: 4, height: 6), Paint()..color = _P.skinShade);
    }

    // Head.
    const head = Rect.fromLTRB(26, 17, 74, 64);
    c.drawOval(
      head,
      Paint()
        ..shader = const RadialGradient(center: Alignment(-0.3, -0.4), radius: 0.9, colors: [_P.skinLight, _P.skin, _P.skinShade], stops: [0, 0.55, 1])
            .createShader(head),
    );
    // Sideburns under the cap.
    final hair = Paint()..color = _P.hair;
    c.drawPath(Path()..moveTo(26, 34)..quadraticBezierTo(27, 42, 30, 44)..lineTo(31, 33)..close(), hair);
    c.drawPath(Path()..moveTo(74, 34)..quadraticBezierTo(73, 42, 70, 44)..lineTo(69, 33)..close(), hair);

    // Cap: charcoal dome, mint button and badge, brim toward us.
    c.drawPath(_capDome, Paint()..color = _P.plate);
    c.drawPath(Path()..moveTo(50, 14)..quadraticBezierTo(50, 22, 50, 32), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = _P.plateRim);
    c.drawCircle(const Offset(50, 15.5), 2, Paint()..color = _P.mint);
    c.drawCircle(const Offset(50, 25), 4.2, Paint()..color = _P.mint);
    c.drawPath(
      Path()
        ..moveTo(48, 25.5)
        ..lineTo(50, 22.5)
        ..lineTo(52, 25.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _P.plate,
    );
    final brim = Path()
      ..moveTo(21, 33)
      ..quadraticBezierTo(50, 28, 79, 33)
      ..quadraticBezierTo(80, 37, 76, 37)
      ..quadraticBezierTo(50, 33, 24, 37)
      ..quadraticBezierTo(20, 37, 21, 33)
      ..close();
    c.drawPath(brim, Paint()..color = _P.plateLight);
    c.drawPath(Path()..moveTo(22, 33)..quadraticBezierTo(50, 28, 78, 33), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _P.mint);

  }

  void _coach(Canvas c, MascotPose p) {
    _brows(c, const Offset(40, 39.5), const Offset(60, 39.5), p, len: 8, width: 2.8, color: _P.hair);
    _eye(c, const Offset(40, 46.5), 5.6, 6.6, p, lid: _P.skin, outline: _P.skinShade);
    _eye(c, const Offset(60, 46.5), 5.6, 6.6, p, lid: _P.skin, outline: _P.skinShade);
    // Nose.
    c.drawPath(Path()..moveTo(49, 50)..quadraticBezierTo(47.5, 53.5, 50.5, 53.8), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = _P.skinShade);
    _blush(c, const Offset(33, 53), const Offset(67, 53), 7, 4, p.blush);
    _mouth(c, const Offset(50, 57.5), 12 * p.mouthWidth, p);

    const chin = Offset(-12, -9);
    _arm(c, const Offset(32, 69), -1, _hand(p.handL, chin, reach: 0.8, spread: 0.55), width: 5.5, color: _P.mint, outline: _P.mintDeep, handColor: _P.skin);
    _arm(c, const Offset(68, 69), 1, _hand(p.handR, chin, reach: 0.8, spread: 0.55), width: 5.5, color: _P.mint, outline: _P.mintDeep, handColor: _P.skin);
  }

  // ───────────────────────────── Concept C: robo-coach ─────────────────────────────

  static final _head = RRect.fromLTRBR(18, 14, 82, 64, const Radius.circular(17));
  static final _visor = RRect.fromLTRBR(25, 23, 75, 57, const Radius.circular(12));
  static final _torso = RRect.fromLTRBR(31, 63, 69, 92, const Radius.circular(11));

  static void _robotStatic(Canvas c) {
    final dark = Paint()..color = _P.visorEdge;
    c.drawRRect(RRect.fromLTRBR(37, 86, 46, 97, const Radius.circular(3)), dark);
    c.drawRRect(RRect.fromLTRBR(54, 86, 63, 97, const Radius.circular(3)), dark);

    final shellShader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [_P.shine, _P.shell, _P.shellShade],
      stops: [0, 0.35, 1],
    );
    c.drawRRect(_torso, Paint()..shader = shellShader.createShader(_torso.outerRect));
    c.drawRRect(_torso, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = _P.shellShade);
    // Chest light: a mint "heart" bar.
    c.drawRRect(RRect.fromLTRBR(42, 78, 58, 87, const Radius.circular(3)), Paint()..color = _P.visor);
    c.drawRRect(RRect.fromLTRBR(45, 81.5, 55, 83.5, const Radius.circular(1)), Paint()..color = _P.led);

    c.drawRect(const Rect.fromLTRB(45, 60, 55, 66), dark);

    // Ears and antenna.
    c.drawCircle(const Offset(17.5, 40), 5.5, Paint()..color = _P.mintShade);
    c.drawCircle(const Offset(82.5, 40), 5.5, Paint()..color = _P.mintShade);
    c.drawLine(const Offset(50, 15), const Offset(50, 6), Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = _P.steelShade);
    c.drawCircle(const Offset(50, 5), 4.2, Paint()..color = _P.ledGlow);
    c.drawCircle(const Offset(50, 5), 3.2, Paint()..color = _P.led);

    c.drawRRect(_head, Paint()..shader = shellShader.createShader(_head.outerRect));
    c.drawRRect(_head, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = _P.shellShade);
    c.drawRRect(_visor, Paint()..color = _P.visor);
    c.drawRRect(_visor, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = _P.visorEdge);

    // Lanyard and whistle (drawn over the neck).
    c.drawPath(
      Path()
        ..moveTo(39, 64)
        ..quadraticBezierTo(44, 72, 50, 73)
        ..quadraticBezierTo(56, 72, 61, 64),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = _P.coral,
    );
    c.drawRRect(RRect.fromLTRBR(48, 72, 57, 76.5, const Radius.circular(1.5)), Paint()..color = _P.steel);
    c.drawCircle(const Offset(48.5, 75.5), 2.8, Paint()..color = _P.steel);
    c.drawCircle(const Offset(48.5, 75.5), 1, Paint()..color = _P.steelShade);

  }

  void _robot(Canvas c, MascotPose p) {
    // LED face, clipped to the visor.
    c.save();
    c.clipRRect(_visor);
    c.drawPath(
      Path()
        ..moveTo(52, 23)
        ..lineTo(62, 23)
        ..lineTo(42, 57)
        ..lineTo(32, 57)
        ..close(),
      Paint()..color = _P.shine.withValues(alpha: 0.05),
    );
    final shift = Offset(p.pupilX * 3.5, p.pupilY * 2.5);
    _brows(c, const Offset(39, 30) + shift * 0.4, const Offset(61, 30) + shift * 0.4, p, len: 8, width: 2.6, color: _P.led);
    _ledEye(c, const Offset(39, 39) + shift, p);
    _ledEye(c, const Offset(61, 39) + shift, p);
    _blush(c, const Offset(30.5, 47), const Offset(69.5, 47), 6, 2.6, p.blush);
    _mouth(c, const Offset(50, 49) + shift * 0.3, 13 * p.mouthWidth, p, line: _P.led, fill: _P.mintDeep, tongue: null, teeth: false);
    c.restore();

    const chin = Offset(-12, -8);
    _arm(c, const Offset(32, 72), -1, _hand(p.handL, chin, reach: 0.75, spread: 0.7), width: 5, color: _P.shell, outline: _P.shellShade, handColor: _P.mint);
    _arm(c, const Offset(68, 72), 1, _hand(p.handR, chin, reach: 0.75, spread: 0.7), width: 5, color: _P.shell, outline: _P.shellShade, handColor: _P.mint);
  }

  void _ledEye(Canvas c, Offset ctr, MascotPose p) {
    final glow = Paint()
      ..color = _P.ledGlow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    final led = Paint()..color = _P.led;
    if (p.eyeOpen < 0.12) {
      final path = Path()
        ..moveTo(ctr.dx - 5, ctr.dy + 1)
        ..quadraticBezierTo(ctr.dx, ctr.dy + 4.5, ctr.dx + 5, ctr.dy + 1);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.6;
      c.drawPath(path, stroke..color = _P.led);
      return;
    }
    if (p.eyeHappy >= 0.5) {
      final path = Path()
        ..moveTo(ctr.dx - 5.5, ctr.dy + 2.5)
        ..quadraticBezierTo(ctr.dx, ctr.dy - 7, ctr.dx + 5.5, ctr.dy + 2.5);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.2;
      c.drawPath(path, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = _P.ledGlow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
      c.drawPath(path, stroke..color = _P.led);
      return;
    }
    final h = math.max(2.5, 15 * p.eyeOpen * (1 - p.eyeHappy * 0.5));
    final r = RRect.fromRectAndRadius(Rect.fromCenter(center: ctr + Offset(0, (15 - h) * 0.25), width: 10, height: h), const Radius.circular(5));
    c.drawRRect(r.inflate(1.5), glow);
    c.drawRRect(r, led);
    if (h > 6) c.drawCircle(ctr + Offset(-1.8, -h * 0.22), 1.4, Paint()..color = _P.shine.withValues(alpha: 0.85));
  }

  // ───────────────────────────── Shared parts ─────────────────────────────

  /// Hands pointing inward (negative x) bend toward the concept's own [chin] point.
  static Offset _hand(Offset h, Offset chin, {double reach = 1, double spread = 0}) {
    final k = (-h.dx / 22).clamp(0.0, 1.0);
    final base = Offset((math.max(h.dx, 0) + math.max(-h.dy, 0) * spread) * reach, h.dy * reach);
    return Offset.lerp(base, chin, k)!;
  }

  static void _eye(Canvas c, Offset ctr, double rx, double ry, MascotPose p, {required Color lid, required Color outline}) {
    final rect = Rect.fromCenter(center: ctr, width: rx * 2, height: ry * 2);
    if (p.eyeOpen < 0.08) {
      c.drawPath(
        Path()
          ..moveTo(ctr.dx - rx, ctr.dy)
          ..quadraticBezierTo(ctr.dx, ctr.dy + ry * 0.6, ctr.dx + rx, ctr.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2.6
          ..color = _P.ink,
      );
      return;
    }
    if (p.eyeHappy >= 0.7) {
      // Joy: closed "^" arcs.
      c.drawPath(
        Path()
          ..moveTo(ctr.dx - rx, ctr.dy + ry * 0.35)
          ..quadraticBezierTo(ctr.dx, ctr.dy - ry * 1.05, ctr.dx + rx, ctr.dy + ry * 0.35),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = math.max(2.6, rx * 0.42)
          ..color = _P.ink,
      );
      return;
    }
    final oval = Path()..addOval(rect);
    c.save();
    c.clipPath(oval);
    c.drawOval(rect, Paint()..color = _P.sclera);
    final pr = math.min(rx, ry) * 0.66;
    final pc = ctr + Offset(p.pupilX * rx * 0.36, p.pupilY * ry * 0.34);
    c.drawCircle(pc, pr, Paint()..color = _P.pupil);
    c.drawCircle(pc + Offset(-pr * 0.34, -pr * 0.38), pr * 0.36, Paint()..color = _P.shine);
    c.drawCircle(pc + Offset(pr * 0.38, pr * 0.34), pr * 0.14, Paint()..color = _P.shine);
    final lidPaint = Paint()..color = lid;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = _P.ink;
    if (p.eyeOpen < 0.97) {
      final y = rect.top + (1 - p.eyeOpen) * rect.height;
      final sag = ry * 0.3;
      final lidPath = Path()
        ..moveTo(rect.left - 1, rect.top - 1)
        ..lineTo(rect.right + 1, rect.top - 1)
        ..lineTo(rect.right + 1, y)
        ..quadraticBezierTo(ctr.dx, y + sag, rect.left - 1, y)
        ..close();
      c.drawPath(lidPath, lidPaint);
      c.drawPath(Path()..moveTo(rect.right + 1, y)..quadraticBezierTo(ctr.dx, y + sag, rect.left - 1, y), edge);
    }
    if (p.eyeHappy > 0.02) {
      final top = rect.bottom - p.eyeHappy * ry * 1.25;
      final k = ry * 0.55 * p.eyeHappy;
      final low = Path()
        ..moveTo(rect.left - 1, rect.bottom + 1)
        ..lineTo(rect.left - 1, top + k)
        ..quadraticBezierTo(ctr.dx, top - k, rect.right + 1, top + k)
        ..lineTo(rect.right + 1, rect.bottom + 1)
        ..close();
      c.drawPath(low, lidPaint);
    }
    c.restore();
    c.drawOval(rect, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = outline);
  }

  static void _brows(Canvas c, Offset l, Offset r, MascotPose p, {required double len, required double width, required Color color}) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = width
      ..color = color;
    for (final (ctr, side) in [(l, -1.0), (r, 1.0)]) {
      final y = ctr.dy - p.browY * 3.5 - (side > 0 ? p.browRaiseR * 4.5 : 0);
      final inner = Offset(ctr.dx - side * len / 2, y - p.browTilt * 2.8);
      final outer = Offset(ctr.dx + side * len / 2, y + p.browTilt * 1.2);
      final mid = Offset((inner.dx + outer.dx) / 2, (inner.dy + outer.dy) / 2 - 1.6);
      c.drawPath(Path()..moveTo(inner.dx, inner.dy)..quadraticBezierTo(mid.dx, mid.dy, outer.dx, outer.dy), paint);
    }
  }

  static void _blush(Canvas c, Offset l, Offset r, double w, double h, double amount) {
    if (amount <= 0.01) return;
    final paint = Paint()..color = _P.blush.withValues(alpha: _P.blush.a * amount);
    c.drawOval(Rect.fromCenter(center: l, width: w, height: h), paint);
    c.drawOval(Rect.fromCenter(center: r, width: w, height: h), paint);
  }

  static void _mouth(Canvas c, Offset ctr, double w, MascotPose p,
      {Color line = _P.ink, Color fill = _P.mouth, Color? tongue = _P.tongue, bool teeth = true}) {
    final s = p.smile, o = p.mouthOpen, k = p.mouthSkew;
    final left = Offset(ctr.dx - w / 2, ctr.dy - s * w * 0.2 + k * w * 0.12);
    final right = Offset(ctr.dx + w / 2, ctr.dy - s * w * 0.2 - k * w * 0.12);
    final upper = Offset(ctr.dx, ctr.dy + s * w * 0.2);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = math.max(1.8, w * 0.12)
      ..color = line;
    if (o < 0.06) {
      c.drawPath(Path()..moveTo(left.dx, left.dy)..quadraticBezierTo(upper.dx, upper.dy, right.dx, right.dy), stroke);
      return;
    }
    final lower = Offset(ctr.dx, upper.dy + o * w * 0.75 + math.max(s, 0) * w * 0.12);
    final path = Path()
      ..moveTo(left.dx, left.dy)
      ..quadraticBezierTo(upper.dx, upper.dy, right.dx, right.dy)
      ..quadraticBezierTo(lower.dx, lower.dy, left.dx, left.dy)
      ..close();
    c.drawPath(path, Paint()..color = fill);
    c.save();
    c.clipPath(path);
    if (tongue != null && o > 0.3) {
      c.drawCircle(Offset(ctr.dx, (upper.dy + lower.dy) / 2 + o * w * 0.38), w * 0.3, Paint()..color = tongue);
    }
    if (teeth && s > 0.5 && o > 0.4) {
      c.drawPath(
        Path()..moveTo(left.dx, left.dy)..quadraticBezierTo(upper.dx, upper.dy, right.dx, right.dy),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.16
          ..color = _P.sclera,
      );
    }
    c.restore();
    c.drawPath(path, stroke..strokeWidth = math.max(1.4, w * 0.08));
  }

  static void _arm(Canvas c, Offset shoulder, double side, Offset hand,
      {required double width, required Color color, required Color outline, Color? handColor}) {
    final h = shoulder + Offset(side * hand.dx, hand.dy);
    final mid = Offset((shoulder.dx + h.dx) / 2 + side * 3.5, (shoulder.dy + h.dy) / 2 + 2.5);
    final path = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, h.dx, h.dy);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    c.drawPath(path, base..strokeWidth = width + 2.6..color = outline);
    c.drawPath(path, base..strokeWidth = width..color = color);
    c.drawCircle(h, width * 0.85 + 1.3, Paint()..color = outline);
    c.drawCircle(h, width * 0.85, Paint()..color = handColor ?? color);
  }

  // ───────────────────────────── Effects ─────────────────────────────

  static void _rankGlow(Canvas c, Color color, double t) {
    final r = 50 + 3 * math.sin(t * 2 * math.pi);
    c.drawCircle(
      const Offset(50, 54),
      r,
      Paint()
        ..shader = RadialGradient(colors: [color.withValues(alpha: 0.55), color.withValues(alpha: 0)])
            .createShader(Rect.fromCircle(center: const Offset(50, 54), radius: r)),
    );
    final ray = Paint()
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.5);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 + t * math.pi / 6;
      final d = Offset(math.cos(a), math.sin(a));
      c.drawLine(const Offset(50, 54) + d * 40, const Offset(50, 54) + d * 49, ray);
    }
  }

  static void _star(Canvas c, Offset ctr, double r, Color color) {
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2 - math.pi / 2;
      final tip = ctr + Offset(math.cos(a), math.sin(a)) * r;
      final next = ctr + Offset(math.cos(a + math.pi / 2), math.sin(a + math.pi / 2)) * r;
      if (i == 0) path.moveTo(tip.dx, tip.dy);
      path.quadraticBezierTo(ctr.dx, ctr.dy, next.dx, next.dy);
    }
    path.close();
    c.drawPath(path, Paint()..color = color);
  }

  static void _sparks(Canvas c, double t, {Color color = _P.spark}) {
    const spots = [Offset(10, 18), Offset(90, 14), Offset(4, 48), Offset(96, 46), Offset(22, 4)];
    for (var i = 0; i < spots.length; i++) {
      final pulse = 0.55 + 0.45 * math.sin((t + i * 0.23) * 2 * math.pi);
      _star(c, spots[i], (i.isEven ? 6 : 4.5) * pulse, i == 3 ? _P.mint : color);
    }
  }

  static void _confetti(Canvas c, double t) {
    final rnd = math.Random(7);
    for (var i = 0; i < 22; i++) {
      final x = rnd.nextDouble() * 100;
      final y0 = rnd.nextDouble() * 60 - 10;
      final y = (y0 + t * 50) % 70 - 8;
      if (x > 22 && x < 78 && y > 24) continue; // keep the face clear
      final rot = rnd.nextDouble() * math.pi + t * 6 * (i.isEven ? 1 : -1);
      final color = _P.confetti[i % _P.confetti.length];
      c.save();
      c.translate(x, y);
      c.rotate(rot);
      if (i % 3 == 0) {
        c.drawCircle(Offset.zero, 1.6, Paint()..color = color);
      } else {
        c.drawRect(const Rect.fromLTWH(-2, -1, 4, 2.2), Paint()..color = color);
      }
      c.restore();
    }
  }

  static void _zzz(Canvas c, double t) {
    const zs = [(Offset(74, 22), 6.0), (Offset(84, 11), 8.0), (Offset(95, -1), 10.0)];
    for (var i = 0; i < zs.length; i++) {
      final (o, s) = zs[i];
      final a = ((math.sin((t - i * 0.2) * 2 * math.pi) + 1) / 2 * 0.6 + 0.4);
      final dy = -2 * t;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6 + i * 0.3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _P.zzz.withValues(alpha: a);
      c.drawPath(
        Path()
          ..moveTo(o.dx - s / 2, o.dy - s / 2 + dy)
          ..lineTo(o.dx + s / 2, o.dy - s / 2 + dy)
          ..lineTo(o.dx - s / 2, o.dy + s / 2 + dy)
          ..lineTo(o.dx + s / 2, o.dy + s / 2 + dy),
        paint,
      );
    }
  }

  static void _sweat(Canvas c, Offset o) {
    final x = o.dx, y = o.dy;
    final drop = Path()
      ..moveTo(x, y - 7)
      ..cubicTo(x + 1.5, y - 3, x + 4.5, y - 0.5, x + 4.5, y + 2.5)
      ..arcToPoint(Offset(x - 4.5, y + 2.5), radius: const Radius.circular(4.5))
      ..cubicTo(x - 4.5, y - 0.5, x - 1.5, y - 3, x, y - 7)
      ..close();
    c.drawPath(drop, Paint()..color = _P.sweat);
    c.drawCircle(Offset(x - 1.6, y + 1.8), 1.1, Paint()..color = _P.shine.withValues(alpha: 0.8));
  }

  static void _thought(Canvas c, double t) {
    final paint = Paint()..color = _P.zzz;
    const dots = [(Offset(80, 24), 2.0), (Offset(87, 15), 3.0), (Offset(94, 4), 4.4)];
    for (var i = 0; i < dots.length; i++) {
      final (o, r) = dots[i];
      final on = ((t * 3).floor() % 4) >= i;
      c.drawCircle(o, r, paint..color = _P.zzz.withValues(alpha: on ? 1 : 0.3));
    }
  }

  @override
  bool shouldRepaint(MascotPainter old) =>
      old.pose != pose || old.effectT != effectT || old.concept != concept || old.rankColor != rankColor || old.talk != talk;
}
