import 'package:flutter/foundation.dart' show ValueNotifier, immutable;
import 'dart:ui' show Offset, lerpDouble;

/// What Spotter is doing. One state machine; the rig blends between any two poses.
enum MascotState {
  idle('Idle'),
  waving('Waving'),
  watching('Watching'),
  resting('Resting'),
  hyped('Hyped'),
  pr('PR'),
  rankUp('Rank-up'),
  concerned('Concerned'),
  thinking('Thinking'),
  sleepy('Sleepy');

  const MascotState(this.label);
  final String label;
}

/// Spotter's looks (Settings → Spotter → Character). Same rig, same states, three bodies.
enum MascotConcept {
  blob('Blob', 'A round-headed mint buddy with a coral headband'),
  robot('Robo', 'A small robot trainer with an LED face and a whistle'),
  coach('Coach', 'A gym coach: tank top, whistle, lifting gloves');

  const MascotConcept(this.label, this.blurb);
  final String label, blurb;
}

/// Particle layers drawn around the figure.
enum MascotEffect { none, sparks, confetti, rankGlow, zzz, sweat, thought }

/// Every movable part of the rig as numbers, so any two poses can be blended. Units: the figure lives in a 100 × 100 box.
class MascotPose {
  const MascotPose({
    this.eyeOpen = 1,
    this.eyeHappy = 0,
    this.pupilX = 0,
    this.pupilY = 0,
    this.browY = 0,
    this.browTilt = 0,
    this.browRaiseR = 0,
    this.smile = 0.35,
    this.mouthOpen = 0,
    this.mouthWidth = 1,
    this.mouthSkew = 0,
    this.stretch = 0,
    this.tilt = 0,
    this.lift = 0,
    this.blush = 0,
    this.handL = const Offset(5, 15),
    this.handR = const Offset(5, 15),
    this.effect = MascotEffect.none,
  });

  /// 1 open, 0 shut.
  final double eyeOpen;

  /// 0 plain, 1 smiling eyes (lower lids push up into "^ ^").
  final double eyeHappy;

  /// Gaze, -1..1 each way.
  final double pupilX, pupilY;

  /// Brows: up/down (-1..1), tilt (-1 determined, inner ends down; +1 worried, inner ends up), right brow raised extra.
  final double browY, browTilt, browRaiseR;

  /// Mouth: smile (-1 frown .. 1 grin), open (0..1), width factor, skew (right corner up).
  final double smile, mouthOpen, mouthWidth, mouthSkew;

  /// Squash (-) and stretch (+), lean in radians, hop height in units.
  final double stretch, tilt, lift;
  final double blush;

  /// Hands relative to each shoulder: x outward, y down.
  final Offset handL, handR;
  final MascotEffect effect;

  MascotPose copyWith({
    double? eyeOpen,
    double? smile,
    double? mouthOpen,
    double? stretch,
    double? lift,
    double? tilt,
    double? pupilX,
    double? pupilY,
    Offset? handL,
    Offset? handR,
  }) =>
      MascotPose(
        eyeOpen: eyeOpen ?? this.eyeOpen,
        eyeHappy: eyeHappy,
        pupilX: pupilX ?? this.pupilX,
        pupilY: pupilY ?? this.pupilY,
        browY: browY,
        browTilt: browTilt,
        browRaiseR: browRaiseR,
        smile: smile ?? this.smile,
        mouthOpen: mouthOpen ?? this.mouthOpen,
        mouthWidth: mouthWidth,
        mouthSkew: mouthSkew,
        stretch: stretch ?? this.stretch,
        tilt: tilt ?? this.tilt,
        lift: lift ?? this.lift,
        blush: blush,
        handL: handL ?? this.handL,
        handR: handR ?? this.handR,
        effect: effect,
      );

  static MascotPose lerp(MascotPose a, MascotPose b, double t) {
    double l(double x, double y) => lerpDouble(x, y, t)!;
    return MascotPose(
      eyeOpen: l(a.eyeOpen, b.eyeOpen),
      eyeHappy: l(a.eyeHappy, b.eyeHappy),
      pupilX: l(a.pupilX, b.pupilX),
      pupilY: l(a.pupilY, b.pupilY),
      browY: l(a.browY, b.browY),
      browTilt: l(a.browTilt, b.browTilt),
      browRaiseR: l(a.browRaiseR, b.browRaiseR),
      smile: l(a.smile, b.smile),
      mouthOpen: l(a.mouthOpen, b.mouthOpen),
      mouthWidth: l(a.mouthWidth, b.mouthWidth),
      mouthSkew: l(a.mouthSkew, b.mouthSkew),
      stretch: l(a.stretch, b.stretch),
      tilt: l(a.tilt, b.tilt),
      lift: l(a.lift, b.lift),
      blush: l(a.blush, b.blush),
      handL: Offset.lerp(a.handL, b.handL, t)!,
      handR: Offset.lerp(a.handR, b.handR, t)!,
      effect: t < 0.5 ? a.effect : b.effect,
    );
  }

  /// The key pose of each state.
  static MascotPose of(MascotState s) => switch (s) {
        MascotState.idle => const MascotPose(),
        MascotState.waving => const MascotPose(
            eyeHappy: 0.45,
            smile: 0.75,
            mouthOpen: 0.35,
            browY: 0.4,
            blush: 0.5,
            tilt: -0.06,
            handR: Offset(15, -20),
          ),
        MascotState.watching => const MascotPose(
            pupilY: 0.55,
            pupilX: -0.15,
            browY: -0.25,
            browTilt: -0.45,
            smile: 0.15,
            mouthWidth: 0.8,
            handR: Offset(11, -4),
            stretch: 0.02,
          ),
        MascotState.resting => const MascotPose(
            eyeOpen: 0.62,
            eyeHappy: 0.15,
            smile: 0.4,
            mouthWidth: 0.9,
            browY: -0.1,
            tilt: 0.05,
            stretch: -0.04,
            handL: Offset(3, 16),
            handR: Offset(3, 16),
          ),
        MascotState.hyped => const MascotPose(
            eyeHappy: 0.85,
            smile: 0.95,
            mouthOpen: 0.75,
            mouthWidth: 1.15,
            browY: 0.6,
            blush: 0.8,
            stretch: 0.07,
            lift: 3,
            handL: Offset(9, -22),
            handR: Offset(9, -22),
            effect: MascotEffect.sparks,
          ),
        MascotState.pr => const MascotPose(
            eyeHappy: 1,
            smile: 1,
            mouthOpen: 1,
            mouthWidth: 1.3,
            browY: 0.8,
            blush: 1,
            stretch: 0.1,
            lift: 6,
            handL: Offset(15, -20),
            handR: Offset(15, -20),
            effect: MascotEffect.confetti,
          ),
        MascotState.rankUp => const MascotPose(
            eyeHappy: 0.6,
            smile: 0.9,
            mouthOpen: 0.55,
            mouthWidth: 1.1,
            browY: 0.7,
            blush: 0.7,
            stretch: 0.06,
            lift: 4,
            pupilY: -0.5,
            handL: Offset(4, -26),
            handR: Offset(4, -26),
            effect: MascotEffect.rankGlow,
          ),
        MascotState.concerned => const MascotPose(
            browY: 0.15,
            browTilt: 0.85,
            smile: -0.35,
            mouthWidth: 0.75,
            pupilY: 0.1,
            tilt: 0.04,
            stretch: -0.02,
            handL: Offset(-2, 10),
            handR: Offset(-2, 10),
            effect: MascotEffect.sweat,
          ),
        MascotState.thinking => const MascotPose(
            pupilX: 0.7,
            pupilY: -0.7,
            browRaiseR: 0.9,
            browTilt: -0.1,
            smile: 0.05,
            mouthWidth: 0.6,
            mouthSkew: 0.6,
            tilt: 0.07,
            handR: Offset(-15, -13),
            effect: MascotEffect.thought,
          ),
        MascotState.sleepy => const MascotPose(
            eyeOpen: 0,
            smile: 0.1,
            mouthOpen: 0.25,
            mouthWidth: 0.45,
            browY: -0.2,
            browTilt: 0.2,
            tilt: 0.1,
            stretch: -0.06,
            handL: Offset(2, 16),
            handR: Offset(2, 16),
            effect: MascotEffect.zzz,
          ),
      };
}

/// What Spotter wears from the store, one cosmetic id per slot (null: nothing there). Drawn on the coach.
@immutable
class MascotOutfit {
  const MascotOutfit({this.gear = const {}, this.top, this.skin});

  /// The pieces of gear worn (store ids): each sits on its own spot, so any set of them can be worn together.
  final Set<String> gear;

  /// A premium pack's tank top.
  final String? top;

  /// A special Spotter from the store (`mascot:<id>`): its own design of every character, and its aura. Not clothing: [isEmpty]
  /// ignores it. While one is on, gear and tops stay worn but are not drawn, so its design is never covered.
  final String? skin;

  static const none = MascotOutfit();
  bool get isEmpty => gear.isEmpty && top == null;
  bool has(String id) => gear.contains(id);

  MascotOutfit withSkin(String? s) => MascotOutfit(gear: gear, top: top, skin: s);
  MascotOutfit withGear(String id) => MascotOutfit(gear: {...gear, id}, top: top, skin: skin);
  MascotOutfit withTop(String? t) => MascotOutfit(gear: gear, top: t, skin: skin);

  @override
  bool operator ==(Object other) =>
      other is MascotOutfit && other.top == top && other.skin == skin && other.gear.length == gear.length && other.gear.containsAll(gear);

  @override
  int get hashCode => Object.hash(Object.hashAllUnordered(gear), top, skin);
}

/// The outfit Spotter wears everywhere in the app (kept in step with the store's equipped cosmetics by SpotterApp).
final ValueNotifier<MascotOutfit> spotterWardrobe = ValueNotifier(MascotOutfit.none);
