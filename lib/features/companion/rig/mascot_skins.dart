import 'dart:math' as math;
import 'dart:ui';

import '../../../core/theme/mascot_palette.dart';
import 'mascot_shapes.dart';

typedef _P = MascotPalette;

/// The materials one look of Spotter is drawn in. [standard] is the everyday mint Spotter; each special Spotter has its own.
/// body*: the blob's body, the robot's ears and hands. top*: the coach's top. shell*: the robot's plating.
class RigLook {
  const RigLook({
    required this.bodyLight,
    required this.body,
    required this.bodyShade,
    required this.bodyDeep,
    required this.topLight,
    required this.top,
    required this.topShade,
    required this.topDeep,
    required this.shellShine,
    required this.shell,
    required this.shellShade,
    required this.led,
    required this.ledGlow,
    required this.gear,
    required this.gearShade,
    required this.stripe,
    required this.brow,
    required this.line,
  });

  final Color bodyLight, body, bodyShade, bodyDeep;
  final Color topLight, top, topShade, topDeep;
  final Color shellShine, shell, shellShade;
  final Color led, ledGlow;

  /// Headband, lanyard and sweatbands.
  final Color gear, gearShade, stripe;

  /// Brows and the mouth's line on the blob (light on a dark body).
  final Color brow, line;

  static const standard = RigLook(
    bodyLight: _P.mintLight, body: _P.mint, bodyShade: _P.mintShade, bodyDeep: _P.mintDeep,
    topLight: _P.mintLight, top: _P.mint, topShade: _P.mintShade, topDeep: _P.mintDeep,
    shellShine: _P.shine, shell: _P.shell, shellShade: _P.shellShade,
    led: _P.led, ledGlow: _P.ledGlow,
    gear: _P.coral, gearShade: _P.coralShade, stripe: _P.stripe,
    brow: _P.ink, line: _P.ink,
  );
}

/// The aura a special Spotter carries.
enum SkinAura { goldSparkle, coins, flames, stars }

/// A special Spotter (sold in the store). Not a recolor: each one is designed for every character. The blob trades its
/// headband for the skin's own pieces (a crown, a planet's ring, a flame crest and wings, a top hat and monocle), the robot
/// gets new plating with its details, and the coach new clothes (his skin and hair stay his). Plus an [aura] around the figure,
/// looping with the rig's effect clock.
enum MascotSkin {
  gilded('mascot:gilded', SkinAura.goldSparkle),
  cosmic('mascot:cosmic', SkinAura.stars),
  phoenix('mascot:phoenix', SkinAura.flames),
  tycoon('mascot:tycoon', SkinAura.coins);

  const MascotSkin(this.id, this.aura);
  final String id;
  final SkinAura aura;

  static MascotSkin? byId(String? id) => id == null ? null : values.where((s) => s.id == id).firstOrNull;

  RigLook get look => switch (this) {
        MascotSkin.gilded => const RigLook(
            bodyLight: _P.gildLight, body: _P.gild, bodyShade: _P.gildShade, bodyDeep: _P.gildDeep,
            topLight: _P.gildLight, top: _P.gild, topShade: _P.gildShade, topDeep: _P.gildDeep,
            shellShine: _P.gildLight, shell: _P.gild, shellShade: _P.gildShade,
            led: _P.goldSpark, ledGlow: _P.goldGlow,
            gear: _P.ruby, gearShade: _P.ruby, stripe: _P.gildLight,
            brow: _P.ink, line: _P.ink,
          ),
        MascotSkin.cosmic => const RigLook(
            bodyLight: _P.cosmicLight, body: _P.cosmic, bodyShade: _P.cosmicShade, bodyDeep: _P.cosmicDeep,
            topLight: _P.cosmicLight, top: _P.cosmic, topShade: _P.cosmicShade, topDeep: _P.cosmicDeep,
            shellShine: _P.cosmicLight, shell: _P.cosmic, shellShade: _P.cosmicShade,
            led: _P.cosmicLed, ledGlow: _P.cosmicLedGlow,
            gear: _P.ring, gearShade: _P.ringShade, stripe: _P.star,
            brow: _P.lightBrow, line: _P.lightBrow,
          ),
        MascotSkin.phoenix => const RigLook(
            bodyLight: _P.fireLight, body: _P.fire, bodyShade: _P.fireShade, bodyDeep: _P.fireDeep,
            topLight: _P.fireLight, top: _P.fire, topShade: _P.fireShade, topDeep: _P.fireDeep,
            shellShine: _P.fireLight, shell: _P.fire, shellShade: _P.fireShade,
            led: _P.fireLed, ledGlow: _P.fireLedGlow,
            gear: _P.fireLight, gearShade: _P.feather, stripe: _P.flameCore,
            brow: _P.ink, line: _P.ink,
          ),
        MascotSkin.tycoon => const RigLook(
            bodyLight: _P.onyxLight, body: _P.onyx, bodyShade: _P.onyxShade, bodyDeep: _P.onyxDeep,
            topLight: _P.shirt, top: _P.shirt, topShade: _P.shirtShade, topDeep: _P.shirtShade,
            shellShine: _P.onyxLight, shell: _P.onyx, shellShade: _P.onyxShade,
            led: _P.goldLed, ledGlow: _P.goldLedGlow,
            gear: _P.gild, gearShade: _P.gildShade, stripe: _P.gildLight,
            brow: _P.lightBrow, line: _P.lightBrow,
          ),
      };

  // ───────────────────────────── Blob ─────────────────────────────
  // The blob stays the mint blob and dresses up: headgear on its head, an outfit on its torso, sleeves, shoes. A king (crown,
  // cape, gold tunic), an astronaut (helmet, suit), a phoenix (hood with a flame crest, wings, feathered suit), a gentleman
  // (top hat, monocle, tuxedo).

  /// Behind the blob: the cape, the wings.
  void blobBehind(Canvas c) {
    switch (this) {
      case MascotSkin.gilded:
        final cape = Path()
          ..moveTo(35, 59)
          ..quadraticBezierTo(19, 76, 16, 96)
          ..quadraticBezierTo(50, 99.5, 84, 96)
          ..quadraticBezierTo(81, 76, 65, 59)
          ..close();
        c.drawPath(cape, Paint()..shader = Gradient.linear(const Offset(0, 59), const Offset(0, 97), [_P.capeRed, _P.capeShade]));
        c.drawPath(cape, _stroke(1, _P.capeShade));
      case MascotSkin.phoenix:
        _wings(c, const Offset(9, 3));
      case MascotSkin.cosmic:
      case MascotSkin.tycoon:
        break;
    }
  }

  Color get blobShoes => switch (this) {
        MascotSkin.gilded => _P.gild,
        MascotSkin.cosmic => _P.suitShade,
        MascotSkin.phoenix => _P.fireDeep,
        MascotSkin.tycoon => _P.onyxDeep,
      };

  /// The outfit's sleeves: (sleeve, its outline, the hand).
  (Color, Color, Color) get blobSleeves => switch (this) {
        MascotSkin.gilded => (_P.gild, _P.gildDeep, _P.mint),
        MascotSkin.cosmic => (_P.suit, _P.suitDeep, _P.suit),
        MascotSkin.phoenix => (_P.fire, _P.fireDeep, _P.fireLight),
        MascotSkin.tycoon => (_P.onyx, _P.onyxDeep, _P.mint),
      };

  /// The outfit over the torso.
  void blobOutfit(Canvas c) {
    final torso = MascotShapes.blobTorso;
    void fill(List<Color> colors, Color edge) {
      c.drawPath(torso, Paint()..shader = Gradient.linear(const Offset(0, 58), const Offset(0, 87), colors, [0, 0.4, 1]));
      c.drawPath(torso, _stroke(1.2, edge));
    }

    switch (this) {
      case MascotSkin.gilded:
        // A gold tunic, a belt with a clover buckle, ermine on the shoulders.
        fill([_P.gildLight, _P.gild, _P.gildShade], _P.gildDeep);
        c.save();
        c.clipPath(torso);
        c.drawRect(const Rect.fromLTRB(28, 77.5, 72, 81.5), Paint()..color = _P.capeShade);
        c.restore();
        c.drawRRect(RRect.fromLTRBR(46, 76.5, 54, 82.5, const Radius.circular(1.5)), Paint()..color = _P.gildDeep);
        _clover(c, const Offset(50, 79.5), 1.2);
        for (final x in [35.0, 65.0]) {
          c.drawOval(Rect.fromCenter(center: Offset(x, 63), width: 13, height: 7.5), Paint()..color = _P.fur);
          c.drawOval(Rect.fromCenter(center: Offset(x, 63), width: 13, height: 7.5), _stroke(0.7, _P.suitShade));
          c.drawOval(Rect.fromCenter(center: Offset(x + 1, 63.5), width: 1.2, height: 2.2), Paint()..color = _P.ink);
        }
      case MascotSkin.cosmic:
        // A space suit: control panel on the chest, a mission patch, the helmet's neck ring.
        fill([_P.suit, _P.suit, _P.suitShade], _P.suitDeep);
        c.drawRRect(RRect.fromLTRBR(43, 72, 57, 80, const Radius.circular(1.6)), Paint()..color = _P.suitDeep);
        for (final (x, color) in const [(46.0, _P.ring), (50.0, _P.ruby), (54.0, _P.clover)]) {
          c.drawCircle(Offset(x, 76), 1.3, Paint()..color = color);
        }
        c.drawCircle(const Offset(38, 76), 3, Paint()..color = _P.cosmic);
        twinkle(c, const Offset(38, 76), 2.3, _P.star);
        c.save();
        c.clipPath(torso);
        c.drawRect(const Rect.fromLTRB(28, 82.5, 72, 84.5), Paint()..color = _P.cosmic);
        c.restore();
        c.drawOval(Rect.fromCenter(center: const Offset(50, 68), width: 44, height: 8), _stroke(3.4, _P.suitDeep));
        c.drawOval(Rect.fromCenter(center: const Offset(50, 68), width: 44, height: 8), _stroke(1.4, _P.suitShade));
      case MascotSkin.phoenix:
        // A feathered fire suit with a bright breast.
        fill([_P.fireLight, _P.fire, _P.fireShade], _P.fireDeep);
        c.save();
        c.clipPath(torso);
        c.drawOval(Rect.fromCenter(center: const Offset(50, 76), width: 22, height: 17), Paint()..color = _P.flameCore.withValues(alpha: 0.8));
        for (var row = 0; row < 2; row++) {
          for (var k = 0; k < 3; k++) {
            final ctr = Offset(44 + k * 6.0 + row * 3 - 3 * row, 72 + row * 6.0);
            c.drawArc(Rect.fromCenter(center: ctr, width: 6, height: 4.4), 0.25, math.pi - 0.5, false, _stroke(0.9, _P.fireShade));
          }
        }
        c.restore();
      case MascotSkin.tycoon:
        // A tuxedo: black jacket, white shirt front, gold bow tie, studs and a pocket square.
        fill([_P.onyxLight, _P.onyx, _P.onyxShade], _P.onyxDeep);
        final shirt = Path()
          ..moveTo(42.5, 60)
          ..lineTo(57.5, 60)
          ..lineTo(50, 81)
          ..close();
        c.drawPath(shirt, Paint()..color = _P.shirt);
        c.drawPath(Path()..moveTo(42.5, 60)..lineTo(50, 81)..lineTo(57.5, 60), _stroke(1.4, _P.onyxLight));
        for (final y in [72.0, 76.0]) {
          c.drawCircle(Offset(50, y), 0.8, Paint()..color = _P.onyxDeep);
        }
        for (final y in [82.5, 85.0]) {
          c.drawCircle(Offset(50, y), 0.9, Paint()..color = _P.gild);
        }
        c.drawPath(Path()..moveTo(35, 71)..lineTo(41, 71)..lineTo(38, 74.5)..close(), Paint()..color = _P.gild);
        _bowTie(c, const Offset(50, 67.5), 0.62);
    }
  }

  /// On the head, in place of the headband.
  void blobHeadgear(Canvas c) {
    switch (this) {
      case MascotSkin.gilded:
        c.save();
        c.translate(0, -2.5);
        _crown(c);
        c.restore();
      case MascotSkin.cosmic:
        break; // The helmet goes over the face.
      case MascotSkin.phoenix:
        final hole = Path()..addOval(Rect.fromCenter(center: const Offset(50, 42.5), width: 58, height: 42));
        final hood = Path.combine(PathOperation.difference, MascotShapes.blobHead, hole);
        c.drawPath(hood, Paint()..shader = Gradient.linear(const Offset(0, 10), const Offset(0, 65), [_P.fireLight, _P.fire, _P.fireShade], [0, 0.4, 1]));
        c.drawPath(MascotShapes.blobHead, _stroke(1.4, _P.fireDeep));
        c.drawPath(hole, _stroke(3.2, _P.flameCore));
        c.drawPath(hole, _stroke(0.9, _P.feather));
        c.save();
        c.translate(0, -3);
        _crest(c);
        c.restore();
      case MascotSkin.tycoon:
        c.save();
        c.translate(0, -2);
        _topHat(c);
        c.restore();
    }
  }

  /// Over the face and arms: the monocle, the helmet's glass.
  void blobFace(Canvas c) {
    switch (this) {
      case MascotSkin.tycoon:
        const eye = Offset(62, 39);
        c.drawCircle(eye, 10, Paint()..color = _P.shine.withValues(alpha: 0.12));
        c.drawCircle(eye, 10, _stroke(2.3, _P.gildDeep));
        c.drawCircle(eye, 10, _stroke(1.3, _P.gild));
        c.drawPath(Path()..moveTo(71.5, 43)..quadraticBezierTo(76, 54, 66.5, 66), _stroke(0.9, _P.gild));
      case MascotSkin.cosmic:
        const ctr = Offset(50, 37.5);
        const r = 37.0;
        c.drawCircle(ctr, r, Paint()..color = _P.glass);
        c.drawCircle(ctr, r, _stroke(2.4, _P.suitDeep));
        c.drawCircle(ctr, r - 1.6, _stroke(0.8, _P.glassShine.withValues(alpha: 0.35)));
        c.drawArc(Rect.fromCircle(center: ctr, radius: r - 5.5), math.pi * 1.08, math.pi * 0.32, false, _stroke(3, _P.glassShine));
        c.drawCircle(ctr + const Offset(-15, -28), 1.5, Paint()..color = _P.glassShine);
      case MascotSkin.gilded:
      case MascotSkin.phoenix:
        break;
    }
  }

  /// A five-point crown with a clover at its heart and a ruby either side.
  static void _crown(Canvas c) {
    final crown = Path()
      ..moveTo(33.5, 23)
      ..lineTo(32, 8)
      ..lineTo(41.5, 15)
      ..lineTo(50, 2.5)
      ..lineTo(58.5, 15)
      ..lineTo(68, 8)
      ..lineTo(66.5, 23)
      ..quadraticBezierTo(50, 18.5, 33.5, 23)
      ..close();
    c.drawPath(crown, Paint()..shader = Gradient.linear(const Offset(0, 3), const Offset(0, 23), [_P.gildLight, _P.gild, _P.gildShade], [0, 0.5, 1]));
    c.drawPath(crown, _stroke(1.2, _P.gildDeep));
    c.drawPath(Path()..moveTo(34, 19.5)..quadraticBezierTo(50, 15, 66, 19.5), _stroke(1, _P.gildDeep));
    for (final p in const [Offset(32, 8), Offset(50, 2.5), Offset(68, 8)]) {
      c.drawCircle(p, 2, Paint()..color = _P.gildLight);
      c.drawCircle(p, 2, _stroke(0.7, _P.gildDeep));
    }
    for (final x in [40.5, 59.5]) {
      c.drawCircle(Offset(x, 18.6), 1.8, Paint()..color = _P.ruby);
      c.drawCircle(Offset(x - 0.5, 18.1), 0.6, Paint()..color = _P.shine);
    }
    _clover(c, const Offset(50, 16.5), 1.7);
  }

  /// Feathered wings, three feathers a side, from the body's flanks.
  static void _wings(Canvas c, Offset shift) {
    for (final side in [-1.0, 1.0]) {
      c.save();
      if (side > 0) {
        c.translate(100, 0);
        c.scale(-1, 1);
      }
      c.translate(shift.dx, shift.dy);
      for (var i = 2; i >= 0; i--) {
        final root = Offset(17, 56 + i * 6.0);
        final tip = Offset(1.5 + i * 2.5, 36 + i * 11.0);
        final feather = Path()
          ..moveTo(root.dx, root.dy - 4)
          ..quadraticBezierTo((root.dx + tip.dx) / 2 - 2, tip.dy - 1, tip.dx, tip.dy)
          ..quadraticBezierTo((root.dx + tip.dx) / 2 + 3, (root.dy + tip.dy) / 2 + 6, root.dx, root.dy + 4)
          ..close();
        c.drawPath(feather, Paint()..shader = Gradient.linear(tip, root, [_P.fireLight, _P.feather, _P.fireShade], [0, 0.45, 1]));
        c.drawPath(feather, _stroke(0.9, _P.fireDeep));
      }
      c.restore();
    }
  }

  /// Three flame feathers rising from the top of the head.
  static void _crest(Canvas c) {
    for (final (base, tip, w) in const [(Offset(40, 18), Offset(33, 3), 6.0), (Offset(60, 18), Offset(67, 3), 6.0), (Offset(50, 15), Offset(50, -2), 7.5)]) {
      final flame = Path()
        ..moveTo(base.dx - w, base.dy + 2)
        ..quadraticBezierTo(base.dx - w * 0.9, (base.dy + tip.dy) / 2, tip.dx, tip.dy)
        ..quadraticBezierTo(base.dx + w * 0.9, (base.dy + tip.dy) / 2, base.dx + w, base.dy + 2)
        ..close();
      c.drawPath(flame, Paint()..shader = Gradient.linear(tip, base, [_P.flameCore, _P.feather, _P.fireShade], [0, 0.5, 1]));
      c.drawPath(flame, _stroke(0.9, _P.fireDeep));
    }
  }

  /// A top hat with a gold band, at a slight tilt.
  static void _topHat(Canvas c) {
    c.save();
    c.translate(50, 16);
    c.rotate(0.09);
    final crown = RRect.fromLTRBR(-12.5, -17, 12.5, -1, const Radius.circular(2));
    c.drawRRect(crown, Paint()..shader = Gradient.linear(const Offset(-12, 0), const Offset(12, 0), [_P.onyxLight, _P.onyxShade, _P.onyxDeep], [0, 0.45, 1]));
    c.drawRRect(crown, _stroke(0.8, _P.onyxLight));
    c.drawRect(const Rect.fromLTRB(-12.5, -6, 12.5, -2.6), Paint()..color = _P.gild);
    c.drawRect(const Rect.fromLTRB(-12.5, -6, 12.5, -5.2), Paint()..color = _P.gildLight);
    final brim = Rect.fromCenter(center: Offset.zero, width: 44, height: 7);
    c.drawOval(brim, Paint()..color = _P.onyxDeep);
    c.drawOval(brim, _stroke(0.8, _P.onyxLight));
    c.restore();
  }

  static void _bowTie(Canvas c, Offset at, double scale) {
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(scale);
    final wings = Path()
      ..moveTo(0, 0)
      ..lineTo(-7, -3.8)
      ..quadraticBezierTo(-8, 0, -7, 3.8)
      ..close()
      ..moveTo(0, 0)
      ..lineTo(7, -3.8)
      ..quadraticBezierTo(8, 0, 7, 3.8)
      ..close();
    c.drawPath(wings, Paint()..color = _P.gild);
    c.drawPath(wings, _stroke(0.7, _P.gildDeep));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 3.4, height: 4), const Radius.circular(1)), Paint()..color = _P.gildShade);
    c.restore();
  }

  // ───────────────────────────── Robot ─────────────────────────────

  /// Over the robot's plating: rivets, decals, its emblem in the chest light, its antenna tip.
  void robotFront(Canvas c) {
    switch (this) {
      case MascotSkin.gilded:
        for (final p in const [Offset(23.5, 19.5), Offset(76.5, 19.5), Offset(23.5, 58.5), Offset(76.5, 58.5), Offset(35.5, 67.5), Offset(64.5, 67.5), Offset(35.5, 87.5), Offset(64.5, 87.5)]) {
          c.drawCircle(p, 1.4, Paint()..color = _P.gildDeep);
          c.drawCircle(p - const Offset(0.4, 0.4), 0.6, Paint()..color = _P.gildLight);
        }
        _chestPanel(c);
        _clover(c, const Offset(50, 82.5), 1.6);
        c.drawCircle(const Offset(50, 5), 4.2, Paint()..color = _P.gildDeep);
        c.drawCircle(const Offset(50, 5), 3.4, Paint()..color = _P.ruby);
        c.drawCircle(const Offset(48.8, 3.8), 1, Paint()..color = _P.shine);
      case MascotSkin.cosmic:
        for (final (p, r) in const [(Offset(21.5, 19), 1.8), (Offset(78.5, 20), 1.4), (Offset(21.5, 60), 1.3), (Offset(78, 60.5), 1.8), (Offset(35, 68), 1.4), (Offset(64.5, 88.5), 1.6), (Offset(36, 89), 1.1)]) {
          twinkle(c, p, r * 1.4, _P.star);
        }
        _chestPanel(c);
        c.drawCircle(const Offset(49, 82.5), 3, Paint()..color = _P.moon);
        c.drawCircle(const Offset(50.6, 81.6), 2.7, Paint()..color = _P.visor);
        c.drawCircle(const Offset(50, 5), 3.4, Paint()..color = _P.cosmicLight);
        c.drawOval(Rect.fromCenter(center: const Offset(50, 5.4), width: 12, height: 3.2), _stroke(1.2, _P.ring));
        for (final x in [17.5, 82.5]) {
          c.drawCircle(Offset(x, 40), 6.2, _stroke(1.2, _P.ring));
        }
      case MascotSkin.phoenix:
        for (final side in [-1.0, 1.0]) {
          c.save();
          if (side > 0) {
            c.translate(100, 0);
            c.scale(-1, 1);
          }
          // A feather fin from each ear.
          final fin = Path()
            ..moveTo(15, 35)
            ..quadraticBezierTo(5, 30, 1, 22)
            ..quadraticBezierTo(8, 36, 13, 46)
            ..close();
          c.drawPath(fin, Paint()..shader = Gradient.linear(const Offset(1, 22), const Offset(14, 42), [_P.flameCore, _P.feather, _P.fireShade], [0, 0.5, 1]));
          c.drawPath(fin, _stroke(0.8, _P.fireDeep));
          // A flame decal up the torso's side.
          final decal = Path()
            ..moveTo(33, 91)
            ..quadraticBezierTo(32.5, 82, 36, 74)
            ..quadraticBezierTo(37, 81, 40, 83)
            ..quadraticBezierTo(40.5, 87, 39.5, 91)
            ..close();
          c.drawPath(decal, Paint()..shader = Gradient.linear(const Offset(0, 74), const Offset(0, 91), [_P.flameCore, _P.feather]));
          c.restore();
        }
        _flame(c, const Offset(50, 8.5), 5.5, 11);
      case MascotSkin.tycoon:
        c.drawRRect(MascotShapes.robotHead, _stroke(1.4, _P.gild));
        c.drawRRect(MascotShapes.robotTorso, _stroke(1.4, _P.gild));
        c.drawRRect(MascotShapes.robotVisor, _stroke(0.9, _P.gildShade));
        _chestPanel(c);
        _coin(c, const Offset(50, 82.5), 3.6);
        _coin(c, const Offset(50, 5), 4);
        _bowTie(c, const Offset(50, 64.5), 0.75);
    }
  }

  static void _chestPanel(Canvas c) => c.drawRRect(RRect.fromLTRBR(43.5, 79.5, 56.5, 85.5, const Radius.circular(1.5)), Paint()..color = _P.visor);

  // ───────────────────────────── Coach ─────────────────────────────

  /// Over the coach's top (already in the skin's colors): its clothes' details.
  void coachFront(Canvas c) {
    switch (this) {
      case MascotSkin.gilded:
        c.drawPath(Path()..moveTo(41, 47)..quadraticBezierTo(50, 57.5, 59, 47), _stroke(1.3, _P.gildLight));
        c.drawLine(const Offset(38.5, 75.5), const Offset(61.5, 75.5), _stroke(1.3, _P.gildLight));
        _clover(c, const Offset(57.5, 67.5), 1.5);
      case MascotSkin.cosmic:
        c.save();
        c.clipPath(MascotShapes.tank);
        c.drawCircle(const Offset(40, 58), 10, Paint()..shader = Gradient.radial(const Offset(40, 58), 10, [_P.cosmicLight.withValues(alpha: 0.6), _P.cosmicLight.withValues(alpha: 0)]));
        for (final (p, r) in const [(Offset(38, 55), 1.4), (Offset(61, 56), 1.1), (Offset(42.5, 71), 1.3), (Offset(58, 73.5), 1), (Offset(36, 64), 0.9)]) {
          twinkle(c, p, r * 1.4, _P.star);
        }
        c.restore();
        c.drawCircle(const Offset(57, 67), 2.6, Paint()..color = _P.moon);
        c.drawCircle(const Offset(58.2, 66.2), 2.3, Paint()..color = _P.cosmic);
      case MascotSkin.phoenix:
        c.save();
        c.clipPath(MascotShapes.tank);
        for (final (x, h) in const [(36.0, 8.0), (42.0, 12.0), (48.0, 9.0), (54.0, 13.0), (60.0, 8.5), (65.0, 6.0)]) {
          _flame(c, Offset(x, 78), 3.6, h, light: true);
        }
        c.restore();
      case MascotSkin.tycoon:
        // A black waistcoat over the white shirt, open in a V, gold buttons and a gold bow tie.
        c.save();
        c.clipPath(MascotShapes.tank);
        final vest = Path()
          ..moveTo(28, 44)
          ..lineTo(44, 44)
          ..lineTo(50, 63)
          ..lineTo(56, 44)
          ..lineTo(72, 44)
          ..lineTo(72, 80)
          ..lineTo(28, 80)
          ..close();
        c.drawPath(vest, Paint()..shader = Gradient.linear(const Offset(0, 46), const Offset(0, 78), [_P.onyxLight, _P.onyx, _P.onyxShade], [0, 0.3, 1]));
        c.drawPath(Path()..moveTo(44, 44)..lineTo(50, 63)..lineTo(56, 44), _stroke(0.9, _P.gildShade));
        c.drawLine(const Offset(50, 63), const Offset(50, 78), _stroke(0.6, _P.onyxDeep));
        c.restore();
        for (final y in [66.0, 70.0, 74.0]) {
          c.drawCircle(Offset(50, y), 0.95, Paint()..color = _P.gild);
        }
        _bowTie(c, const Offset(50, 49.5), 0.55);
    }
  }

  // ───────────────────────────── Shared ─────────────────────────────

  static Paint _stroke(double w, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  /// A four-leaf clover, [r] the radius of a leaf.
  static void _clover(Canvas c, Offset at, double r) {
    for (final d in const [Offset(-1, -1), Offset(1, -1), Offset(-1, 1), Offset(1, 1)]) {
      c.drawCircle(at + d * (r * 0.75), r, Paint()..color = _P.clover);
    }
    c.drawCircle(at, r * 0.55, Paint()..color = _P.cloverShade);
  }

  static void _coin(Canvas c, Offset at, double r) {
    c.drawCircle(at, r, Paint()..color = _P.coinRim);
    c.drawCircle(at, r * 0.8, Paint()..color = _P.coin);
    // An S with a bar through it.
    final s = r * 0.42;
    c.drawPath(
      Path()
        ..moveTo(at.dx + s, at.dy - s * 0.9)
        ..quadraticBezierTo(at.dx - s * 1.2, at.dy - s * 1.2, at.dx, at.dy)
        ..quadraticBezierTo(at.dx + s * 1.2, at.dy + s * 1.2, at.dx - s, at.dy + s * 0.9),
      _stroke(r * 0.16, _P.coinRim),
    );
    c.drawLine(at - Offset(0, s * 1.4), at + Offset(0, s * 1.4), _stroke(r * 0.12, _P.coinRim));
  }

  /// One flame, its base at [base]: [w] half its width, [h] its height.
  static void _flame(Canvas c, Offset base, double w, double h, {bool light = false}) {
    final tip = base - Offset(0, h);
    final flame = Path()
      ..moveTo(base.dx - w, base.dy)
      ..quadraticBezierTo(base.dx - w, base.dy - h * 0.55, tip.dx, tip.dy)
      ..quadraticBezierTo(base.dx + w, base.dy - h * 0.55, base.dx + w, base.dy)
      ..close();
    c.drawPath(flame, Paint()..shader = Gradient.linear(tip, base, light ? [_P.flameCore, _P.fireLight] : [_P.flameCore, _P.feather, _P.fireShade], light ? null : const [0, 0.5, 1]));
  }

  // ───────────────────────────── Aura ─────────────────────────────

  /// The part of the aura behind the figure (glows, flames, far coins), in the rig's 100 × 100 box.
  void paintBack(Canvas c, double t) {
    switch (aura) {
      case SkinAura.goldSparkle:
        c.drawCircle(const Offset(50, 55), 44, Paint()..shader = Gradient.radial(const Offset(50, 55), 44, [_P.goldGlow, _P.goldGlow.withValues(alpha: 0)]));
      case SkinAura.stars:
        c.drawCircle(const Offset(50, 55), 48, Paint()..shader = Gradient.radial(const Offset(50, 55), 48, [_P.nebula, _P.nebulaEdge]));
      case SkinAura.flames:
        for (var i = 0; i < 7; i++) {
          final x = 18 + i * 10.7;
          final flick = 0.7 + 0.3 * math.sin(t * 2 * math.pi * 2 + i * 1.9);
          final h = (22 + (3 - (i - 3).abs()) * 7) * flick;
          final path = Path()
            ..moveTo(x - 7, 92)
            ..quadraticBezierTo(x - 6, 92 - h * 0.6, x + 1.5 * math.sin(t * 2 * math.pi + i), 92 - h)
            ..quadraticBezierTo(x + 6, 92 - h * 0.6, x + 7, 92)
            ..close();
          c.drawPath(path, Paint()..shader = Gradient.linear(Offset(x, 92), Offset(x, 92 - h), [_P.flame, _P.flameDeep]));
        }
      case SkinAura.coins:
        c.drawCircle(const Offset(50, 55), 44, Paint()..shader = Gradient.radial(const Offset(50, 55), 44, [_P.obsidianGlow, _P.obsidianGlow.withValues(alpha: 0)]));
        _coins(c, t, back: true);
    }
  }

  /// The part of the aura in front of the figure (sparkles, embers, stars, near coins).
  void paintFront(Canvas c, double t) {
    switch (aura) {
      case SkinAura.goldSparkle:
        for (var i = 0; i < 6; i++) {
          final phase = (t + i / 6) % 1;
          final a = i * 1.05 + 0.4;
          final p = Offset(50 + math.cos(a) * 42, 52 + math.sin(a) * 38);
          twinkle(c, p, 3.6 * math.sin(phase * math.pi), _P.goldSpark);
        }
      case SkinAura.stars:
        for (var i = 0; i < 9; i++) {
          final phase = (t * 1.3 + i * 0.37) % 1;
          final p = Offset(8 + (i * 37 % 84).toDouble(), 6 + (i * 53 % 50).toDouble());
          twinkle(c, p, 2.6 * math.sin(phase * math.pi), _P.star);
        }
      case SkinAura.flames:
        for (var i = 0; i < 6; i++) {
          final phase = (t + i / 6) % 1;
          final p = Offset(20 + i * 12 + 4 * math.sin(phase * 6 + i), 88 - phase * 80);
          c.drawCircle(p, 1.6 * (1 - phase) + 0.4, Paint()..color = _P.ember.withValues(alpha: 1 - phase));
        }
      case SkinAura.coins:
        _coins(c, t, back: false);
    }
  }

  static void _coins(Canvas c, double t, {required bool back}) {
    for (var i = 0; i < 3; i++) {
      final a = t * 2 * math.pi + i * 2 * math.pi / 3;
      final depth = math.sin(a); // > 0: in front
      if ((depth > 0) == back) continue;
      final p = Offset(50 + math.cos(a) * 46, 80 + depth * 7);
      _coin(c, p, 5 + depth * 1.2);
    }
  }

  /// A four-point star sparkle.
  static void twinkle(Canvas c, Offset p, double r, Color color) {
    if (r <= 0.2) return;
    final path = Path();
    for (var k = 0; k < 8; k++) {
      final rr = k.isEven ? r : r * 0.32;
      final ang = k * math.pi / 4;
      final q = p + Offset(math.cos(ang), math.sin(ang)) * rr;
      k == 0 ? path.moveTo(q.dx, q.dy) : path.lineTo(q.dx, q.dy);
    }
    c.drawPath(path..close(), Paint()..color = color);
  }
}
