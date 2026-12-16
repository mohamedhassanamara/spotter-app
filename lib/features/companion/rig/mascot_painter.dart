import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Picture, PictureRecorder;

import 'package:flutter/rendering.dart';

import '../../../core/theme/mascot_palette.dart';
import 'mascot_pose.dart';
import 'mascot_shapes.dart';
import 'mascot_skins.dart';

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
    this.outfit = MascotOutfit.none,
  });

  final MascotConcept concept;
  final MascotPose pose;
  final double effectT;
  final Color rankColor;
  final double talk;

  /// Store cosmetics Spotter wears (drawn on the coach).
  final MascotOutfit outfit;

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

    // A special Spotter: its aura around the figure, and its own design of the character.
    final skin = MascotSkin.byId(outfit.skin);
    final look = skin?.look ?? RigLook.standard;
    skin?.paintBack(canvas, effectT);
    canvas.save();
    canvas.translate(50, 95 - p.lift);
    canvas.rotate(p.tilt);
    canvas.scale(1 - p.stretch * 0.6, 1 + p.stretch);
    canvas.translate(-50, -95);
    // Gear fits every character: drawn for the coach and moved onto the blob's and the robot's heads, necks and backs. On the
    // blob a special Spotter's own headgear wins over a hat; everywhere its clothes win over a premium pack's tank.
    final dressed = !outfit.isEmpty;
    final head = concept == MascotConcept.blob && skin != null ? null : outfit.head;
    if (dressed && outfit.back != null) _fit(canvas, concept, _GearSpot.back, () => _cape(canvas));
    canvas.drawPicture(_body(concept, skin, bareHead: head != null, bareNeck: outfit.neck != null));
    if (dressed) _wear(canvas, concept, MascotOutfit(head: head, neck: outfit.neck, back: outfit.back, top: outfit.top), withTop: skin == null, t: effectT);
    switch (concept) {
      case MascotConcept.blob:
        // The blob stays mint: a special Spotter is a costume it wears.
        _blob(canvas, p, RigLook.standard, sleeves: skin?.blobSleeves);
        skin?.blobFace(canvas);
      case MascotConcept.coach:
        _coach(canvas, p);
      case MascotConcept.robot:
        _robot(canvas, p, look);
    }
    if (dressed && outfit.wrists != null) _sweatbands(canvas, concept, p, look);
    canvas.restore();
    skin?.paintFront(canvas, effectT);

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
        _sweat(canvas, Offset(concept == MascotConcept.coach ? 33 : 20, (concept == MascotConcept.coach ? 21 : 22) + 3 * effectT));
      case MascotEffect.thought:
        _thought(canvas, effectT);
      case MascotEffect.none:
        break;
    }
    canvas.restore();
  }

  /// The parts that never move relative to the body (shell, gear, shading), recorded once per concept and replayed under
  /// the pose's transform every frame: only the face and arms are drawn live.
  static final _bodies = <(MascotConcept, MascotSkin?, bool, bool), Picture>{};

  /// [bareHead]: a hat replaces the blob's headband. [bareNeck]: a chain or medal replaces the whistle on its lanyard.
  static Picture _body(MascotConcept c, MascotSkin? skin, {bool bareHead = false, bool bareNeck = false}) => _bodies[(c, skin, bareHead, bareNeck)] ??= () {
        final rec = PictureRecorder();
        final canvas = Canvas(rec);
        final look = skin?.look ?? RigLook.standard;
        switch (c) {
          case MascotConcept.blob:
            _blobStatic(canvas, RigLook.standard, skin, bareHead: bareHead, bareNeck: bareNeck);
          case MascotConcept.coach:
            _coachStatic(canvas, look);
            skin?.coachFront(canvas);
          case MascotConcept.robot:
            _robotStatic(canvas, look, bareNeck: bareNeck);
            skin?.robotFront(canvas);
        }
        return rec.endRecording();
      }();

  // ───────────────────────────── Concept A: blob buddy ─────────────────────────────


  /// Legs, torso and head. A special Spotter dresses it: [skin]'s pieces behind the body, its outfit over the torso, its
  /// headgear in place of the headband.
  static void _blobStatic(Canvas c, RigLook l, MascotSkin? skin, {bool bareHead = false, bool bareNeck = false}) {
    skin?.blobBehind(c);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = l.bodyDeep;

    // Stubby legs and sneakers.
    final leg = Paint()..color = l.bodyShade;
    for (final x in [42.5, 57.5]) {
      final r = RRect.fromLTRBR(x - 5, 83, x + 5, 94, const Radius.circular(4));
      c.drawRRect(r, leg);
      c.drawRRect(r, stroke);
      final shoe = RRect.fromLTRBR(x - 7.5, 90.5, x + 6.5, 97, const Radius.circular(3.2));
      c.drawRRect(shoe, Paint()..color = skin?.blobShoes ?? _P.sclera);
      c.drawRRect(shoe, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _P.plateLight);
      c.drawRect(Rect.fromLTRB(x - 7.5, 95, x + 6.5, 97), Paint()..color = skin == null ? _P.coral : _P.plateLight);
    }

    // Torso, a lighter belly.
    c.drawPath(
      MascotShapes.blobTorso,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.body, l.bodyShade])
            .createShader(const Rect.fromLTRB(30, 58, 70, 87)),
    );
    c.drawOval(Rect.fromCenter(center: const Offset(50, 76), width: 22, height: 15), Paint()..color = l.bodyLight.withValues(alpha: 0.55));
    c.drawPath(MascotShapes.blobTorso, stroke);
    if (skin != null) {
      skin.blobOutfit(c);
    } else if (!bareNeck) {
      // Lanyard and whistle.
      final cord = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = _P.coral;
      c.drawPath(Path()..moveTo(41, 60)..quadraticBezierTo(43, 69, 50, 72.5), cord);
      c.drawPath(Path()..moveTo(59, 60)..quadraticBezierTo(57, 69, 50, 72.5), cord);
      c.drawRRect(RRect.fromLTRBR(46.5, 71.5, 54.5, 76.5, const Radius.circular(2)), Paint()..color = _P.steel);
      c.drawCircle(const Offset(52.5, 74), 1.2, Paint()..color = _P.steelShade);
    }

    // Head.
    c.drawPath(
      MascotShapes.blobHead,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [l.bodyLight, l.body, l.bodyShade],
          stops: const [0, 0.45, 1],
        ).createShader(const Rect.fromLTRB(15, 10, 85, 65)),
    );
    c.drawPath(MascotShapes.blobHead, stroke..strokeWidth = 1.4);
    c.drawOval(Rect.fromCenter(center: const Offset(26, 30), width: 6, height: 10), Paint()..color = _P.shine.withValues(alpha: 0.3));

    if (skin != null) {
      skin.blobHeadgear(c);
      return;
    }
    if (bareHead) return;
    // Headband round the head, the knot on the right.
    c.save();
    c.clipPath(MascotShapes.blobHead);
    final band = Path()
      ..moveTo(6, 24)
      ..quadraticBezierTo(50, 8, 94, 24);
    c.drawPath(band, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8.5
      ..color = _P.coral);
    c.drawPath(band, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = _P.stripe);
    c.restore();
    final tails = Paint()..color = _P.coralShade;
    c.drawPath(Path()..moveTo(82, 17)..lineTo(95, 11)..quadraticBezierTo(95, 17, 92, 20)..close(), tails);
    c.drawPath(Path()..moveTo(82, 21)..lineTo(94, 26)..quadraticBezierTo(91, 30, 88, 29)..close(), tails);
    c.drawCircle(const Offset(83, 20), 3.4, Paint()..color = _P.coral);
  }

  void _blob(Canvas c, MascotPose p, RigLook l, {(Color, Color, Color)? sleeves}) {
    _brows(c, const Offset(38, 27), const Offset(62, 27), p, len: 9, width: 3.2, color: l.brow);
    _eye(c, const Offset(38, 39), 7, 8.5, p, lid: l.body, outline: l.bodyDeep, ink: l.brow);
    _eye(c, const Offset(62, 39), 7, 8.5, p, lid: l.body, outline: l.bodyDeep, ink: l.brow);
    _blush(c, const Offset(26, 49), const Offset(74, 49), 8, 4.5, p.blush);
    _mouth(c, const Offset(50, 52), 14 * p.mouthWidth, p, line: l.line);

    const chin = Offset(-17, -10);
    final (arm, edge, hand) = sleeves ?? (l.body, l.bodyDeep, l.body);
    for (final (shoulder, side, h) in [(const Offset(33.5, 66), -1.0, p.handL), (const Offset(66.5, 66), 1.0, p.handR)]) {
      _arm(c, shoulder, side, _hand(h, chin, reach: 0.8, spread: 0.4), width: 5.6, color: arm, outline: edge, handColor: hand);
    }
  }

  // ───────────────────────────── Concept B: gym coach ─────────────────────────────
  // Adult proportions (head about a third of the height): square stubbled jaw, short fade, broad shoulders and a V-taper,
  // mint tank top, whistle on a lanyard, lifting gloves.


  static void _coachStatic(Canvas c, RigLook l) {
    // Calves, socks, trainers.
    final leg = Paint()..color = _P.skin;
    c.drawRRect(RRect.fromLTRBR(39.5, 84, 47, 94, const Radius.circular(3)), leg);
    c.drawRRect(RRect.fromLTRBR(53, 84, 60.5, 94, const Radius.circular(3)), leg);
    final sock = Paint()..color = _P.sclera;
    c.drawRect(const Rect.fromLTRB(39.5, 90.5, 47, 94), sock);
    c.drawRect(const Rect.fromLTRB(53, 90.5, 60.5, 94), sock);
    for (final x in [43.0, 57.0]) {
      c.drawRRect(RRect.fromLTRBR(x - 6.5, 92.5, x + 6, 98, const Radius.circular(3)), Paint()..color = _P.plate);
      c.drawRect(Rect.fromLTRB(x - 6.5, 96.5, x + 6, 98), Paint()..color = l.top);
    }

    // Shorts.
    final shorts = Path()
      ..moveTo(37.5, 75)
      ..lineTo(62.5, 75)
      ..lineTo(64.5, 87)
      ..lineTo(51.5, 87)
      ..lineTo(50, 81)
      ..lineTo(48.5, 87)
      ..lineTo(35.5, 87)
      ..close();
    c.drawPath(shorts, Paint()..color = _P.plate);
    c.drawLine(const Offset(37.5, 76.5), const Offset(62.5, 76.5), Paint()
      ..strokeWidth = 1.6
      ..color = _P.plateLight);
    final side = Paint()
      ..strokeWidth = 1.2
      ..color = l.top;
    c.drawLine(const Offset(37.2, 78), const Offset(36, 86.5), side);
    c.drawLine(const Offset(62.8, 78), const Offset(64, 86.5), side);

    // Neck, traps and delts (skin), then the tank top over them.
    final skin = Paint()..color = _P.skin;
    c.drawPath(
      Path()
        ..moveTo(44, 38)
        ..lineTo(56, 38)
        ..lineTo(57, 45.5)
        ..quadraticBezierTo(66, 47, 71, 51)
        ..lineTo(69, 60)
        ..lineTo(31, 60)
        ..lineTo(29, 51)
        ..quadraticBezierTo(34, 47, 43, 45.5)
        ..close(),
      skin,
    );
    final delt = Paint()..color = _P.skinShade;
    c.drawCircle(const Offset(29.5, 54.5), 7.4, delt);
    c.drawCircle(const Offset(70.5, 54.5), 7.4, delt);
    c.drawCircle(const Offset(29.5, 54.5), 6.4, skin);
    c.drawCircle(const Offset(70.5, 54.5), 6.4, skin);
    c.drawPath(Path()..moveTo(46, 42)..quadraticBezierTo(50, 44, 54, 42), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _P.skinShade);

    c.drawPath(
      MascotShapes.tank,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.topLight, l.top, l.topShade], stops: const [0, 0.35, 1])
            .createShader(const Rect.fromLTRB(31, 46, 69, 77)),
    );
    c.drawPath(MascotShapes.tank, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = l.topDeep);
    // Chest and abs, a hint through the fabric.
    final fold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round
      ..color = l.topShade;
    c.drawPath(Path()..moveTo(38, 61)..quadraticBezierTo(44, 64.5, 49.5, 62), fold);
    c.drawPath(Path()..moveTo(62, 61)..quadraticBezierTo(56, 64.5, 50.5, 62), fold);
    c.drawLine(const Offset(50, 63), const Offset(50, 74), fold);
    // Lanyard and whistle.
    final cord = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = l.gear;
    c.drawPath(Path()..moveTo(44.5, 45)..quadraticBezierTo(45.5, 55, 50, 59.5), cord);
    c.drawPath(Path()..moveTo(55.5, 45)..quadraticBezierTo(54.5, 55, 50, 59.5), cord);
    c.drawRRect(RRect.fromLTRBR(47.5, 59, 53.5, 63, const Radius.circular(2)), Paint()..color = _P.steel);
    c.drawCircle(const Offset(52, 61), 1, Paint()..color = _P.steelShade);

    // Ears, head, stubble, short fade.
    for (final x in [36.8, 63.2]) {
      c.drawOval(Rect.fromCenter(center: Offset(x, 28), width: 4.6, height: 7), Paint()..color = _P.skinShade);
    }
    c.drawPath(
      MascotShapes.coachHead,
      Paint()
        ..shader = const RadialGradient(center: Alignment(-0.3, -0.3), radius: 0.95, colors: [_P.skinLight, _P.skin, _P.skinShade], stops: [0, 0.6, 1])
            .createShader(const Rect.fromLTRB(36.5, 11.5, 63.5, 43)),
    );
    c.save();
    c.clipPath(MascotShapes.coachHead);
    c.drawPath(
      Path()
        ..moveTo(36, 31)
        ..cubicTo(38, 40, 43, 44, 50, 44)
        ..cubicTo(57, 44, 62, 40, 64, 31)
        ..lineTo(64, 45)
        ..lineTo(36, 45)
        ..close(),
      Paint()..color = _P.hair.withValues(alpha: 0.22),
    );
    // Fade: dark on top, lighter down the sides.
    c.drawPath(
      Path()
        ..moveTo(36, 26)
        ..cubicTo(36, 10, 64, 10, 64, 26)
        ..lineTo(62, 24.5)
        ..cubicTo(60, 18.5, 55, 17.5, 50, 18)
        ..cubicTo(45, 17.5, 40, 18.5, 38, 24.5)
        ..close(),
      Paint()..color = _P.hair,
    );
    c.drawRect(const Rect.fromLTRB(36, 22, 38.6, 30), Paint()..color = _P.hair.withValues(alpha: 0.45));
    c.drawRect(const Rect.fromLTRB(61.4, 22, 64, 30), Paint()..color = _P.hair.withValues(alpha: 0.45));
    c.restore();
    // A little height at the front.
    c.drawPath(Path()..moveTo(41, 15.5)..quadraticBezierTo(48, 9.5, 58, 13)..quadraticBezierTo(50, 12.5, 44, 17)..close(), Paint()..color = _P.hair);
  }

  void _coach(Canvas c, MascotPose p) {
    _brows(c, const Offset(44.3, 23.6), const Offset(55.7, 23.6), p, len: 6.4, width: 2.2, color: _P.hair);
    _eye(c, const Offset(44.3, 27.8), 2.7, 3, p, lid: _P.skin, outline: _P.skinShade);
    _eye(c, const Offset(55.7, 27.8), 2.7, 3, p, lid: _P.skin, outline: _P.skinShade);
    c.drawPath(Path()..moveTo(50, 28.5)..lineTo(48.8, 33)..lineTo(50.6, 33.4), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _P.skinShade);
    _blush(c, const Offset(41.5, 33), const Offset(58.5, 33), 4.5, 2.4, p.blush * 0.6);
    _mouth(c, const Offset(50, 37.3), 8.5 * p.mouthWidth, p);

    const chin = Offset(-14, -9.5);
    for (final (shoulder, side, hand) in [(const Offset(29.5, 55), -1.0, p.handL), (const Offset(70.5, 55), 1.0, p.handR)]) {
      _arm(c, shoulder, side, _hand(hand, chin, reach: 1.25, spread: 0.3),
          width: 6.6, color: _P.skin, outline: _P.skinShade, handColor: _P.plate, bulge: 1.35);
    }
  }

  // ───────────────────────────── Concept C: robo-coach ─────────────────────────────


  static void _robotStatic(Canvas c, RigLook l, {bool bareNeck = false}) {
    final dark = Paint()..color = _P.visorEdge;
    c.drawRRect(RRect.fromLTRBR(37, 86, 46, 97, const Radius.circular(3)), dark);
    c.drawRRect(RRect.fromLTRBR(54, 86, 63, 97, const Radius.circular(3)), dark);

    final shellShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [l.shellShine, l.shell, l.shellShade],
      stops: const [0, 0.35, 1],
    );
    c.drawRRect(MascotShapes.robotTorso, Paint()..shader = shellShader.createShader(MascotShapes.robotTorso.outerRect));
    c.drawRRect(MascotShapes.robotTorso, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = l.shellShade);
    // Chest light: a mint "heart" bar.
    c.drawRRect(RRect.fromLTRBR(42, 78, 58, 87, const Radius.circular(3)), Paint()..color = _P.visor);
    c.drawRRect(RRect.fromLTRBR(45, 81.5, 55, 83.5, const Radius.circular(1)), Paint()..color = l.led);

    c.drawRect(const Rect.fromLTRB(45, 60, 55, 66), dark);

    // Ears and antenna.
    c.drawCircle(const Offset(17.5, 40), 5.5, Paint()..color = l.bodyShade);
    c.drawCircle(const Offset(82.5, 40), 5.5, Paint()..color = l.bodyShade);
    c.drawLine(const Offset(50, 15), const Offset(50, 6), Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = _P.steelShade);
    c.drawCircle(const Offset(50, 5), 4.2, Paint()..color = l.ledGlow);
    c.drawCircle(const Offset(50, 5), 3.2, Paint()..color = l.led);

    c.drawRRect(MascotShapes.robotHead, Paint()..shader = shellShader.createShader(MascotShapes.robotHead.outerRect));
    c.drawRRect(MascotShapes.robotHead, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = l.shellShade);
    c.drawRRect(MascotShapes.robotVisor, Paint()..color = _P.visor);
    c.drawRRect(MascotShapes.robotVisor, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = _P.visorEdge);

    if (bareNeck) return;
    // Lanyard and whistle (drawn over the neck).
    c.drawPath(
      Path()
        ..moveTo(39, 64)
        ..quadraticBezierTo(44, 72, 50, 73)
        ..quadraticBezierTo(56, 72, 61, 64),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = l.gear,
    );
    c.drawRRect(RRect.fromLTRBR(48, 72, 57, 76.5, const Radius.circular(1.5)), Paint()..color = _P.steel);
    c.drawCircle(const Offset(48.5, 75.5), 2.8, Paint()..color = _P.steel);
    c.drawCircle(const Offset(48.5, 75.5), 1, Paint()..color = _P.steelShade);

  }

  void _robot(Canvas c, MascotPose p, RigLook l) {
    // LED face, clipped to the visor.
    c.save();
    c.clipRRect(MascotShapes.robotVisor);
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
    _brows(c, const Offset(39, 30) + shift * 0.4, const Offset(61, 30) + shift * 0.4, p, len: 8, width: 2.6, color: l.led);
    _ledEye(c, const Offset(39, 39) + shift, p, l);
    _ledEye(c, const Offset(61, 39) + shift, p, l);
    _blush(c, const Offset(30.5, 47), const Offset(69.5, 47), 6, 2.6, p.blush);
    _mouth(c, const Offset(50, 49) + shift * 0.3, 13 * p.mouthWidth, p, line: l.led, fill: l.bodyDeep, tongue: null, teeth: false);
    c.restore();

    const chin = Offset(-12, -8);
    _arm(c, const Offset(32, 72), -1, _hand(p.handL, chin, reach: 0.75, spread: 0.7), width: 5, color: l.shell, outline: l.shellShade, handColor: l.body);
    _arm(c, const Offset(68, 72), 1, _hand(p.handR, chin, reach: 0.75, spread: 0.7), width: 5, color: l.shell, outline: l.shellShade, handColor: l.body);
  }

  void _ledEye(Canvas c, Offset ctr, MascotPose p, RigLook l) {
    final glow = Paint()
      ..color = l.ledGlow
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
    final led = Paint()..color = l.led;
    if (p.eyeOpen < 0.12) {
      final path = Path()
        ..moveTo(ctr.dx - 5, ctr.dy + 1)
        ..quadraticBezierTo(ctr.dx, ctr.dy + 4.5, ctr.dx + 5, ctr.dy + 1);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 2.6;
      c.drawPath(path, stroke..color = l.led);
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
        ..color = l.ledGlow
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
      c.drawPath(path, stroke..color = l.led);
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

  static void _eye(Canvas c, Offset ctr, double rx, double ry, MascotPose p, {required Color lid, required Color outline, Color ink = _P.ink}) {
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
          ..color = ink,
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
          ..color = ink,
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

  /// An arm from [shoulder] to [hand]; [bulge] > 0 adds a biceps (its radius as a fraction of the width).
  static void _arm(Canvas c, Offset shoulder, double side, Offset hand,
      {required double width, required Color color, required Color outline, Color? handColor, double bulge = 0}) {
    final h = shoulder + Offset(side * hand.dx, hand.dy);
    final mid = Offset((shoulder.dx + h.dx) / 2 + side * 3.5, (shoulder.dy + h.dy) / 2 + 2.5);
    final path = Path()
      ..moveTo(shoulder.dx, shoulder.dy)
      ..quadraticBezierTo(mid.dx, mid.dy, h.dx, h.dy);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    // The biceps sits a third of the way down the upper curve.
    const t = 0.33;
    final b = shoulder * ((1 - t) * (1 - t)) + mid * (2 * t * (1 - t)) + h * (t * t);
    final br = width * bulge / 2;
    c.drawPath(path, base..strokeWidth = width + 2.6..color = outline);
    if (bulge > 0) c.drawCircle(b, br + 1.3, Paint()..color = outline);
    c.drawPath(path, base..strokeWidth = width..color = color);
    if (bulge > 0) c.drawCircle(b, br, Paint()..color = color);
    c.drawCircle(h, width * 0.85 + 1.3, Paint()..color = outline);
    c.drawCircle(h, width * 0.85, Paint()..color = handColor ?? color);
  }

  // ───────────────────────────── Store cosmetics (coach) ─────────────────────────────

  /// The cape, behind the body: from the shoulders to the calves, with a gold clasp.
  static void _cape(Canvas c) {
    final cape = Path()
      ..moveTo(33, 47)
      ..lineTo(67, 47)
      ..quadraticBezierTo(76, 70, 79, 93)
      ..quadraticBezierTo(50, 97, 21, 93)
      ..quadraticBezierTo(24, 70, 33, 47)
      ..close();
    c.drawPath(
      cape,
      Paint()
        ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_P.capeRed, _P.capeShade])
            .createShader(const Rect.fromLTRB(21, 47, 79, 95)),
    );
    c.drawPath(cape, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = _P.capeShade);
  }

  /// Moves the coach-sized gear drawn by [draw] onto [concept]'s [spot]: the coach wears it as drawn; the blob's big round head
  /// and the robot's wide one get it widened, their necks and backs lower down.
  static void _fit(Canvas c, MascotConcept concept, _GearSpot spot, void Function() draw) {
    if (concept == MascotConcept.coach) return draw();
    final (Offset from, Offset to, double sx, double sy) = switch ((concept, spot)) {
      (MascotConcept.blob, _GearSpot.head) => (const Offset(50, 21), const Offset(50, 21.5), 1.85, 1.4),
      (MascotConcept.robot, _GearSpot.head) => (const Offset(50, 21), const Offset(50, 19), 1.9, 1.15),
      (MascotConcept.blob, _GearSpot.neck) => (const Offset(50, 45.5), const Offset(50, 59), 1.2, 1.2),
      (MascotConcept.robot, _GearSpot.neck) => (const Offset(50, 45.5), const Offset(50, 63.5), 1.4, 1.35),
      (MascotConcept.blob, _GearSpot.back) => (const Offset(50, 47), const Offset(50, 59), 1.15, 0.78),
      (MascotConcept.robot, _GearSpot.back) => (const Offset(50, 47), const Offset(50, 63), 1.12, 0.7),
      _ => (Offset.zero, Offset.zero, 1.0, 1.0),
    };
    c.save();
    c.translate(to.dx, to.dy);
    c.scale(sx, sy);
    c.translate(-from.dx, -from.dy);
    draw();
    c.restore();
  }

  /// Everything worn over the body picture: a premium tank, the neck piece, the headwear, the cape's clasps.
  static void _wear(Canvas c, MascotConcept k, MascotOutfit o, {bool withTop = true, double t = 0}) {
    if (withTop && o.top != null) _tankTop(c, o.top!, k);
    if (o.back != null) {
      _fit(c, k, _GearSpot.back, () {
        for (final x in [37.0, 63.0]) {
          c.drawCircle(Offset(x, 48.5), 2.2, Paint()..color = _P.gold);
          c.drawCircle(Offset(x - 0.6, 47.9), 0.8, Paint()..color = _P.goldLight);
        }
      });
    }
    switch (o.neck) {
      case null:
        break;
      case 'cos:medal':
        _fit(c, k, _GearSpot.neck, () => _medal(c));
      default:
        _fit(c, k, _GearSpot.neck, () => _chain(c));
    }
    switch (o.head) {
      case 'cos:headband_classic':
        _headband(c, k);
      case 'cos:cap':
        _fit(c, k, _GearSpot.head, () => _cap(c));
      case 'cos:santa_hat':
        _fit(c, k, _GearSpot.head, () => _santaHat(c));
      case 'cos:beanie':
        _fit(c, k, _GearSpot.head, () => _beanie(c));
      case 'cos:storm_crown':
        _fit(c, k, _GearSpot.head, () => _stormCrown(c, t));
      default:
        break;
    }
  }

  static void _tankTop(Canvas c, String id, MascotConcept k) {
    final (List<Color> fill, Color edge, Color trim) = switch (id) {
      'top_neon' => (const [_P.neonPink, _P.neonViolet], _P.neonViolet, _P.neonCyan),
      'top_gold' => (const [_P.tankBlack, _P.tankBlackShade], _P.tankBlackShade, _P.gold),
      _ => (const [_P.ironTank, _P.ironTankShade], _P.ironTankShade, _P.steel),
    };
    if (k != MascotConcept.coach) {
      // The blob's torso, or a tabard over the robot's plating with its chest light showing through.
      final shape = k == MascotConcept.blob ? MascotShapes.blobTorso : (Path()..addRRect(RRect.fromLTRBR(33.5, 65.5, 66.5, 90, const Radius.circular(9))));
      final top = k == MascotConcept.blob ? 58.0 : 65.5;
      c.drawPath(shape, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fill).createShader(Rect.fromLTRB(30, top, 70, 90)));
      c.drawPath(shape, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = edge);
      final trimPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = trim;
      c.drawPath(Path()..moveTo(42, top + 0.5)..quadraticBezierTo(50, top + 9, 58, top + 0.5), trimPaint);
      c.drawLine(Offset(35, k == MascotConcept.blob ? 84 : 87), Offset(65, k == MascotConcept.blob ? 84 : 87), trimPaint);
      if (k == MascotConcept.robot) {
        c.drawRRect(RRect.fromLTRBR(42, 78, 58, 87, const Radius.circular(3)), Paint()..color = _P.visor);
        c.drawRRect(RRect.fromLTRBR(45, 81.5, 55, 83.5, const Radius.circular(1)), Paint()..color = trim);
      }
      return;
    }
    c.drawPath(
      MascotShapes.tank,
      Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: fill).createShader(const Rect.fromLTRB(31, 46, 69, 77)),
    );
    c.drawPath(MascotShapes.tank, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = edge);
    // Trim along the neckline and the hem.
    final trimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3
      ..color = trim;
    c.drawPath(Path()..moveTo(41, 47)..quadraticBezierTo(50, 57.5, 59, 47), trimPaint);
    c.drawLine(const Offset(38.5, 75.5), const Offset(61.5, 75.5), trimPaint);
    // The whistle and its cord again, over the new fabric.
    final cord = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = trim;
    c.drawPath(Path()..moveTo(44.5, 45)..quadraticBezierTo(45.5, 55, 50, 59.5), cord);
    c.drawPath(Path()..moveTo(55.5, 45)..quadraticBezierTo(54.5, 55, 50, 59.5), cord);
    c.drawRRect(RRect.fromLTRBR(47.5, 59, 53.5, 63, const Radius.circular(2)), Paint()..color = _P.steel);
  }

  static void _chain(Canvas c) {
    final chain = Path()
      ..moveTo(42.5, 45.5)
      ..quadraticBezierTo(50, 58, 57.5, 45.5);
    c.drawPath(chain, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = _P.goldShade);
    c.drawPath(chain, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = _P.gold);
    // Links: small bright dots along the chain.
    for (final m in chain.computeMetrics()) {
      for (var d = 1.5; d < m.length; d += 2.6) {
        final t = m.getTangentForOffset(d);
        if (t != null) c.drawCircle(t.position, 0.45, Paint()..color = _P.goldLight);
      }
    }
    // Pendant: a small plate.
    c.drawCircle(const Offset(50, 53.5), 2.6, Paint()..color = _P.goldShade);
    c.drawCircle(const Offset(50, 53.5), 2, Paint()..color = _P.gold);
    c.drawCircle(const Offset(50, 53.5), 0.8, Paint()..color = _P.goldShade);
  }

  /// The classic headband: old-school white terry with two coral stripes, no knot (so it never looks like the blob's own
  /// coral band). Round the coach's brow, the blob's big head, the robot's helm.
  static void _headband(Canvas c, MascotConcept k) {
    final (Path clip, Path band, double width) = switch (k) {
      MascotConcept.coach => (MascotShapes.coachHead, Path()..moveTo(35, 21.5)..quadraticBezierTo(50, 16, 65, 21.5), 4.6),
      MascotConcept.blob => (MascotShapes.blobHead, Path()..moveTo(6, 24)..quadraticBezierTo(50, 8, 94, 24), 9.5),
      MascotConcept.robot => (Path()..addRRect(MascotShapes.robotHead), Path()..moveTo(14, 21)..quadraticBezierTo(50, 12, 86, 21), 7),
    };
    Paint line(double w, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = color;
    c.save();
    c.clipPath(clip);
    c.drawPath(band, line(width + 1.2, _P.terryShade));
    c.drawPath(band, line(width, _P.terry));
    // Two stripes, a third of the way in from each edge.
    for (final off in [-width * 0.2, width * 0.2]) {
      final m = Float64List(16)
        ..[0] = 1
        ..[5] = 1
        ..[10] = 1
        ..[15] = 1
        ..[13] = off;
      c.drawPath(band.transform(m), line(width * 0.16, _P.coral));
    }
    // Terry texture: short ribs across the band.
    for (final metric in band.computeMetrics()) {
      for (var d = 2.0; d < metric.length; d += width * 0.45) {
        final tan = metric.getTangentForOffset(d);
        if (tan == null) continue;
        final n = Offset(-tan.vector.dy, tan.vector.dx) * (width * 0.42);
        c.drawLine(tan.position - n, tan.position + n, line(0.35, _P.terryShade));
      }
    }
    c.restore();
  }

  /// A gold medal on a two-colour ribbon, in place of the whistle.
  static void _medal(Canvas c) {
    for (final (from, color) in const [(Offset(42.5, 45), _P.medalRibbon), (Offset(57.5, 45), _P.medalRibbonAlt)]) {
      c.drawPath(
        Path()
          ..moveTo(from.dx - 2, from.dy)
          ..lineTo(from.dx + 2, from.dy)
          ..lineTo(50 + (from.dx - 50) * 0.12 + 1.6, 56)
          ..lineTo(50 + (from.dx - 50) * 0.12 - 1.6, 56)
          ..close(),
        Paint()..color = color,
      );
    }
    c.drawCircle(const Offset(50, 59), 4.6, Paint()..color = _P.goldShade);
    c.drawCircle(const Offset(50, 59), 3.9, Paint()..shader = const RadialGradient(colors: [_P.goldLight, _P.gold]).createShader(Rect.fromCircle(center: const Offset(48.8, 57.8), radius: 4)));
    MascotSkin.twinkle(c, const Offset(50, 59), 2.4, _P.goldShade);
  }

  /// The mythic storm crown: storm-gold points, a sky-blue gem, a glow that breathes and a spark that runs along the points.
  static void _stormCrown(Canvas c, double t) {
    final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
    c.drawCircle(const Offset(50, 12), 17, Paint()..shader = RadialGradient(colors: [_P.boltGlow.withValues(alpha: 0.35 + 0.3 * pulse), _P.boltGlow.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: const Offset(50, 12), radius: 17)));
    const pts = [Offset(35, 22.5), Offset(34, 9), Offset(40.5, 15), Offset(44, 6), Offset(50, 0.5), Offset(56, 6), Offset(59.5, 15), Offset(66, 9), Offset(65, 22.5)];
    final crown = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final q in pts.skip(1)) {
      crown.lineTo(q.dx, q.dy);
    }
    crown
      ..quadraticBezierTo(50, 18.5, 35, 22.5)
      ..close();
    c.drawPath(crown, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_P.stormGoldLight, _P.stormGold, _P.stormGoldDeep], stops: [0, 0.5, 1]).createShader(const Rect.fromLTRB(34, 0, 66, 23)));
    c.drawPath(crown, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = _P.stormGoldDeep);
    // The gem, and the band's small stones.
    final gem = Path()..moveTo(50, 11.5)..lineTo(53, 15.5)..lineTo(50, 19.5)..lineTo(47, 15.5)..close();
    c.drawPath(gem, Paint()..color = _P.stormGem);
    c.drawPath(Path()..moveTo(50, 11.5)..lineTo(51.5, 15.5)..lineTo(50, 19.5), Paint()..color = _P.bolt.withValues(alpha: 0.6));
    for (final x in [40.0, 60.0]) {
      c.drawCircle(Offset(x, 19.2), 1.3, Paint()..color = _P.stormGem);
    }
    // A spark hopping from point to point.
    const tips = [Offset(34, 9), Offset(44, 6), Offset(50, 0.5), Offset(56, 6), Offset(66, 9)];
    final i = (t * tips.length).floor() % tips.length;
    final f = (t * tips.length) % 1;
    MascotSkin.twinkle(c, tips[i], 4.2 * math.sin(f * math.pi), _P.bolt);
  }

  static void _cap(Canvas c) {
    final dome = Path()
      ..moveTo(35.8, 22)
      ..cubicTo(35.5, 7, 64.5, 7, 64.2, 22)
      ..quadraticBezierTo(50, 18.5, 35.8, 22)
      ..close();
    c.drawPath(dome, Paint()..color = _P.capBlue);
    c.drawPath(Path()..moveTo(50, 10)..lineTo(50, 19.5), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.7
      ..color = _P.capShade);
    // Brim, facing the viewer: a flat ellipse under the dome.
    c.drawOval(Rect.fromCenter(center: const Offset(50, 21.2), width: 31, height: 4.6), Paint()..color = _P.capShade);
    c.drawCircle(const Offset(50, 9.6), 1.2, Paint()..color = _P.capShade);
    c.drawPath(Path()..moveTo(41, 15)..quadraticBezierTo(50, 11.5, 59, 15), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = _P.coral);
  }

  static void _santaHat(Canvas c) {
    final hat = Path()
      ..moveTo(36, 20)
      ..cubicTo(38, 6, 56, 2, 70, 9)
      ..quadraticBezierTo(66, 12, 64, 20)
      ..close();
    c.drawPath(
      hat,
      Paint()..shader = const LinearGradient(colors: [_P.santaRed, _P.santaShade]).createShader(const Rect.fromLTRB(36, 2, 70, 20)),
    );
    c.drawRRect(RRect.fromLTRBR(34.5, 17.5, 65.5, 23, const Radius.circular(2.8)), Paint()..color = _P.fur);
    c.drawCircle(const Offset(70.5, 9.5), 3.3, Paint()..color = _P.fur);
  }

  static void _beanie(Canvas c) {
    final dome = Path()
      ..moveTo(36, 21)
      ..cubicTo(35, 5, 65, 5, 64, 21)
      ..close();
    c.drawPath(dome, Paint()..color = _P.beanie);
    final rib = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6
      ..color = _P.beanieShade;
    for (var x = 40.0; x <= 60; x += 4) {
      c.drawLine(Offset(x, 10 + (x - 50).abs() * 0.25), Offset(x, 18), rib);
    }
    c.drawRRect(RRect.fromLTRBR(35, 17, 65, 23.5, const Radius.circular(2.5)), Paint()..color = _P.beanieShade);
    c.drawCircle(const Offset(50, 6), 3, Paint()..color = _P.fur);
  }

  /// Sweatbands just above each hand, along the forearm, on whichever character (each with its own arms).
  void _sweatbands(Canvas c, MascotConcept k, MascotPose p, RigLook l) {
    final (Offset chin, Offset left, Offset right, double reach, double spread, double width) = switch (k) {
      MascotConcept.coach => (const Offset(-14, -9.5), const Offset(29.5, 55), const Offset(70.5, 55), 1.25, 0.3, 6.6),
      MascotConcept.blob => (const Offset(-17, -10), const Offset(33.5, 66), const Offset(66.5, 66), 0.8, 0.4, 5.6),
      MascotConcept.robot => (const Offset(-12, -8), const Offset(32, 72), const Offset(68, 72), 0.75, 0.7, 5.0),
    };
    final gear = k == MascotConcept.coach ? l.gear : _P.coral;
    final gearShade = k == MascotConcept.coach ? l.gearShade : _P.coralShade;
    for (final (shoulder, side, hand) in [(left, -1.0, p.handL), (right, 1.0, p.handR)]) {
      final rel = _hand(hand, chin, reach: reach, spread: spread);
      final h = shoulder + Offset(side * rel.dx, rel.dy);
      final mid = Offset((shoulder.dx + h.dx) / 2 + side * 3.5, (shoulder.dy + h.dy) / 2 + 2.5);
      final dir = mid - h;
      final n = dir / math.max(0.001, dir.distance);
      final a = h + n * (width * 0.8), b = h + n * (width * 1.28);
      c.drawLine(a, b, Paint()
        ..strokeWidth = width * 1.28
        ..strokeCap = StrokeCap.butt
        ..color = gearShade);
      c.drawLine(a, b, Paint()
        ..strokeWidth = width * 1.12
        ..strokeCap = StrokeCap.butt
        ..color = gear);
      final s1 = a + (b - a) * 0.5;
      c.drawLine(s1 - Offset(-n.dy, n.dx) * (width * 0.55), s1 + Offset(-n.dy, n.dx) * (width * 0.55), Paint()
        ..strokeWidth = 0.8
        ..color = l.stripe);
    }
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
      old.pose != pose || old.effectT != effectT || old.concept != concept || old.rankColor != rankColor || old.talk != talk || old.outfit != outfit;
}

/// Where a piece of gear sits.
enum _GearSpot { head, neck, back }
