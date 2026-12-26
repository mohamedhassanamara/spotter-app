import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../../core/theme/mascot_palette.dart';
import 'mascot_finish.dart';
import 'mascot_shapes.dart';

typedef _P = MascotPalette;
typedef _F = MascotFinish;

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
enum SkinAura {
  goldSparkle,
  coins,
  flames,
  stars,

  /// Titan: heat glow, dust kicked up at the feet, bronze sparks.
  battleDust,

  /// Dragon: green-gold dragonfire round the feet, embers spiralling round the figure.
  dragonfire,

  /// Celestial: slowly turning rays of light behind, motes of light drifting up.
  divine,

  /// Olympian: a royal-blue storm glow, lightning cracking either side, electric sparks.
  storm,
}

/// A special Spotter (sold in the store). Not a recolor: each one is designed for every character. The blob trades its
/// headband for the skin's own pieces (a crown, a planet's ring, a flame crest and wings, a top hat and monocle), the robot
/// gets new plating with its details, and the coach new clothes (his skin and hair stay his). Plus an [aura] around the figure,
/// looping with the rig's effect clock.
enum MascotSkin {
  gilded('mascot:gilded', SkinAura.goldSparkle),
  cosmic('mascot:cosmic', SkinAura.stars),
  phoenix('mascot:phoenix', SkinAura.flames),
  tycoon('mascot:tycoon', SkinAura.coins),

  /// Free, for strong high-level lifters: a Spartan in bronze and crimson.
  titan('mascot:titan', SkinAura.battleDust),

  /// Free, and the hardest to earn: a god of Olympus in white, gold laurel and royal blue, lightning at hand.
  olympian('mascot:olympian', SkinAura.storm),

  /// Mythic: a dragon costume in emerald and molten gold.
  dragon('mascot:dragon', SkinAura.dragonfire),

  /// Mythic: a celestial being in white and gold, haloed and winged.
  celestial('mascot:celestial', SkinAura.divine);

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
        MascotSkin.titan => const RigLook(
            bodyLight: _P.crimsonLight, body: _P.crimson, bodyShade: _P.crimsonShade, bodyDeep: _P.crimsonDeep,
            topLight: _P.bronzeLight, top: _P.bronze, topShade: _P.bronzeShade, topDeep: _P.bronzeDeep,
            shellShine: _P.bronzeLight, shell: _P.bronze, shellShade: _P.bronzeShade,
            led: _P.titanLed, ledGlow: _P.titanLedGlow,
            gear: _P.leather, gearShade: _P.leatherShade, stripe: _P.bronzeLight,
            brow: _P.ink, line: _P.ink,
          ),
        MascotSkin.olympian => const RigLook(
            bodyLight: _P.royalLight, body: _P.royal, bodyShade: _P.royalShade, bodyDeep: _P.royalDeep,
            topLight: _P.robe, top: _P.robe, topShade: _P.robeShade, topDeep: _P.robeDeep,
            shellShine: _P.robe, shell: _P.robe, shellShade: _P.robeShade,
            led: _P.olympLed, ledGlow: _P.olympLedGlow,
            gear: _P.laurel, gearShade: _P.laurelShade, stripe: _P.laurelLight,
            brow: _P.ink, line: _P.ink,
          ),
        MascotSkin.dragon => const RigLook(
            bodyLight: _P.moltenLight, body: _P.molten, bodyShade: _P.moltenDeep, bodyDeep: _P.dragonDeep,
            topLight: _P.dragonLight, top: _P.dragon, topShade: _P.dragonShade, topDeep: _P.dragonDeep,
            shellShine: _P.dragonLight, shell: _P.dragon, shellShade: _P.dragonShade,
            led: _P.dragonLed, ledGlow: _P.dragonLedGlow,
            gear: _P.molten, gearShade: _P.moltenDeep, stripe: _P.moltenLight,
            brow: _P.ink, line: _P.ink,
          ),
        MascotSkin.celestial => const RigLook(
            bodyLight: _P.sky, body: _P.sky, bodyShade: _P.skyShade, bodyDeep: _P.skyDeep,
            topLight: _P.robe, top: _P.robe, topShade: _P.robeShade, topDeep: _P.robeDeep,
            shellShine: _P.robe, shell: _P.robe, shellShade: _P.robeShade,
            led: _P.celestialLed, ledGlow: _P.celestialLedGlow,
            gear: _P.gild, gearShade: _P.gildShade, stripe: _P.gildLight,
            brow: _P.ink, line: _P.ink,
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
        _F.volume(c, cape, depth: 5, dark: 0.3, light: 0.25, bounce: 0);
        c.drawPath(cape, _stroke(1, _P.capeShade));
      case MascotSkin.phoenix:
        _wings(c, const Offset(9, 3));
      case MascotSkin.titan:
        // A long crimson cape, and a round bronze shield slung on the back.
        final cape = Path()
          ..moveTo(36, 59)
          ..quadraticBezierTo(17, 78, 13, 97)
          ..quadraticBezierTo(50, 101, 87, 97)
          ..quadraticBezierTo(83, 78, 64, 59)
          ..close();
        c.drawPath(cape, Paint()..shader = Gradient.linear(const Offset(0, 59), const Offset(0, 98), [_P.crimsonLight, _P.crimson, _P.crimsonShade], [0, 0.35, 1]));
        for (final x in [30.0, 50.0, 70.0]) {
          c.drawPath(Path()..moveTo(50 + (x - 50) * 0.3, 62)..quadraticBezierTo(x, 80, x * 1.1 - 5, 97), _stroke(0.9, _P.crimsonShade));
        }
        _F.volume(c, cape, depth: 5, dark: 0.3, light: 0.25, bounce: 0);
        c.drawPath(cape, _stroke(1, _P.crimsonDeep));
        _titanShield(c, const Offset(75, 71), 11);
      case MascotSkin.olympian:
        // A royal-blue cape from gold shoulder clasps.
        final cape = Path()
          ..moveTo(35, 59)
          ..quadraticBezierTo(18, 77, 14, 97)
          ..quadraticBezierTo(50, 100.5, 86, 97)
          ..quadraticBezierTo(82, 77, 65, 59)
          ..close();
        c.drawPath(cape, Paint()..shader = Gradient.linear(const Offset(0, 59), const Offset(0, 98), [_P.royalLight, _P.royal, _P.royalShade], [0, 0.35, 1]));
        _F.volume(c, cape, depth: 5, dark: 0.3, light: 0.25, bounce: 0);
        c.drawPath(cape, _stroke(1, _P.royalDeep));
        _meander(c, 16.5, 83.5, 94.5, 1.6, _P.laurel);
      case MascotSkin.dragon:
        _dragonTail(c);
        _batWings(c);
      case MascotSkin.celestial:
        _angelWings(c, root: const Offset(33, 62), scale: 1);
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
        MascotSkin.titan => _P.leather,
        MascotSkin.olympian => _P.laurel,
        MascotSkin.dragon => _P.dragonDeep,
        MascotSkin.celestial => _P.gild,
      };

  /// The outfit's sleeves: (sleeve, its outline, the hand).
  (Color, Color, Color) get blobSleeves => switch (this) {
        MascotSkin.gilded => (_P.gild, _P.gildDeep, _P.mint),
        MascotSkin.cosmic => (_P.suit, _P.suitDeep, _P.suit),
        MascotSkin.phoenix => (_P.fire, _P.fireDeep, _P.fireLight),
        MascotSkin.tycoon => (_P.onyx, _P.onyxDeep, _P.mint),
        MascotSkin.titan => (_P.bronze, _P.bronzeDeep, _P.mint),
        MascotSkin.olympian => (_P.robe, _P.robeDeep, _P.mint),
        MascotSkin.dragon => (_P.dragon, _P.dragonDeep, _P.mint),
        MascotSkin.celestial => (_P.robe, _P.skyShade, _P.mint),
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
      case MascotSkin.titan:
        // A bronze muscle cuirass, a crimson belt, a skirt of leather strips (pteruges).
        fill([_P.bronzeLight, _P.bronze, _P.bronzeShade], _P.bronzeDeep);
        c.save();
        c.clipPath(torso);
        for (var k = 0; k < 8; k++) {
          final x = 30.0 + k * 5.2;
          c.drawRRect(RRect.fromLTRBR(x, 80, x + 4.4, 89, const Radius.circular(1.2)), Paint()..color = k.isEven ? _P.leather : _P.leatherShade);
        }
        c.drawRect(const Rect.fromLTRB(28, 77, 72, 80.5), Paint()..color = _P.crimson);
        c.restore();
        c.drawPath(Path()..moveTo(37, 66)..quadraticBezierTo(43, 71, 49.3, 67.5), _stroke(1.1, _P.bronzeShade));
        c.drawPath(Path()..moveTo(63, 66)..quadraticBezierTo(57, 71, 50.7, 67.5), _stroke(1.1, _P.bronzeShade));
        c.drawLine(const Offset(50, 69), const Offset(50, 76), _stroke(0.9, _P.bronzeShade));
        c.drawLine(const Offset(45.5, 73), const Offset(54.5, 73), _stroke(0.8, _P.bronzeShade));
        for (final x in [36.0, 64.0]) {
          c.drawCircle(Offset(x, 62), 2, Paint()..color = _P.bronzeDeep);
          c.drawCircle(Offset(x - 0.4, 61.6), 0.8, Paint()..color = _P.bronzeLight);
        }
      case MascotSkin.olympian:
        // A white chiton: a gold meander at the hem, a royal-blue sash, a gold brooch with a bolt.
        fill([_P.robe, _P.robe, _P.robeShade], _P.robeDeep);
        c.save();
        c.clipPath(torso);
        c.drawRect(const Rect.fromLTRB(28, 82, 72, 90), Paint()..color = _P.royal);
        _meander(c, 30, 70, 85.5, 1.4, _P.laurel);
        for (var x = 36.0; x < 66; x += 5) {
          c.drawLine(Offset(x, 62), Offset(x + 1.5, 81), _stroke(0.5, _P.robeShade));
        }
        final sash = Path()
          ..moveTo(58, 58)
          ..lineTo(64, 58)
          ..lineTo(36, 83)
          ..lineTo(30, 81)
          ..close();
        c.drawPath(sash, Paint()..color = _P.royalShade);
        c.restore();
        _brooch(c, const Offset(60, 62.5), 3.4);
      case MascotSkin.dragon:
        // An emerald scale suit with molten-gold belly plates and a gold collar.
        fill([_P.dragonLight, _P.dragon, _P.dragonShade], _P.dragonDeep);
        c.save();
        c.clipPath(torso);
        _scales(c, const Rect.fromLTRB(28, 58, 72, 90), 5.2, _P.dragonDeep.withValues(alpha: 0.55));
        final belly = RRect.fromLTRBR(42, 63, 58, 90, const Radius.circular(6));
        c.drawRRect(belly, Paint()..shader = Gradient.linear(const Offset(0, 63), const Offset(0, 88), [_P.moltenLight, _P.molten, _P.moltenDeep], [0, 0.4, 1]));
        for (var y = 68.0; y < 88; y += 4.2) {
          c.drawPath(Path()..moveTo(42.5, y)..quadraticBezierTo(50, y + 2.2, 57.5, y), _stroke(0.8, _P.moltenDeep));
        }
        c.restore();
        c.drawPath(Path()..moveTo(37, 60.5)..quadraticBezierTo(50, 67, 63, 60.5), _stroke(2.4, _P.molten));
        c.drawPath(Path()..moveTo(37, 60.5)..quadraticBezierTo(50, 67, 63, 60.5), _stroke(0.7, _P.moltenDeep));
      case MascotSkin.celestial:
        // A white robe: a gold collar, a sky-blue sash with a star, a gold constellation, a sky hem.
        fill([_P.robe, _P.robe, _P.robeShade], _P.robeDeep);
        c.save();
        c.clipPath(torso);
        c.drawRect(const Rect.fromLTRB(28, 83.5, 72, 90), Paint()..color = _P.sky);
        c.drawLine(const Offset(28, 83.3), const Offset(72, 83.3), _stroke(1, _P.gild));
        final sash = Path()
          ..moveTo(36, 58)
          ..lineTo(42, 58)
          ..lineTo(70, 82)
          ..lineTo(64, 84)
          ..close();
        c.drawPath(sash, Paint()..color = _P.skyShade);
        c.drawPath(Path()..moveTo(42, 58)..lineTo(70, 82), _stroke(0.7, _P.sky));
        final stars = const [Offset(36, 70), Offset(39.5, 74.5), Offset(36.5, 79), Offset(42, 80)];
        for (var k = 0; k < stars.length - 1; k++) {
          c.drawLine(stars[k], stars[k + 1], _stroke(0.45, _P.gildShade));
        }
        for (final p in stars) {
          twinkle(c, p, 1.5, _P.gild);
        }
        c.restore();
        final collar = Path()
          ..moveTo(38, 59)
          ..quadraticBezierTo(50, 72, 62, 59);
        c.drawPath(collar, _stroke(2.6, _P.gild));
        c.drawPath(collar, _stroke(0.7, _P.gildDeep));
        twinkle(c, const Offset(56, 70), 3.2, _P.halo);
        c.drawCircle(const Offset(56, 70), 1.1, Paint()..color = _P.gild);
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
        _F.volume(c, hood, depth: 4.4, dark: 0.26, light: 0.5, bounce: 0.2);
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
      case MascotSkin.titan:
        _titanHelmet(c);
      case MascotSkin.olympian:
        // A gold laurel wreath where the headband was.
        _laurelWreath(c, const Offset(50, 25), 37, 13, leaf: 6.4);
      case MascotSkin.dragon:
        _dragonHood(c);
      case MascotSkin.celestial:
        // A gold circlet with a star where the headband was, a halo floating above.
        c.save();
        c.clipPath(MascotShapes.blobHead);
        final band = Path()
          ..moveTo(10, 27)
          ..quadraticBezierTo(50, 6, 90, 27);
        c.drawPath(band, _stroke(4, _P.gild));
        c.drawPath(band, _stroke(1, _P.gildLight));
        c.restore();
        twinkle(c, const Offset(50, 17), 5.2, _P.gildDeep);
        twinkle(c, const Offset(50, 17), 4.2, _P.halo);
        c.drawCircle(const Offset(50, 17), 1.4, Paint()..color = _P.sky);
        _halo(c, const Offset(50, 2.5), 36, 8.5);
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
      case MascotSkin.titan:
      case MascotSkin.olympian:
      case MascotSkin.dragon:
      case MascotSkin.celestial:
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
    c.drawPath(crown, _F.metal(const Offset(38, 3), const Offset(60, 25), _P.gildLight, _P.gild, _P.gildShade));
    _F.volume(c, crown, depth: 2.4, light: 0.6);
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
        _F.volume(c, feather, depth: 2, dark: 0.18, light: 0.5, bounce: 0);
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
    _F.rounded(c, crown, depth: 3, light: 0.35);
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


  /// A Spartan helmet: a bronze dome with cheek guards round the face, a crimson horsehair crest on top.
  static void _titanHelmet(Canvas c) {
    final cover = Path()
      ..moveTo(5, 0)
      ..lineTo(95, 0)
      ..lineTo(95, 60)
      ..lineTo(81, 58)
      ..quadraticBezierTo(80, 36, 76, 27)
      ..quadraticBezierTo(50, 12, 24, 27)
      ..quadraticBezierTo(20, 36, 19, 58)
      ..lineTo(5, 60)
      ..close();
    final helmet = Path.combine(PathOperation.intersect, MascotShapes.blobHead, cover);
    _crestFan(c, const Offset(50, 14), 24, 19);
    c.drawPath(helmet, Paint()..shader = Gradient.linear(const Offset(0, 10), const Offset(0, 58), [_P.bronzeLight, _P.bronze, _P.bronzeShade], [0, 0.35, 1]));
    _F.volume(c, helmet, depth: 4.4, dark: 0.3, light: 0.6, bounce: 0.2);
    c.drawPath(helmet, _stroke(1.3, _P.bronzeDeep));
    // The rim round the face opening, a ridge over the brow, rivets.
    final rim = Path()
      ..moveTo(19, 57)
      ..quadraticBezierTo(20, 36, 24, 27)
      ..quadraticBezierTo(50, 12, 76, 27)
      ..quadraticBezierTo(80, 36, 81, 57);
    c.drawPath(rim, _stroke(2.6, _P.bronzeDeep));
    c.drawPath(rim, _stroke(1, _P.bronzeLight));
    c.drawPath(Path()..moveTo(27, 19)..quadraticBezierTo(50, 7, 73, 19), _stroke(0.9, _P.bronzeShade));
    for (final p in const [Offset(19.5, 34), Offset(80.5, 34), Offset(18, 46), Offset(82, 46), Offset(30, 19.5), Offset(70, 19.5)]) {
      c.drawCircle(p, 1.2, Paint()..color = _P.bronzeDeep);
      c.drawCircle(p - const Offset(0.35, 0.35), 0.5, Paint()..color = _P.bronzeLight);
    }
    c.drawOval(Rect.fromCenter(center: const Offset(34, 15.5), width: 9, height: 3.4), Paint()..color = _P.shine.withValues(alpha: 0.35));
  }

  /// A transverse horsehair crest: a crimson fan [h] tall, [w] either side of [base], on a bronze mount.
  static void _crestFan(Canvas c, Offset base, double w, double h) {
    final fan = Path()
      ..moveTo(base.dx - w, base.dy)
      ..cubicTo(base.dx - w, base.dy - h * 1.2, base.dx + w, base.dy - h * 1.2, base.dx + w, base.dy)
      ..close();
    c.drawPath(fan, Paint()..shader = Gradient.linear(Offset(0, base.dy - h), Offset(0, base.dy), [_P.crimsonLight, _P.crimson, _P.crimsonShade], [0, 0.45, 1]));
    c.save();
    c.clipPath(fan);
    for (var k = -10; k <= 10; k++) {
      final a = -math.pi / 2 + k * 0.15;
      c.drawLine(base + Offset(0, h * 0.4), base + Offset(math.cos(a) * w * 1.3, math.sin(a) * h * 1.3), _stroke(0.55, k.isEven ? _P.crimsonShade : _P.crimsonLight));
    }
    c.restore();
    _F.volume(c, fan, depth: 3.4, dark: 0.3, light: 0.35);
    c.drawPath(fan, _stroke(1, _P.crimsonDeep));
    c.drawRRect(RRect.fromLTRBR(base.dx - w * 0.35, base.dy - 2.2, base.dx + w * 0.35, base.dy + 1.2, const Radius.circular(1.2)), Paint()..color = _P.bronze);
    c.drawRRect(RRect.fromLTRBR(base.dx - w * 0.35, base.dy - 2.2, base.dx + w * 0.35, base.dy + 1.2, const Radius.circular(1.2)), _stroke(0.7, _P.bronzeDeep));
  }

  /// A round bronze hoplite shield with a crimson lambda.
  static void _titanShield(Canvas c, Offset at, double r) {
    c.drawCircle(at, r, Paint()..color = _P.bronzeDeep);
    c.drawCircle(at, r * 0.9, Paint()..shader = Gradient.linear(at - Offset(r, r), at + Offset(r, r), [_P.bronzeLight, _P.bronze, _P.bronzeShade], [0, 0.45, 1]));
    c.drawCircle(at, r * 0.72, _stroke(r * 0.06, _P.bronzeShade));
    c.drawPath(
      Path()
        ..moveTo(at.dx - r * 0.38, at.dy + r * 0.4)
        ..lineTo(at.dx, at.dy - r * 0.42)
        ..lineTo(at.dx + r * 0.38, at.dy + r * 0.4),
      _stroke(r * 0.17, _P.crimson),
    );
  }

  /// A dragon's hood: emerald scales round the face with a gold rim, ivory horns, gold spines and jade ear frills.
  static void _dragonHood(Canvas c) {
    // Behind the hood: the frills and spines, their roots hidden by it.
    _mirrored(c, () {
      final frill = Path()
        ..moveTo(18, 30)
        ..lineTo(3, 22)
        ..quadraticBezierTo(9, 31, 4, 37)
        ..quadraticBezierTo(10, 41, 5, 49)
        ..lineTo(18, 50)
        ..close();
      c.drawPath(frill, Paint()..shader = Gradient.linear(const Offset(3, 30), const Offset(18, 40), [_P.membraneLight, _P.membrane]));
      c.drawPath(frill, _stroke(0.8, _P.dragonDeep));
      for (final tip in const [Offset(3, 22), Offset(4, 37), Offset(5, 49)]) {
        c.drawLine(const Offset(17, 40), tip, _stroke(1, _P.molten));
      }
    });
    for (final (x, h) in const [(42.0, 7.0), (50.0, 10.0), (58.0, 7.0)]) {
      _spike(c, Offset(x, 13 - (x - 50).abs() * 0.15), 3.4, h);
    }
    final hole = Path()..addOval(Rect.fromCenter(center: const Offset(50, 43), width: 58, height: 42));
    final hood = Path.combine(PathOperation.difference, MascotShapes.blobHead, hole);
    c.drawPath(hood, Paint()..shader = Gradient.linear(const Offset(0, 10), const Offset(0, 65), [_P.dragonLight, _P.dragon, _P.dragonShade], [0, 0.4, 1]));
    c.save();
    c.clipPath(hood);
    _scales(c, const Rect.fromLTRB(12, 8, 88, 66), 6, _P.dragonDeep.withValues(alpha: 0.45));
    c.restore();
    _F.volume(c, hood, depth: 4.4, dark: 0.3, light: 0.45, bounce: 0.2);
    c.drawPath(MascotShapes.blobHead, _stroke(1.4, _P.dragonDeep));
    c.drawPath(hole, _stroke(3, _P.molten));
    c.drawPath(hole, _stroke(0.8, _P.moltenDeep));
    _mirrored(c, () => _horn(c, const Offset(31, 19), const Offset(20, 12), const Offset(17, -2), 4.2));
  }

  /// An ivory horn from [base] (half-width [w]) curving through [ctrl] to [tip].
  static void _horn(Canvas c, Offset base, Offset ctrl, Offset tip, double w) {
    final horn = Path()
      ..moveTo(base.dx - w, base.dy + w * 0.3)
      ..quadraticBezierTo(ctrl.dx - w * 0.5, ctrl.dy + w * 0.4, tip.dx, tip.dy)
      ..quadraticBezierTo(ctrl.dx + w * 0.7, ctrl.dy + w * 0.9, base.dx + w, base.dy - w * 0.3)
      ..close();
    c.drawPath(horn, Paint()..shader = Gradient.linear(tip, base, [_P.horn, _P.horn, _P.hornShade], [0, 0.4, 1]));
    _F.volume(c, horn, depth: 1.8, dark: 0.3);
    c.drawPath(horn, _stroke(0.8, _P.dragonDeep));
    for (final f in [0.35, 0.6]) {
      final a = Offset.lerp(Offset.lerp(base, ctrl, f)!, Offset.lerp(ctrl, tip, f)!, f)!;
      c.drawLine(a - Offset(w * 0.55, -w * 0.15), a + Offset(w * 0.55, -w * 0.15), _stroke(0.6, _P.hornShade));
    }
  }

  /// A gold spine, its base at [base].
  static void _spike(Canvas c, Offset base, double w, double h) {
    final spike = Path()
      ..moveTo(base.dx - w, base.dy)
      ..quadraticBezierTo(base.dx - w * 0.2, base.dy - h * 0.5, base.dx, base.dy - h)
      ..quadraticBezierTo(base.dx + w * 0.2, base.dy - h * 0.5, base.dx + w, base.dy)
      ..close();
    c.drawPath(spike, Paint()..shader = Gradient.linear(base - Offset(0, h), base, [_P.moltenLight, _P.molten, _P.moltenDeep], [0, 0.5, 1]));
    _F.volume(c, spike, depth: 1.8, light: 0.5);
    c.drawPath(spike, _stroke(0.7, _P.moltenDeep));
  }

  /// Rows of scallops (scales) over [area], [size] across.
  static void _scales(Canvas c, Rect area, double size, Color color) {
    final paint = _stroke(0.6, color);
    var row = 0;
    for (var y = area.top; y < area.bottom; y += size * 0.75, row++) {
      for (var x = area.left + (row.isOdd ? size / 2 : 0); x < area.right; x += size) {
        c.drawArc(Rect.fromCenter(center: Offset(x, y), width: size, height: size * 0.9), 0.15, math.pi - 0.3, false, paint);
      }
    }
  }

  /// Membrane wings with gold bones, from the blob's back.
  static void _batWings(Canvas c) {
    _mirrored(c, () {
      const root = Offset(36, 60), elbow = Offset(19, 42), tip = Offset(1, 16), f1 = Offset(0, 46), f2 = Offset(7, 64);
      final wing = Path()
        ..moveTo(root.dx, root.dy)
        ..quadraticBezierTo(25, 46, elbow.dx, elbow.dy)
        ..lineTo(tip.dx, tip.dy)
        ..quadraticBezierTo(9, 33, f1.dx, f1.dy)
        ..quadraticBezierTo(12, 53, f2.dx, f2.dy)
        ..quadraticBezierTo(22, 62, 34, 70)
        ..close();
      c.drawPath(wing, Paint()..shader = Gradient.linear(tip, root, [_P.membraneLight, _P.membrane, _P.dragonShade], [0, 0.5, 1]));
      _F.volume(c, wing, depth: 3, light: 0.3);
      c.drawPath(wing, _stroke(0.9, _P.dragonDeep));
      final bone = _stroke(1.5, _P.molten);
      c.drawPath(Path()..moveTo(root.dx, root.dy)..quadraticBezierTo(25, 46, elbow.dx, elbow.dy)..lineTo(tip.dx, tip.dy), bone);
      c.drawLine(elbow, f1, _stroke(1.1, _P.molten));
      c.drawLine(elbow, f2, _stroke(1.1, _P.molten));
      c.drawCircle(elbow, 1.6, Paint()..color = _P.moltenLight);
      _horn(c, tip + const Offset(1.5, 3), tip + const Offset(-0.5, 0), tip + const Offset(1, -4), 1.4);
    });
  }

  /// A dragon's tail curling out from behind the blob, a gold spade at its end.
  static void _dragonTail(Canvas c) {
    final tail = Path()
      ..moveTo(58, 84)
      ..quadraticBezierTo(80, 98, 88, 86)
      ..quadraticBezierTo(93, 78, 88, 72);
    c.drawPath(tail, _stroke(7, _P.dragonDeep));
    c.drawPath(tail, _stroke(5.4, _P.dragon));
    c.drawPath(tail, _stroke(1.4, _P.dragonLight));
    final spade = Path()
      ..moveTo(88, 74)
      ..quadraticBezierTo(81, 70, 85, 63)
      ..lineTo(88.5, 64.5)
      ..lineTo(93, 63)
      ..quadraticBezierTo(95, 70, 88, 74)
      ..close();
    c.drawPath(spade, Paint()..shader = Gradient.linear(const Offset(0, 63), const Offset(0, 74), [_P.moltenLight, _P.molten, _P.moltenDeep], [0, 0.5, 1]));
    _F.volume(c, spade, depth: 2);
    c.drawPath(spade, _stroke(0.8, _P.moltenDeep));
  }

  /// White feathered wings rising from [root] (the left wing's; the right mirrors it), five long feathers a side.
  static void _angelWings(Canvas c, {required Offset root, required double scale}) {
    const tips = [Offset(-23, 13), Offset(-29, 0), Offset(-32, -15), Offset(-32, -30), Offset(-28, -45)];
    _mirrored(c, () {
      for (var i = 0; i < tips.length; i++) {
        final r = root + Offset(0, (2 - i) * 2.5 * scale);
        final tip = root + tips[i] * scale;
        final d = tip - r;
        final n = Offset(-d.dy, d.dx) / d.distance * (4.6 * scale);
        final feather = Path()
          ..moveTo(r.dx + n.dx, r.dy + n.dy)
          ..quadraticBezierTo(r.dx + d.dx * 0.6 + n.dx * 1.3, r.dy + d.dy * 0.6 + n.dy * 1.3, tip.dx, tip.dy)
          ..quadraticBezierTo(r.dx + d.dx * 0.6 - n.dx * 1.1, r.dy + d.dy * 0.6 - n.dy * 1.1, r.dx - n.dx, r.dy - n.dy)
          ..close();
        c.drawPath(feather, Paint()..shader = Gradient.linear(tip, r, [_P.robe, _P.robe, _P.robeShade], [0, 0.5, 1]));
        _F.volume(c, feather, depth: 2, dark: 0.18, light: 0.5, bounce: 0);
        c.drawPath(feather, _stroke(0.8 * scale, _P.robeDeep));
        c.drawLine(r + d * 0.2, r + d * 0.8, _stroke(0.6 * scale, _P.sky));
      }
      // The wing's shoulder, over the feathers' roots.
      final arm = Path()
        ..moveTo(root.dx + 3 * scale, root.dy + 6 * scale)
        ..quadraticBezierTo(root.dx - 16 * scale, root.dy - 4 * scale, root.dx - 24 * scale, root.dy - 40 * scale)
        ..quadraticBezierTo(root.dx - 6 * scale, root.dy - 20 * scale, root.dx + 3 * scale, root.dy - 6 * scale)
        ..close();
      c.drawPath(arm, Paint()..shader = Gradient.linear(root - Offset(20 * scale, 30 * scale), root, [_P.robe, _P.robeShade]));
      c.drawPath(arm, _stroke(0.8 * scale, _P.robeDeep));
      c.drawPath(Path()..moveTo(root.dx + 1 * scale, root.dy)..quadraticBezierTo(root.dx - 12 * scale, root.dy - 6 * scale, root.dx - 22 * scale, root.dy - 36 * scale), _stroke(0.9 * scale, _P.gild));
    });
  }

  /// A glowing gold halo, an ellipse [w] × [h] round [at].
  static void _halo(Canvas c, Offset at, double w, double h) {
    final ring = Rect.fromCenter(center: at, width: w, height: h);
    c.drawOval(ring, _stroke(5, _P.haloGlow)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
    c.drawOval(ring, _stroke(2.8, _P.gild));
    c.drawOval(ring, _stroke(1.2, _P.halo));
  }

  /// Draws [draw] for the left side, then mirrored for the right.
  static void _mirrored(Canvas c, void Function() draw) {
    draw();
    c.save();
    c.translate(100, 0);
    c.scale(-1, 1);
    draw();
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
      case MascotSkin.titan:
        // A bronze war-helm: a crimson crest over the antenna, bronze guards on the ears, rivets; a hoplite shield on the
        // chest, a belt and leather strips at the hem.
        _crestFan(c, const Offset(50, 16), 21, 18);
        c.drawRRect(MascotShapes.robotVisor.inflate(1.6), _stroke(1.4, _P.bronzeDeep));
        for (final x in [17.5, 82.5]) {
          c.drawCircle(Offset(x, 40), 6.8, Paint()..color = _P.bronzeDeep);
          c.drawCircle(Offset(x, 40), 5.8, Paint()..shader = Gradient.linear(Offset(x - 5, 35), Offset(x + 5, 45), [_P.bronzeLight, _P.bronzeShade]));
          c.drawCircle(Offset(x, 40), 2.2, Paint()..color = _P.crimson);
        }
        for (final p in const [Offset(24, 19.5), Offset(76, 19.5), Offset(24, 58.5), Offset(76, 58.5), Offset(36, 68), Offset(64, 68)]) {
          c.drawCircle(p, 1.3, Paint()..color = _P.bronzeDeep);
          c.drawCircle(p - const Offset(0.4, 0.4), 0.55, Paint()..color = _P.bronzeLight);
        }
        c.save();
        c.clipRRect(MascotShapes.robotTorso);
        for (var k = 0; k < 8; k++) {
          final x = 31.0 + k * 4.75;
          c.drawRRect(RRect.fromLTRBR(x + 0.3, 88.6, x + 4.4, 94, const Radius.circular(1)), Paint()..color = k.isEven ? _P.leather : _P.leatherShade);
        }
        c.drawRect(const Rect.fromLTRB(30, 86.6, 70, 88.8), Paint()..color = _P.crimson);
        c.restore();
        _titanShield(c, const Offset(50, 81), 5.6);
      case MascotSkin.olympian:
        // Pearl plating trimmed in gold, a laurel round the head, royal-blue ear guards, a bolt in the chest light and on the
        // antenna, a meander at the hem.
        for (final x in [17.5, 82.5]) {
          c.drawCircle(Offset(x, 40), 6.4, Paint()..color = _P.royalDeep);
          c.drawCircle(Offset(x, 40), 5.4, Paint()..shader = Gradient.linear(Offset(x - 5, 35), Offset(x + 5, 45), [_P.royalLight, _P.royalShade]));
          c.drawCircle(Offset(x, 40), 1.8, Paint()..color = _P.laurel);
        }
        c.drawRRect(MascotShapes.robotHead, _stroke(1.4, _P.laurel));
        c.drawRRect(MascotShapes.robotTorso, _stroke(1.4, _P.laurel));
        c.drawRRect(MascotShapes.robotVisor.inflate(1.3), _stroke(1, _P.royal));
        c.save();
        c.clipRRect(MascotShapes.robotTorso);
        c.drawRect(const Rect.fromLTRB(30, 87, 70, 93), Paint()..color = _P.royal);
        _meander(c, 33, 67, 89.6, 1.2, _P.laurel);
        c.restore();
        _laurelWreath(c, const Offset(50, 20), 33, 7, leaf: 5.2);
        _chestPanel(c);
        _bolt(c, const Offset(50, 79.6), 6.2, 2.2);
        c.drawCircle(const Offset(50, 5), 4.6, Paint()..color = _P.boltGlow);
        _bolt(c, const Offset(50, 0.8), 8.6, 2.8);
      case MascotSkin.dragon:
        // Ivory horns and gold spines on the head, jade frills for ears, scales on the plating, a dragon pearl on the
        // antenna and a gold scale in the chest light.
        _mirrored(c, () {
          final frill = Path()
            ..moveTo(16, 33)
            ..lineTo(3, 25)
            ..quadraticBezierTo(8, 33, 4, 40)
            ..quadraticBezierTo(9, 43, 5, 51)
            ..lineTo(16, 47)
            ..close();
          c.drawPath(frill, Paint()..shader = Gradient.linear(const Offset(3, 30), const Offset(16, 40), [_P.membraneLight, _P.membrane]));
          c.drawPath(frill, _stroke(0.8, _P.dragonDeep));
          for (final tip in const [Offset(3, 25), Offset(4, 40), Offset(5, 51)]) {
            c.drawLine(const Offset(15, 40), tip, _stroke(1, _P.molten));
          }
          c.drawCircle(const Offset(17.5, 40), 3, Paint()..color = _P.moltenDeep);
        });
        c.save();
        c.clipPath(Path.combine(PathOperation.difference, Path()..addRRect(MascotShapes.robotHead), Path()..addRRect(MascotShapes.robotVisor.inflate(1.5))));
        _scales(c, const Rect.fromLTRB(16, 14, 84, 66), 6, _P.dragonDeep.withValues(alpha: 0.4));
        c.restore();
        c.save();
        c.clipRRect(MascotShapes.robotTorso);
        _scales(c, const Rect.fromLTRB(28, 64, 72, 94), 6, _P.dragonDeep.withValues(alpha: 0.4));
        c.restore();
        for (final x in [38.0, 62.0]) {
          _spike(c, Offset(x, 15.5), 3.2, 7);
        }
        _mirrored(c, () => _horn(c, const Offset(28, 18), const Offset(20, 9), const Offset(14, -3), 4));
        _chestPanel(c);
        final scale = Path()
          ..moveTo(50, 79)
          ..quadraticBezierTo(55.5, 80, 54.5, 83)
          ..quadraticBezierTo(53, 85.5, 50, 86.5)
          ..quadraticBezierTo(47, 85.5, 45.5, 83)
          ..quadraticBezierTo(44.5, 80, 50, 79)
          ..close();
        c.drawPath(scale, Paint()..color = _P.molten);
        c.drawCircle(const Offset(50, 82.6), 1.4, Paint()..color = _P.dragonLight);
        c.drawCircle(const Offset(50, 5), 4.4, Paint()..color = _P.moltenDeep);
        c.drawCircle(const Offset(50, 5), 3.6, Paint()..shader = Gradient.radial(const Offset(48.8, 3.8), 4, [_P.moltenLight, _P.molten]));
        c.drawCircle(const Offset(48.7, 3.7), 0.9, Paint()..color = _P.shine);
      case MascotSkin.celestial:
        // Pearl plating trimmed in gold and sky blue, little feathered wings for ears, a halo over the antenna's star, a gold
        // star in the chest light, a constellation on the plating.
        _mirrored(c, () {
          for (final (tip, w) in const [(Offset(3, 22), 3.2), (Offset(1, 32), 2.8), (Offset(3, 42), 2.4)]) {
            const root = Offset(17, 40);
            final d = tip - root;
            final n = Offset(-d.dy, d.dx) / d.distance * w;
            final f = Path()
              ..moveTo(root.dx + n.dx, root.dy + n.dy)
              ..quadraticBezierTo(root.dx + d.dx * 0.6 + n.dx * 1.2, root.dy + d.dy * 0.6 + n.dy * 1.2, tip.dx, tip.dy)
              ..quadraticBezierTo(root.dx + d.dx * 0.6 - n.dx, root.dy + d.dy * 0.6 - n.dy, root.dx - n.dx, root.dy - n.dy)
              ..close();
            c.drawPath(f, Paint()..shader = Gradient.linear(tip, root, [_P.robe, _P.robeShade]));
            c.drawPath(f, _stroke(0.7, _P.robeDeep));
          }
          c.drawCircle(const Offset(17.5, 40), 3.2, Paint()..color = _P.gild);
          c.drawCircle(const Offset(17.5, 40), 1.4, Paint()..color = _P.sky);
        });
        c.drawRRect(MascotShapes.robotHead, _stroke(1.4, _P.gild));
        c.drawRRect(MascotShapes.robotVisor.inflate(1.3), _stroke(1, _P.sky));
        c.drawRRect(MascotShapes.robotTorso, _stroke(1.4, _P.gild));
        c.drawRRect(MascotShapes.robotTorso.deflate(2.2), _stroke(0.8, _P.sky));
        for (final pts in const [[Offset(35, 72), Offset(38.5, 77), Offset(36, 83), Offset(40, 87)], [Offset(65, 71), Offset(62, 76), Offset(64.5, 81)]]) {
          for (var k = 0; k < pts.length - 1; k++) {
            c.drawLine(pts[k], pts[k + 1], _stroke(0.45, _P.gildShade));
          }
          for (final p in pts) {
            twinkle(c, p, 1.5, _P.gild);
          }
        }
        _chestPanel(c);
        twinkle(c, const Offset(50, 82.5), 4.2, _P.halo);
        twinkle(c, const Offset(50, 5), 5.4, _P.halo);
        _halo(c, const Offset(50, 6.5), 34, 7);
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
      case MascotSkin.titan:
        // Over the bronze cuirass: a crimson cape behind the shoulders, a war-helm with a crest, a leather-strip skirt over
        // the shorts, bronze greaves on the shins.
        c.save();
        c.clipPath(_behindCoach);
        for (final side in [-1.0, 1.0]) {
          final cape = Path()
            ..moveTo(50 + side * 12, 46)
            ..quadraticBezierTo(50 + side * 26, 52, 50 + side * 29, 92)
            ..lineTo(50 + side * 16, 92)
            ..lineTo(50 + side * 8, 60)
            ..close();
          c.drawPath(cape, Paint()..shader = Gradient.linear(const Offset(0, 46), const Offset(0, 92), [_P.crimson, _P.crimsonShade]));
          c.drawPath(cape, _stroke(0.9, _P.crimsonDeep));
        }
        c.restore();
        for (final x in [37.0, 63.0]) {
          c.drawCircle(Offset(x, 48.5), 2.1, Paint()..color = _P.bronzeDeep);
          c.drawCircle(Offset(x, 48.5), 1.5, Paint()..color = _P.bronzeLight);
        }
        for (final x in [43.25, 56.75]) {
          final greave = RRect.fromLTRBR(x - 4.2, 83.5, x + 4.2, 91.5, const Radius.circular(2.5));
          c.drawRRect(greave, Paint()..shader = Gradient.linear(Offset(x - 4, 0), Offset(x + 4, 0), [_P.bronzeLight, _P.bronze, _P.bronzeShade], [0, 0.4, 1]));
          c.drawRRect(greave, _stroke(0.7, _P.bronzeDeep));
        }
        for (var k = 0; k < 7; k++) {
          final x = 36.0 + k * 4.1;
          c.drawRRect(RRect.fromLTRBR(x, 76, x + 3.6, 83.5, const Radius.circular(1)), Paint()..color = k.isEven ? _P.leather : _P.leatherShade);
        }
        c.drawRRect(RRect.fromLTRBR(36.5, 74.5, 63.5, 77.5, const Radius.circular(1)), Paint()..color = _P.crimson);
        _crestFan(c, const Offset(50, 14), 14, 13.5);
        final helmet = Path.combine(PathOperation.intersect, _coachHelm, Path()
          ..moveTo(30, 0)
          ..lineTo(70, 0)
          ..lineTo(70, 37)
          ..lineTo(60, 37)
          ..quadraticBezierTo(60, 26, 62, 23.5)
          ..quadraticBezierTo(50, 15, 38, 23.5)
          ..quadraticBezierTo(40, 26, 40, 37)
          ..lineTo(30, 37)
          ..close());
        c.drawPath(helmet, Paint()..shader = Gradient.linear(const Offset(0, 10), const Offset(0, 36), [_P.bronzeLight, _P.bronze, _P.bronzeShade], [0, 0.4, 1]));
        c.drawPath(helmet, _stroke(0.9, _P.bronzeDeep));
        c.drawPath(Path()..moveTo(40, 36)..quadraticBezierTo(40, 26, 38.4, 23.6)..quadraticBezierTo(50, 15.6, 61.6, 23.6)..quadraticBezierTo(60, 26, 60, 36), _stroke(1.1, _P.bronzeDeep));
      case MascotSkin.olympian:
        // A royal-blue cape behind the shoulders, a white chiton with a gold meander and a blue sash, a gold laurel
        // wreath, laced gold sandals.
        c.save();
        c.clipPath(_behindCoach);
        for (final side in [-1.0, 1.0]) {
          final cape = Path()
            ..moveTo(50 + side * 12, 46)
            ..quadraticBezierTo(50 + side * 26, 52, 50 + side * 29, 92)
            ..lineTo(50 + side * 16, 92)
            ..lineTo(50 + side * 8, 60)
            ..close();
          c.drawPath(cape, Paint()..shader = Gradient.linear(const Offset(0, 46), const Offset(0, 92), [_P.royal, _P.royalShade]));
          c.drawPath(cape, _stroke(0.9, _P.royalDeep));
        }
        c.restore();
        c.save();
        c.clipPath(MascotShapes.tank);
        for (var x = 36.0; x < 66; x += 4.5) {
          c.drawLine(Offset(x, 52), Offset(x + 1.2, 72), _stroke(0.45, _P.robeShade));
        }
        final sash = Path()
          ..moveTo(57, 46)
          ..lineTo(62, 47)
          ..lineTo(38, 75)
          ..lineTo(33, 73)
          ..close();
        c.drawPath(sash, Paint()..color = _P.royalShade);
        c.drawRect(const Rect.fromLTRB(30, 72.5, 70, 78), Paint()..color = _P.royal);
        _meander(c, 32, 68, 75.2, 1.1, _P.laurel);
        c.restore();
        _brooch(c, const Offset(59.5, 49.5), 2.6);
        for (final x in [43.25, 56.75]) {
          for (final y in [86.0, 89.0]) {
            c.drawLine(Offset(x - 3.6, y), Offset(x + 3.6, y + 1.2), _stroke(0.9, _P.laurel));
          }
        }
        _laurelWreath(c, const Offset(50, 21), 15.5, 5, leaf: 3.6);
      case MascotSkin.dragon:
        // Membrane wings behind the shoulders, horns and spines on the head, a scaled top with gold belly plates and collar.
        c.save();
        c.clipPath(_behindCoach);
        c.translate(50, 50);
        c.scale(0.85);
        c.translate(-50, -60);
        _batWings(c);
        c.restore();
        c.save();
        c.clipPath(MascotShapes.tank);
        _scales(c, const Rect.fromLTRB(30, 46, 70, 78), 5, _P.dragonDeep.withValues(alpha: 0.5));
        final belly = Path()
          ..moveTo(46, 52)
          ..lineTo(54, 52)
          ..quadraticBezierTo(57, 66, 56, 80)
          ..lineTo(44, 80)
          ..quadraticBezierTo(43, 66, 46, 52)
          ..close();
        c.drawPath(belly, Paint()..shader = Gradient.linear(const Offset(0, 52), const Offset(0, 78), [_P.moltenLight, _P.molten, _P.moltenDeep], [0, 0.4, 1]));
        for (var y = 64.0; y < 78; y += 3.4) {
          c.drawPath(Path()..moveTo(44.5, y)..quadraticBezierTo(50, y + 1.3, 55.5, y), _stroke(0.6, _P.moltenDeep.withValues(alpha: 0.7)));
        }
        c.restore();
        final neck = Path()
          ..moveTo(41, 46.5)
          ..quadraticBezierTo(50, 57, 59, 46.5);
        c.drawPath(neck, _stroke(1.8, _P.molten));
        for (final (x, h) in const [(45.0, 3.5), (50.0, 5.0), (55.0, 3.5)]) {
          _spike(c, Offset(x, 13.5 + (x - 50).abs() * 0.15), 1.8, h);
        }
        _mirrored(c, () => _horn(c, const Offset(39.5, 17), const Offset(33, 10), const Offset(31, 1), 2.6));
      case MascotSkin.celestial:
        // Feathered wings behind the shoulders, a halo, a white robe with sky-blue trim, a gold-starred sash and a
        // constellation.
        c.save();
        c.clipPath(_behindCoach);
        _angelWings(c, root: const Offset(38, 54), scale: 0.82);
        c.restore();
        c.save();
        c.clipPath(MascotShapes.tank);
        final sash = Path()
          ..moveTo(36, 47)
          ..lineTo(41, 46)
          ..lineTo(66, 75)
          ..lineTo(61, 78)
          ..close();
        c.drawPath(sash, Paint()..color = _P.skyShade);
        c.drawRect(const Rect.fromLTRB(30, 74.5, 70, 78), Paint()..color = _P.sky);
        c.drawLine(const Offset(30, 74.3), const Offset(70, 74.3), _stroke(0.8, _P.gild));
        final stars = const [Offset(37, 60), Offset(40.5, 65), Offset(38, 70), Offset(43, 71.5)];
        for (var k = 0; k < stars.length - 1; k++) {
          c.drawLine(stars[k], stars[k + 1], _stroke(0.4, _P.gildShade));
        }
        for (final p in stars) {
          twinkle(c, p, 1.3, _P.gild);
        }
        c.restore();
        final neck = Path()
          ..moveTo(41, 46.5)
          ..quadraticBezierTo(50, 57, 59, 46.5);
        c.drawPath(neck, _stroke(2, _P.gild));
        c.drawPath(MascotShapes.tank, _stroke(1, _P.sky));
        twinkle(c, const Offset(57.5, 66), 3, _P.halo);
        c.drawCircle(const Offset(57.5, 66), 1, Paint()..color = _P.gild);
        _halo(c, const Offset(50, 5.5), 24, 5.5);
    }
  }

  /// The coach's silhouette (head, neck and traps, delts, top): what's drawn clipped to [_behindCoach] shows only around it,
  /// as if behind him.
  static final _behindCoach = () {
    var body = Path.combine(PathOperation.union, MascotShapes.coachHead, MascotShapes.tank);
    final neck = Path()
      ..moveTo(44, 38)
      ..lineTo(56, 38)
      ..lineTo(57, 45.5)
      ..quadraticBezierTo(66, 47, 71, 51)
      ..lineTo(69, 60)
      ..lineTo(31, 60)
      ..lineTo(29, 51)
      ..quadraticBezierTo(34, 47, 43, 45.5)
      ..close();
    body = Path.combine(PathOperation.union, body, neck);
    for (final x in [29.5, 70.5]) {
      body = Path.combine(PathOperation.union, body, Path()..addOval(Rect.fromCircle(center: Offset(x, 54.5), radius: 7.4)));
    }
    body = Path.combine(PathOperation.union, body, Path()..addRect(const Rect.fromLTRB(35.5, 75, 64.5, 98)));
    return Path.combine(PathOperation.difference, Path()..addRect(const Rect.fromLTRB(-50, -50, 150, 150)), body);
  }();

  /// The coach's head, a touch bigger: a helmet's outline.
  static final _coachHelm = () {
    final m = Float64List(16);
    m[0] = 1.1;
    m[5] = 1.08;
    m[10] = 1;
    m[15] = 1;
    m[12] = 50 * (1 - 1.1);
    m[13] = 26 * (1 - 1.08);
    return MascotShapes.coachHead.transform(m);
  }();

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
      case SkinAura.battleDust:
        c.drawCircle(const Offset(50, 58), 46, Paint()..shader = Gradient.radial(const Offset(50, 58), 46, [_P.heatGlow, _P.heatGlow.withValues(alpha: 0)]));
        // Dust kicked up either side of the feet, rolling outward and settling.
        for (var i = 0; i < 6; i++) {
          final phase = (t + i / 6) % 1;
          final side = i.isEven ? -1.0 : 1.0;
          final p = Offset(50 + side * (16 + phase * 30), 94 - phase * 7);
          final alpha = 0.5 * (1 - phase) * math.min(1.0, phase * 5);
          c.drawCircle(p, 3.5 + phase * 7, Paint()
            ..color = _P.dust.withValues(alpha: alpha)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2));
        }
      case SkinAura.dragonfire:
        c.drawCircle(const Offset(50, 55), 48, Paint()..shader = Gradient.radial(const Offset(50, 55), 48, [_P.dragonGlow, _P.dragonGlow.withValues(alpha: 0)]));
        for (var i = 0; i < 9; i++) {
          final x = 12 + i * 9.5;
          final flick = 0.7 + 0.3 * math.sin(t * 2 * math.pi * 2 + i * 2.3);
          final h = (20 + (4 - (i - 4).abs()) * 6.5) * flick;
          final sway = 2.5 * math.sin(t * 2 * math.pi + i * 0.8);
          Path tongue(double hh, double w) => Path()
            ..moveTo(x - w, 93)
            ..quadraticBezierTo(x - w * 0.9, 93 - hh * 0.6, x + sway, 93 - hh)
            ..quadraticBezierTo(x + w * 0.9, 93 - hh * 0.6, x + w, 93)
            ..close();
          c.drawPath(tongue(h, 6.5), Paint()..shader = Gradient.linear(Offset(x, 93), Offset(x, 93 - h), [_P.dragonFlame, _P.dragonFlameEdge]));
          c.drawPath(tongue(h * 0.5, 3.2), Paint()..shader = Gradient.linear(Offset(x, 93), Offset(x, 93 - h * 0.5), [_P.dragonEmber, _P.dragonEmber.withValues(alpha: 0)]));
        }
        _embers(c, t, back: true);
      case SkinAura.storm:
        c.drawCircle(const Offset(50, 52), 50, Paint()..shader = Gradient.radial(const Offset(50, 52), 50, [_P.stormGlow, _P.stormGlow.withValues(alpha: 0)]));
        // Lightning either side: each strike flashes for part of the loop, the two sides out of step.
        for (final (side, offset) in const [(-1.0, 0.0), (1.0, 0.5)]) {
          final phase = (t + offset) % 1;
          if (phase > 0.22) continue;
          final alpha = math.sin(phase / 0.22 * math.pi);
          final x = 50 + side * 38;
          final path = Path()..moveTo(x, 4);
          final pts = [
            Offset(x - side * 5, 20), Offset(x + side * 3, 24), Offset(x - side * 4, 42), Offset(x + side * 4, 46), Offset(x - side * 2, 66),
          ];
          for (final q in pts) {
            path.lineTo(q.dx, q.dy);
          }
          c.drawPath(path, _stroke(5, _P.boltGlow.withValues(alpha: 0.7 * alpha))..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5));
          c.drawPath(path, _stroke(1.6, _P.bolt.withValues(alpha: alpha)));
        }
      case SkinAura.divine:
        c.drawCircle(const Offset(50, 45), 50, Paint()..shader = Gradient.radial(const Offset(50, 45), 50, [_P.heavenGlow, _P.heavenGlow.withValues(alpha: 0)]));
        // Rays turning one gap per loop, so the loop is seamless.
        const n = 12;
        const ctr = Offset(50, 40);
        final rays = Path();
        for (var k = 0; k < n; k++) {
          final a = (k + t) * 2 * math.pi / n;
          rays
            ..moveTo(ctr.dx, ctr.dy)
            ..lineTo(ctr.dx + math.cos(a - 0.1) * 56, ctr.dy + math.sin(a - 0.1) * 56)
            ..lineTo(ctr.dx + math.cos(a + 0.1) * 56, ctr.dy + math.sin(a + 0.1) * 56)
            ..close();
        }
        c.drawPath(rays, Paint()..shader = Gradient.radial(ctr, 56, [_P.ray, _P.ray, _P.rayEdge], [0, 0.3, 1]));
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
      case SkinAura.battleDust:
        // Bronze sparks thrown up from the ground.
        for (var i = 0; i < 8; i++) {
          final phase = (t + i / 8) % 1;
          final dir = Offset(math.sin(i * 2.4) * 0.45, -1);
          final p = Offset(i.isEven ? 8 + i * 2.0 : 78 + i * 2.0, 92) + dir * (phase * 60);
          c.drawLine(p, p - dir * 4, _stroke(1.2, _P.bronzeSpark.withValues(alpha: 1 - phase)));
        }
      case SkinAura.dragonfire:
        _embers(c, t, back: false);
      case SkinAura.storm:
        // Electric sparks crackling round the figure: short zigzags that blink on and off.
        for (var i = 0; i < 7; i++) {
          final phase = (t * 2 + i / 7) % 1;
          if (phase > 0.4) continue;
          final a = i * 0.9 + 0.3;
          final p = Offset(50 + math.cos(a) * 40, 54 + math.sin(a) * 36);
          final alpha = math.sin(phase / 0.4 * math.pi);
          final d = Offset(math.cos(a + 1.2), math.sin(a + 1.2)) * 3;
          final path = Path()
            ..moveTo(p.dx - d.dx, p.dy - d.dy)
            ..lineTo(p.dx + d.dy * 0.6, p.dy - d.dx * 0.6)
            ..lineTo(p.dx - d.dy * 0.6, p.dy + d.dx * 0.6)
            ..lineTo(p.dx + d.dx, p.dy + d.dy);
          c.drawPath(path, _stroke(2.6, _P.boltGlow.withValues(alpha: 0.6 * alpha)));
          c.drawPath(path, _stroke(0.9, _P.bolt.withValues(alpha: alpha)));
        }
      case SkinAura.divine:
        // Motes of light drifting up, swaying, fading in and out.
        for (var i = 0; i < 10; i++) {
          final phase = (t + i / 10) % 1;
          final p = Offset(10 + (i * 37 % 80).toDouble() + 3 * math.sin(phase * 2 * math.pi + i), 94 - phase * 86);
          final alpha = math.sin(phase * math.pi);
          final r = 1 + (i % 3) * 0.45;
          c.drawCircle(p, r * 2.4, Paint()
            ..color = _P.haloGlow.withValues(alpha: 0.6 * alpha)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.6));
          c.drawCircle(p, r, Paint()..color = _P.mote.withValues(alpha: alpha));
        }
    }
  }

  /// Embers spiralling up round the figure, gold and green: the ones behind it with [back], the rest in front.
  static void _embers(Canvas c, double t, {required bool back}) {
    for (var i = 0; i < 12; i++) {
      final phase = (t + i / 12) % 1;
      final a = phase * 3 * math.pi + i * 0.9;
      final depth = math.sin(a);
      if ((depth < 0) != back) continue;
      final p = Offset(50 + math.cos(a) * (30 + 10 * phase), 94 - phase * 88);
      final alpha = math.min(1.0, (1 - phase) * 1.6);
      final r = 2.1 * (1 - phase) + 0.6 + depth * 0.4;
      final color = i.isEven ? _P.dragonEmber : _P.dragonFlame;
      c.drawCircle(p, r * 2, Paint()
        ..color = color.withValues(alpha: 0.35 * alpha)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
      c.drawCircle(p, r, Paint()..color = color.withValues(alpha: alpha));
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

  /// A gold laurel wreath round a head: leaves on two branches rising from the sides ([ctr] ± [rx]) to meet over the
  /// forehead, [ry] above [ctr], each leaf [leaf] long.
  static void _laurelWreath(Canvas c, Offset ctr, double rx, double ry, {required double leaf}) {
    for (final side in [-1.0, 1.0]) {
      final a = Offset(ctr.dx + side * rx, ctr.dy + ry * 0.35);
      final k = Offset(ctr.dx + side * rx * 0.95, ctr.dy - ry);
      final b = Offset(ctr.dx + side * leaf * 0.35, ctr.dy - ry);
      Offset at(double t) => a * ((1 - t) * (1 - t)) + k * (2 * t * (1 - t)) + b * (t * t);
      final stem = Path()..moveTo(a.dx, a.dy)..quadraticBezierTo(k.dx, k.dy, b.dx, b.dy);
      c.drawPath(stem, _stroke(leaf * 0.22, _P.laurelShade));
      const n = 6;
      for (var i = 0; i < n; i++) {
        final t = (i + 0.5) / n;
        final p = at(t);
        final q = at(math.min(1, t + 0.05));
        final dir = math.atan2(q.dy - p.dy, q.dx - p.dx);
        for (final out in [-1.0, 1.0]) {
          c.save();
          c.translate(p.dx, p.dy);
          c.rotate(dir + out * 0.55);
          final r = Rect.fromCenter(center: Offset(leaf * 0.5, 0), width: leaf, height: leaf * 0.42);
          c.drawOval(r, Paint()..shader = Gradient.linear(r.centerLeft, r.centerRight, [_P.laurelShade, _P.laurel, _P.laurelLight], [0, 0.5, 1]));
          c.drawOval(r, _stroke(0.35, _P.laurelShade));
          c.restore();
        }
      }
    }
  }

  /// A Greek key (meander) band along y from [x0] to [x1], [h] tall.
  static void _meander(Canvas c, double x0, double x1, double y, double h, Color color) {
    final path = Path()..moveTo(x0, y + h / 2);
    for (var x = x0; x + h * 2 <= x1; x += h * 2) {
      path
        ..lineTo(x, y - h / 2)
        ..lineTo(x + h, y - h / 2)
        ..lineTo(x + h, y + h / 2)
        ..lineTo(x + h * 2, y + h / 2);
    }
    c.drawPath(path, _stroke(h * 0.35, color));
  }

  /// A lightning bolt, its top at [top], [h] tall and [w] wide.
  static void _bolt(Canvas c, Offset top, double h, double w) {
    final path = Path()
      ..moveTo(top.dx + w * 0.4, top.dy)
      ..lineTo(top.dx - w * 0.6, top.dy + h * 0.55)
      ..lineTo(top.dx + w * 0.05, top.dy + h * 0.55)
      ..lineTo(top.dx - w * 0.4, top.dy + h)
      ..lineTo(top.dx + w * 0.6, top.dy + h * 0.42)
      ..lineTo(top.dx - w * 0.05, top.dy + h * 0.42)
      ..close();
    c.drawPath(path, Paint()..color = _P.boltCore);
    c.drawPath(path, _stroke(0.4, _P.laurelShade));
  }

  /// A gold brooch with a bolt.
  static void _brooch(Canvas c, Offset at, double r) {
    c.drawCircle(at, r, Paint()..color = _P.laurelShade);
    c.drawCircle(at, r * 0.82, Paint()..shader = Gradient.radial(at - Offset(r * 0.3, r * 0.3), r, [_P.laurelLight, _P.laurel]));
    _bolt(c, at - Offset(0, r * 0.6), r * 1.2, r * 0.8);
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
