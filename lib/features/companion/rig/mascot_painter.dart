import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Picture, PictureRecorder;

import 'package:flutter/rendering.dart';

import '../../../core/theme/mascot_palette.dart';
import 'mascot_finish.dart';
import 'mascot_pose.dart';
import 'mascot_shapes.dart';
import 'mascot_skins.dart';

typedef _P = MascotPalette;
typedef _F = MascotFinish;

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
    // Gear fits every character, each piece on a spot of its own. Under a special Spotter it stays worn but isn't drawn, so the
    // skin's design is never covered.
    final dressed = skin == null && !outfit.isEmpty;
    canvas.drawPicture(_body(concept, skin, bareHead: dressed && outfit.has(_Gear.headband), bareNeck: dressed && outfit.has(_Gear.medal)));
    if (dressed) _wear(canvas, concept, outfit);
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
    if (dressed) _wearOnArms(canvas, concept, p, look, outfit, effectT);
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
        _sweat(canvas, Offset(concept == MascotConcept.coach ? 33 : 20, (concept == MascotConcept.coach ? 21 : 22) + 5 * effectT * effectT), math.min(1, math.min(effectT * 6, (1 - effectT) * 4)));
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
            _F.volume(canvas, MascotShapes.tank, depth: 3.4, dark: 0.2, light: 0, bounce: 0);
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
      _F.rounded(c, r, depth: 2, light: 0.2);
      c.drawRRect(r, stroke);
      final shoe = RRect.fromLTRBR(x - 7.5, 90.5, x + 6.5, 97, const Radius.circular(3.2));
      c.drawRRect(shoe, Paint()..color = skin?.blobShoes ?? _P.sclera);
      c.drawRRect(shoe, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _P.plateLight);
      c.save();
      c.clipRRect(shoe);
      c.drawRect(Rect.fromLTRB(x - 7.5, 95, x + 6.5, 97), Paint()..color = skin == null ? _P.coral : _P.plateLight);
      c.restore();
      _F.rounded(c, shoe, depth: 1.6);
      c.drawLine(Offset(x - 2.6, 92.2), Offset(x + 1, 92.2), _line(0.7, _P.plateRim.withValues(alpha: 0.55)));
      c.drawLine(Offset(x - 2.9, 93.7), Offset(x + 1.3, 93.7), _line(0.7, _P.plateRim.withValues(alpha: 0.55)));
    }

    // Torso, a lighter belly.
    c.drawPath(
      MascotShapes.blobTorso,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.body, l.bodyShade])
            .createShader(const Rect.fromLTRB(30, 58, 70, 87)),
    );
    final belly = Rect.fromCenter(center: const Offset(50, 77), width: 23, height: 16);
    c.drawOval(belly, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [l.bodyLight.withValues(alpha: 0.85), l.bodyLight.withValues(alpha: 0.2)]).createShader(belly));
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

    // The outfit's own volume, and the shadow the big head throws on it.
    _F.volume(c, MascotShapes.blobTorso, depth: 4);
    c.save();
    c.clipPath(MascotShapes.blobTorso);
    c.drawOval(Rect.fromCenter(center: const Offset(51, 58), width: 50, height: 19), Paint()..color = _P.finishShade.withValues(alpha: 0.26));
    c.restore();

    // Head: lit from the upper left like a polished stone.
    c.drawPath(
      MascotShapes.blobHead,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.38, -0.55),
          radius: 1.15,
          colors: [l.bodyLight, l.body, l.body, l.bodyShade, Color.lerp(l.bodyShade, l.bodyDeep, 0.6)!],
          stops: const [0, 0.32, 0.5, 0.82, 1],
        ).createShader(const Rect.fromLTRB(15, 10, 85, 65)),
    );
    _F.volume(c, MascotShapes.blobHead, depth: 4.6, dark: 0.2, light: 0.5, bounce: 0.24);
    c.drawPath(MascotShapes.blobHead, stroke..strokeWidth = 1.4);
    _F.gloss(c, const Rect.fromLTWH(20.5, 25.5, 7.5, 12), angle: 0.35, alpha: 0.75);
    c.drawCircle(const Offset(22.5, 41), 1.2, Paint()..color = _P.shine.withValues(alpha: 0.5));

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
    void stripe(double dy, double w, Color color) {
      c.save();
      c.translate(0, dy);
      c.drawPath(band, _line(w, color));
      c.restore();
    }

    stripe(0.9, 10.4, _P.coralDeep);
    stripe(0, 9, _P.coral);
    stripe(2.9, 3, _P.coralShade);
    stripe(-3.3, 1.5, _P.coralLight);
    stripe(-0.2, 2, _P.stripe);
    c.drawOval(const Rect.fromLTWH(24, 13.6, 13, 3.4), Paint()..color = _P.shine.withValues(alpha: 0.4));
    c.restore();
    for (final (tail, fold) in [
      (Path()..moveTo(82, 17)..quadraticBezierTo(89, 10, 97, 9)..quadraticBezierTo(95.5, 13.5, 96, 18)..quadraticBezierTo(89, 19, 83.5, 21)..close(), (const Offset(85, 17.5), const Offset(94, 12.5))),
      (Path()..moveTo(82, 20)..quadraticBezierTo(91, 22, 96, 28)..quadraticBezierTo(92, 29, 89.5, 32.5)..quadraticBezierTo(87, 27, 81.5, 23.5)..close(), (const Offset(85, 22.5), const Offset(91, 28))),
    ]) {
      c.drawPath(tail, Paint()..shader = const LinearGradient(colors: [_P.coralShade, _P.coral]).createShader(const Rect.fromLTRB(82, 9, 97, 32)));
      _F.volume(c, tail, depth: 1.8, dark: 0.3, light: 0.35, bounce: 0);
      c.drawLine(fold.$1, fold.$2, _line(0.7, _P.coralDeep));
      c.drawPath(tail, _line(0.8, _P.coralDeep));
    }
    c.drawCircle(const Offset(83, 20), 3.9, Paint()..color = _P.coral);
    _F.ball(c, const Offset(83, 20), 3.9);
    c.drawCircle(const Offset(83, 20), 3.9, _line(0.8, _P.coralDeep));
  }

  void _blob(Canvas c, MascotPose p, RigLook l, {(Color, Color, Color)? sleeves}) {
    _brows(c, const Offset(38, 27), const Offset(62, 27), p, len: 9, width: 3.2, color: l.brow);
    _eye(c, const Offset(38, 39), 7.4, 9, p, lid: l.body, outline: l.bodyDeep, ink: l.brow);
    _eye(c, const Offset(62, 39), 7.4, 9, p, lid: l.body, outline: l.bodyDeep, ink: l.brow);
    _blush(c, const Offset(26, 49), const Offset(74, 49), 8, 4.5, p.blush);
    _mouth(c, const Offset(50, 52), 14 * p.mouthWidth, p.smile > 0 ? p.copyWith(smile: math.min(1, p.smile + 0.25)) : p, line: l.line);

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
      _F.rounded(c, RRect.fromLTRBR(x - 6.5, 92.5, x + 6, 98, const Radius.circular(3)), depth: 1.6, light: 0.3);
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
    _F.volume(c, shorts, depth: 2.6, light: 0.16, bounce: 0);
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
    c.drawOval(Rect.fromCenter(center: const Offset(50, 42.8), width: 13, height: 7), Paint()..color = _P.skinShade);
    final delt = Paint()..color = _P.skinDeep;
    c.drawCircle(const Offset(29.5, 54.5), 7.4, delt);
    c.drawCircle(const Offset(70.5, 54.5), 7.4, delt);
    c.drawCircle(const Offset(29.5, 54.5), 6.4, skin);
    c.drawCircle(const Offset(70.5, 54.5), 6.4, skin);
    _F.ball(c, const Offset(29.5, 54.5), 6.4, dark: 0.14);
    _F.ball(c, const Offset(70.5, 54.5), 6.4, dark: 0.14);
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
    _F.volume(c, MascotShapes.tank, depth: 3.4, dark: 0, light: 0.4, bounce: 0.14);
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
    _F.volume(c, MascotShapes.coachHead, depth: 3, dark: 0.16, light: 0.24, bounce: 0.14);
    // A little height at the front.
    c.drawPath(Path()..moveTo(41, 15.5)..quadraticBezierTo(48, 9.5, 58, 13)..quadraticBezierTo(50, 12.5, 44, 17)..close(), Paint()..color = _P.hair);
    c.drawPath(Path()..moveTo(41.5, 16.5)..quadraticBezierTo(47, 12, 55, 13.4), _line(0.9, _P.hairLight));
    c.drawPath(Path()..moveTo(43.5, 18)..quadraticBezierTo(48, 14.6, 53, 15), _line(0.6, _P.hairLight));
  }

  void _coach(Canvas c, MascotPose p) {
    _brows(c, const Offset(44.1, 22.9), const Offset(55.9, 22.9), p, len: 6.6, width: 1.9, color: _P.hair);
    _eye(c, const Offset(44.3, 28), 3.3, 3.8, p, lid: _P.skin, outline: _P.skinDeep, iris: _P.coachIris, irisLight: _P.coachIrisLight);
    _eye(c, const Offset(55.7, 28), 3.3, 3.8, p, lid: _P.skin, outline: _P.skinDeep, iris: _P.coachIris, irisLight: _P.coachIrisLight);
    c.drawPath(Path()..moveTo(50, 28.5)..lineTo(48.8, 33)..lineTo(50.6, 33.4), Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = _P.skinShade);
    _blush(c, const Offset(41.5, 33), const Offset(58.5, 33), 4.5, 2.4, p.blush * 0.6);
    _mouth(c, const Offset(50, 37.6), 8 * p.mouthWidth, p.copyWith(smile: math.min(1, p.smile + 0.25)), line: _P.skinDeep);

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
    _F.volume(c, Path()..addRRect(MascotShapes.robotTorso), depth: 3.6, light: 0.5, bounce: 0.3);
    c.save();
    c.clipRRect(MascotShapes.robotTorso);
    c.drawOval(Rect.fromCenter(center: const Offset(51, 63), width: 46, height: 12), Paint()..color = _P.finishShade.withValues(alpha: 0.24));
    c.restore();
    // Chest light: a mint "heart" bar.
    c.drawRRect(RRect.fromLTRBR(42, 78, 58, 87, const Radius.circular(3)), Paint()..color = _P.visor);
    c.drawRRect(RRect.fromLTRBR(45, 81.5, 55, 83.5, const Radius.circular(1)), Paint()..color = l.led);

    c.drawRect(const Rect.fromLTRB(45, 60, 55, 66), dark);

    // Ears and antenna.
    c.drawCircle(const Offset(17.5, 40), 5.5, Paint()..color = l.bodyShade);
    c.drawCircle(const Offset(82.5, 40), 5.5, Paint()..color = l.bodyShade);
    _F.ball(c, const Offset(17.5, 40), 5.5);
    _F.ball(c, const Offset(82.5, 40), 5.5);
    c.drawLine(const Offset(50, 15), const Offset(50, 6), Paint()
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = _P.steelShade);
    c.drawCircle(const Offset(50, 5), 4.2, Paint()..color = l.ledGlow);
    c.drawCircle(const Offset(50, 5), 3.2, Paint()..color = l.led);
    _F.ball(c, const Offset(50, 5), 3.2, light: 0.7);

    c.drawRRect(MascotShapes.robotHead, Paint()..shader = shellShader.createShader(MascotShapes.robotHead.outerRect));
    c.drawRRect(MascotShapes.robotHead, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = l.shellShade);
    _F.volume(c, Path()..addRRect(MascotShapes.robotHead), depth: 4.4, light: 0.6, bounce: 0.35);
    _F.gloss(c, const Rect.fromLTWH(26, 15.6, 30, 4.6), alpha: 0.9);
    // The visor sits in a bezel: a lit lower lip, dark glass with a slow gradient.
    c.drawRRect(MascotShapes.robotVisor.inflate(1.4), Paint()..color = _P.finishShade.withValues(alpha: 0.35));
    c.drawRRect(MascotShapes.robotVisor.inflate(1.2).shift(const Offset(0.4, 0.9)), _line(0.7, _P.shine.withValues(alpha: 0.5)));
    c.drawRRect(MascotShapes.robotVisor, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_P.visorEdge, _P.visor, _P.visor], stops: [0, 0.45, 1]).createShader(MascotShapes.robotVisor.outerRect));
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
      Paint()..color = _P.shine.withValues(alpha: 0.08),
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

  static void _eye(Canvas c, Offset ctr, double rx, double ry, MascotPose p, {required Color lid, required Color outline, Color ink = _P.ink, Color iris = _P.iris, Color irisLight = _P.irisLight}) {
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
    // A coloured iris that glows from below round a dark pupil, and the lid's shadow over the top of the eye.
    c.drawOval(rect.translate(0, -ry * 1.72), Paint()..color = _P.finishShade.withValues(alpha: 0.16));
    final eye = Rect.fromCircle(center: pc, radius: pr * 1.06);
    c.drawCircle(pc, pr * 1.06, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [_P.pupil, iris, irisLight], stops: const [0.2, 0.62, 1]).createShader(eye));
    c.drawCircle(pc - Offset(0, pr * 0.1), pr * 0.62, Paint()..color = _P.pupil);
    c.drawCircle(pc + Offset(-pr * 0.34, -pr * 0.38), pr * 0.36, Paint()..color = _P.shine);
    c.drawCircle(pc + Offset(pr * 0.42, pr * 0.4), pr * 0.17, Paint()..color = _P.shine);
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
    // The light: along the upper edge of the arm, on the hand; the shaded side opposite.
    final off = Offset(-width * 0.2, -width * 0.2);
    c.drawPath(path.shift(-off * 1.1), base..strokeWidth = width * 0.45..color = _P.finishShade.withValues(alpha: 0.13));
    c.drawPath(path.shift(off), base..strokeWidth = width * 0.24..color = _P.shine.withValues(alpha: 0.4));
    final hr = width * 0.85;
    c.drawCircle(h, hr, Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.5),
        radius: 1.1,
        colors: [Color.lerp(handColor ?? color, _P.shine, 0.45)!, handColor ?? color, Color.lerp(handColor ?? color, outline, 0.55)!],
        stops: const [0, 0.45, 1],
      ).createShader(Rect.fromCircle(center: h, radius: hr)));
  }

  // ───────────────────────────── Gear ─────────────────────────────
  // Gym and health kit, one piece per spot (head, ears, neck, shoulder, wrists, each hand, waist, knees, feet), so every piece can
  // be worn with every other. Each is drawn for each character's own shape.

  /// The medal is drawn for the coach's neck and moved onto the blob's and the robot's.
  static void _onNeck(Canvas c, MascotConcept concept, void Function() draw) {
    if (concept == MascotConcept.coach) return draw();
    final (Offset to, double sx, double sy) = concept == MascotConcept.blob ? (const Offset(50, 59), 1.2, 1.2) : (const Offset(50, 63.5), 1.4, 1.35);
    c.save();
    c.translate(to.dx, to.dy);
    c.scale(sx, sy);
    c.translate(-50, -45.5);
    draw();
    c.restore();
  }

  /// Everything worn on the body (not the arms), back to front: the pack's top, the belt, knee sleeves, shoes, the medal, the
  /// towel, the headband, the earbuds.
  static void _wear(Canvas c, MascotConcept k, MascotOutfit o) {
    if (o.top != null) _tankTop(c, o.top!, k);
    if (o.has(_Gear.belt)) _belt(c, k);
    if (o.has(_Gear.kneeSleeves)) _kneeSleeves(c, k);
    if (o.has(_Gear.sneakers)) _sneakers(c, k);
    if (o.has(_Gear.medal)) _onNeck(c, k, () => _medal(c));
    if (o.has(_Gear.towel)) _towel(c, k);
    if (o.has(_Gear.headband)) _headband(c, k);
    if (o.has(_Gear.earbuds)) _earbuds(c, k);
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
      _F.volume(c, shape, depth: 4, light: 0.35);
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
    _F.volume(c, MascotShapes.tank, depth: 3.6, light: 0.4);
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

  static Paint _line(double w, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..color = color;

  /// A leather lifting belt round the waist, stitched, with a steel buckle.
  static void _belt(Canvas c, MascotConcept k) {
    final (Rect r, Path? clip) = switch (k) {
      MascotConcept.coach => (const Rect.fromLTRB(36.8, 73.6, 63.2, 78.4), null),
      MascotConcept.blob => (const Rect.fromLTRB(28, 78, 72, 83), MascotShapes.blobTorso),
      MascotConcept.robot => (const Rect.fromLTRB(28, 87.4, 72, 91.6), Path()..addRRect(MascotShapes.robotTorso)),
    };
    c.save();
    if (clip != null) c.clipPath(clip);
    final band = RRect.fromRectAndRadius(r, const Radius.circular(1.4));
    c.drawRRect(band, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: const [_P.beltLeatherLight, _P.beltLeather]).createShader(r));
    _F.rounded(c, band, depth: 1.4, dark: 0.35, light: 0.4);
    for (final y in [r.top + r.height * 0.22, r.bottom - r.height * 0.22]) {
      for (var x = r.left + 1; x < r.right - 1; x += 2.2) {
        c.drawLine(Offset(x, y), Offset(x + 1.1, y), _line(0.35, _P.beltStitch));
      }
    }
    c.restore();
    final h = r.height + 2.2;
    final buckle = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(50, r.center.dy), width: h * 1.3, height: h), const Radius.circular(1));
    c.drawRRect(buckle.inflate(0.5), Paint()..color = _P.barGoldDeep);
    c.drawRRect(buckle, _F.metal(buckle.outerRect.topLeft, buckle.outerRect.bottomRight, _P.barGoldLight, _P.barGold, _P.barGoldDeep));
    c.drawRRect(buckle.deflate(h * 0.2), Paint()..color = _P.beltLeather);
    c.drawLine(Offset(50 - h * 0.45, r.center.dy), Offset(50 + h * 0.1, r.center.dy), _line(h * 0.14, _P.steelShade));
  }

  /// Neoprene sleeves over the knees (the top of the calves; on the robot, its short legs).
  static void _kneeSleeves(Canvas c, MascotConcept k) {
    final legs = switch (k) {
      MascotConcept.coach => const [Rect.fromLTRB(39.1, 84.4, 47.4, 90.2), Rect.fromLTRB(52.6, 84.4, 60.9, 90.2)],
      MascotConcept.blob => const [Rect.fromLTRB(37, 83.6, 48, 89.8), Rect.fromLTRB(52, 83.6, 63, 89.8)],
      MascotConcept.robot => const [Rect.fromLTRB(36.5, 91.8, 46.5, 94.2), Rect.fromLTRB(53.5, 91.8, 63.5, 94.2)],
    };
    for (final r in legs) {
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(1.6));
      c.drawRRect(rr, Paint()..color = _P.sleeve);
      _F.rounded(c, rr, depth: 1.8, light: 0.35);
      c.drawLine(Offset(r.left + 0.6, r.top + 0.7), Offset(r.right - 0.6, r.top + 0.7), _line(0.8, _P.sleeveEdge));
      c.drawLine(Offset(r.left + 0.6, r.bottom - 0.7), Offset(r.right - 0.6, r.bottom - 0.7), _line(0.8, _P.sleeveEdge));
      if (r.height > 4) c.drawPath(Path()..moveTo(r.center.dx - 2, r.center.dy - 0.9)..lineTo(r.center.dx, r.center.dy + 1.1)..lineTo(r.center.dx + 2, r.center.dy - 0.9), _line(1, _P.coral));
    }
  }

  /// Blue running shoes: a white sole, a coral flash along the side.
  static void _sneakers(Canvas c, MascotConcept k) {
    final shoes = switch (k) {
      MascotConcept.coach => const [Rect.fromLTRB(36.5, 92.5, 49, 98), Rect.fromLTRB(50.5, 92.5, 63, 98)],
      MascotConcept.blob => const [Rect.fromLTRB(35, 90.5, 49, 97), Rect.fromLTRB(50, 90.5, 64, 97)],
      MascotConcept.robot => const [Rect.fromLTRB(35.5, 94.3, 47.5, 98.6), Rect.fromLTRB(52.5, 94.3, 64.5, 98.6)],
    };
    for (final r in shoes) {
      final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height * 0.55));
      c.drawRRect(rr, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: const [_P.runShoe, _P.runShoeShade]).createShader(r));
      c.save();
      c.clipRRect(rr);
      c.drawRect(Rect.fromLTRB(r.left, r.bottom - r.height * 0.28, r.right, r.bottom), Paint()..color = _P.sole);
      c.restore();
      _F.rounded(c, rr, depth: 1.8, light: 0.5);
      c.drawRRect(rr, _line(0.6, _P.royalDeep));
      final y = r.top + r.height * 0.45;
      c.drawPath(Path()..moveTo(r.left + r.width * 0.2, y + 0.8)..quadraticBezierTo(r.center.dx, y - 1.2, r.right - r.width * 0.15, y), _line(0.9, _P.coral));
    }
  }

  /// A gym towel over the left shoulder, hanging down the front, two stripes at its end.
  static void _towel(Canvas c, MascotConcept k) {
    final pts = switch (k) {
      MascotConcept.coach => const [Offset(34.2, 45.6), Offset(41.6, 46.4), Offset(38.6, 66), Offset(32.4, 64.8)],
      MascotConcept.blob => const [Offset(31.5, 58.6), Offset(40.5, 58.8), Offset(37.6, 78), Offset(30.4, 76.4)],
      MascotConcept.robot => const [Offset(31.6, 63.4), Offset(40.4, 63.4), Offset(38.2, 82), Offset(31.4, 80.6)],
    };
    final towel = Path()
      ..moveTo(pts[0].dx, pts[0].dy)
      ..quadraticBezierTo((pts[0].dx + pts[1].dx) / 2, pts[0].dy - 2.2, pts[1].dx, pts[1].dy)
      ..lineTo(pts[2].dx, pts[2].dy)
      ..quadraticBezierTo((pts[2].dx + pts[3].dx) / 2, pts[2].dy + 1, pts[3].dx, pts[3].dy)
      ..close();
    c.drawPath(towel, Paint()..color = _P.terry);
    _F.volume(c, towel, depth: 2, dark: 0.2, light: 0);
    c.drawPath(towel, _line(0.8, _P.shakerShade));
    c.save();
    c.clipPath(towel);
    for (final f in [0.78, 0.86]) {
      final a = Offset.lerp(pts[0], pts[3], f)!, b = Offset.lerp(pts[1], pts[2], f)!;
      c.drawLine(a, b, _line(1, _P.medalRibbon));
    }
    // A fold down the middle.
    c.drawLine(Offset.lerp(pts[0], pts[1], 0.55)!, Offset.lerp(pts[3], pts[2], 0.5)!, _line(0.5, _P.terryShade));
    c.restore();
  }

  /// Wireless earbuds: a white bud in each ear, a short stem, a mint light.
  static void _earbuds(Canvas c, MascotConcept k) {
    final (List<Offset> at, double r) = switch (k) {
      MascotConcept.coach => (const [Offset(36.6, 28.2), Offset(63.4, 28.2)], 1.9),
      MascotConcept.blob => (const [Offset(15.8, 41), Offset(84.2, 41)], 3.3),
      MascotConcept.robot => (const [Offset(17.5, 40), Offset(82.5, 40)], 3.4),
    };
    for (final p in at) {
      c.drawLine(p, p + Offset(0, r * 2.2), _line(r * 0.62 + 0.4, _P.terryShade));
      c.drawLine(p, p + Offset(0, r * 2.2), _line(r * 0.62, _P.terry));
      c.drawCircle(p, r + 0.4, Paint()..color = _P.terryShade);
      c.drawCircle(p, r, Paint()..color = _P.terry);
      _F.ball(c, p, r);
      c.drawCircle(p, r * 0.3, Paint()..color = _P.budLight);
    }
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
    for (final (dy, w, color) in [(width * 0.36, width * 0.3, _P.finishShade.withValues(alpha: 0.16)), (-width * 0.38, width * 0.16, _P.shine)]) {
      c.save();
      c.translate(0, dy);
      c.drawPath(band, line(w, color));
      c.restore();
    }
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
    // Struck like the emblems: a dark edge, a polished rim, a sunken face with a star.
    const at = Offset(50, 59.6);
    c.drawCircle(at, 5.8, Paint()..color = _P.gildDeep);
    c.drawCircle(at, 5.2, _F.metal(at - const Offset(4, 5), at + const Offset(4, 5), _P.goldLight, _P.gold, _P.goldShade));
    c.drawCircle(at, 3.9, Paint()..color = _P.gildDeep);
    c.drawCircle(at + const Offset(0.2, 0.3), 3.6, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_P.goldShade, _P.gold]).createShader(Rect.fromCircle(center: at, radius: 3.6)));
    MascotSkin.twinkle(c, at, 3.4, _P.goldLight);
    c.drawCircle(at - const Offset(3, 3.4), 0.7, Paint()..color = _P.shine);
  }

  /// Where each character's hands are, as its arms draw them: (left hand, right hand, arm width).
  static (Offset, Offset, double) _handsOf(MascotConcept k, MascotPose p) {
    final (Offset chin, Offset left, Offset right, double reach, double spread, double width) = switch (k) {
      MascotConcept.coach => (const Offset(-14, -9.5), const Offset(29.5, 55), const Offset(70.5, 55), 1.25, 0.3, 6.6),
      MascotConcept.blob => (const Offset(-17, -10), const Offset(33.5, 66), const Offset(66.5, 66), 0.8, 0.4, 5.6),
      MascotConcept.robot => (const Offset(-12, -8), const Offset(32, 72), const Offset(68, 72), 0.75, 0.7, 5.0),
    };
    Offset at(Offset shoulder, double side, Offset hand) {
      final rel = _hand(hand, chin, reach: reach, spread: spread);
      return shoulder + Offset(side * rel.dx, rel.dy);
    }

    return (at(left, -1, p.handL), at(right, 1, p.handR), width);
  }

  /// Over the arms: sweatbands, the shaker in the left hand, the golden dumbbell in the right.
  void _wearOnArms(Canvas c, MascotConcept k, MascotPose p, RigLook l, MascotOutfit o, double t) {
    if (o.has(_Gear.sweatbands)) _sweatbands(c, k, p, l);
    final (left, right, width) = _handsOf(k, p);
    final (Color hand, Color edge) = switch (k) {
      MascotConcept.coach => (_P.plate, _P.skinShade),
      MascotConcept.blob => (RigLook.standard.body, RigLook.standard.bodyDeep),
      MascotConcept.robot => (l.body, l.shellShade),
    };
    void grip(Offset at) {
      // The fingers back over what the hand holds.
      final r = width * 0.62;
      c.drawCircle(at, r + 1, Paint()..color = edge);
      c.drawCircle(at, r, Paint()..color = hand);
      _F.ball(c, at, r);
    }

    if (o.has(_Gear.shaker)) {
      final w = width * 1.7, h = width * 3;
      final body = RRect.fromRectAndRadius(Rect.fromCenter(center: left - Offset(0, h * 0.18), width: w, height: h), Radius.circular(w * 0.3));
      c.drawRRect(body, Paint()..color = _P.shakerBody);
      c.save();
      c.clipRRect(body);
      c.drawRect(Rect.fromLTRB(body.left, body.top + h * 0.38, body.right, body.bottom), Paint()..color = _P.shakerFill);
      c.drawLine(Offset(body.left + w * 0.22, body.top + h * 0.15), Offset(body.left + w * 0.22, body.bottom - h * 0.12), _line(w * 0.12, _P.shine.withValues(alpha: 0.6)));
      c.restore();
      _F.rounded(c, body, depth: 2, dark: 0.3, light: 0.5);
      c.drawRRect(body, _line(0.7, _P.shakerShade));
      final lid = RRect.fromRectAndRadius(Rect.fromLTRB(body.left - 0.4, body.top - h * 0.16, body.right + 0.4, body.top + h * 0.06), Radius.circular(w * 0.2));
      c.drawRRect(lid, Paint()..color = _P.coral);
      _F.rounded(c, lid, depth: 1.2);
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(body.center.dx, lid.top - h * 0.04), width: w * 0.36, height: h * 0.1), const Radius.circular(0.6)), Paint()..color = _P.coralShade);
      grip(left);
    }
    if (o.has(_Gear.dumbbell)) {
      final len = width * 4.2;
      final glow = 0.6 + 0.4 * math.sin(t * 2 * math.pi);
      c.drawCircle(right, width * 2.4, Paint()..shader = RadialGradient(colors: [_P.barGlow.withValues(alpha: 0.55 * glow), _P.barGlow.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: right, radius: width * 2.4)));
      c.drawLine(right - Offset(len / 2, 0), right + Offset(len / 2, 0), _line(width * 0.36, _P.barGoldDeep));
      c.drawLine(right - Offset(len / 2, 0), right + Offset(len / 2, 0), _line(width * 0.22, _P.barGold));
      for (final side in [-1.0, 1.0]) {
        for (final (dx, ph, pw) in [(0.33, 2.5, 0.62), (0.45, 1.8, 0.44)]) {
          final ctr = right + Offset(side * len * dx, 0);
          final plate = RRect.fromRectAndRadius(Rect.fromCenter(center: ctr, width: width * pw, height: width * ph), Radius.circular(width * 0.12));
          c.drawRRect(plate, _F.metal(plate.outerRect.topCenter, plate.outerRect.bottomCenter, _P.barGoldLight, _P.barGold, _P.barGoldDeep));
          c.drawRRect(plate, _line(0.7, _P.gildDeep));
          c.drawLine(plate.outerRect.topLeft + Offset(width * 0.16, width * 0.2), plate.outerRect.bottomLeft + Offset(width * 0.16, -width * 0.2), _line(0.5, _P.shine.withValues(alpha: 0.6)));
        }
      }
      // A glint running from plate to plate.
      final g = right + Offset((t * 2 % 2 < 1 ? -1 : 1) * len * 0.36, -width * 0.6);
      MascotSkin.twinkle(c, g, width * 0.75 * math.sin((t * 2 % 1) * math.pi), _P.barGoldLight);
      grip(right);
    }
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
      final a = h + n * (width * 0.76), b = h + n * (width * 1.4);
      c.drawLine(a, b, Paint()
        ..strokeWidth = width * 1.28
        ..strokeCap = StrokeCap.butt
        ..color = gearShade);
      c.drawLine(a, b, Paint()
        ..strokeWidth = width * 1.12
        ..strokeCap = StrokeCap.butt
        ..color = gear);
      c.drawLine(a + Offset(-width * 0.3, -width * 0.12), b + Offset(-width * 0.3, -width * 0.12), Paint()
        ..strokeWidth = width * 0.2
        ..color = _P.shine.withValues(alpha: 0.35));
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
      // Exactly one fall and whole turns per loop, faded at both ends: no seam.
      final fall = (y0 + 10 + t * 70) % 70;
      final y = fall - 8;
      final a = math.min(1.0, math.min(fall, 70 - fall) / 7);
      if (x > 22 && x < 78 && y > 24) continue; // keep the face clear
      final rot = rnd.nextDouble() * math.pi + t * 2 * math.pi * (i.isEven ? 1 : -1);
      final color = _P.confetti[i % _P.confetti.length].withValues(alpha: a);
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
    // Three on their way up, one after the other: each grows, drifts and fades out where the next begins.
    for (var i = 0; i < 3; i++) {
      final life = (t + i / 3) % 1;
      final o = Offset(72 + 25 * life + 2 * math.sin(life * 2 * math.pi), 25 - 28 * life), s = 5 + 6 * life;
      final a = math.min(1.0, math.min(life * 5, (1 - life) * 3));
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5 + 0.9 * life
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = _P.zzz.withValues(alpha: a);
      c.drawPath(
        Path()
          ..moveTo(o.dx - s / 2, o.dy - s / 2)
          ..lineTo(o.dx + s / 2, o.dy - s / 2)
          ..lineTo(o.dx - s / 2, o.dy + s / 2)
          ..lineTo(o.dx + s / 2, o.dy + s / 2),
        paint,
      );
    }
  }

  static void _sweat(Canvas c, Offset o, double alpha) {
    final x = o.dx, y = o.dy;
    final drop = Path()
      ..moveTo(x, y - 7)
      ..cubicTo(x + 1.5, y - 3, x + 4.5, y - 0.5, x + 4.5, y + 2.5)
      ..arcToPoint(Offset(x - 4.5, y + 2.5), radius: const Radius.circular(4.5))
      ..cubicTo(x - 4.5, y - 0.5, x - 1.5, y - 3, x, y - 7)
      ..close();
    c.drawPath(drop, Paint()..color = _P.sweat.withValues(alpha: alpha));
    c.drawCircle(Offset(x - 1.6, y + 1.8), 1.1, Paint()..color = _P.shine.withValues(alpha: 0.8 * alpha));
  }

  static void _thought(Canvas c, double t) {
    final paint = Paint()..color = _P.zzz;
    const dots = [(Offset(80, 24), 2.0), (Offset(87, 15), 3.0), (Offset(94, 4), 4.4)];
    for (var i = 0; i < dots.length; i++) {
      final (o, r) = dots[i];
      // They light one after the other and go out together before the loop starts over.
      final on = ((t * 3.4 - i) * 3).clamp(0.0, 1.0) * ((1 - t) * 8).clamp(0.0, 1.0);
      c.drawCircle(o, r, paint..color = _P.zzz.withValues(alpha: 0.3 + 0.7 * on));
    }
  }

  @override
  bool shouldRepaint(MascotPainter old) =>
      old.pose != pose || old.effectT != effectT || old.concept != concept || old.rankColor != rankColor || old.talk != talk || old.outfit != outfit;
}

/// The gear's store ids.
abstract final class _Gear {
  static const headband = 'cos:headband_classic';
  static const earbuds = 'cos:earbuds';
  static const medal = 'cos:medal';
  static const towel = 'cos:towel';
  static const sweatbands = 'cos:sweatbands';
  static const shaker = 'cos:shaker';
  static const dumbbell = 'cos:dumbbell';
  static const belt = 'cos:belt';
  static const kneeSleeves = 'cos:knee_sleeves';
  static const sneakers = 'cos:sneakers';
}
