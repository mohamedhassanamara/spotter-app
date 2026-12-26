import 'dart:math' as math;

import 'kit.dart';
import 'rig.dart';
import 'vec.dart';

/// The floor, in the model's units (1 unit = 0.9 m).
const floor = -1.0;
const _ankle = -0.92, _midFoot = 0.03;

double _mix(double a, double b, double t) => a + (b - a) * t;
double _ease(double t) => t * t * (3 - 2 * t);

/// One lift: what it stands on, how it moves (0 = start, 1 = the other end), and how it is shown.
class Lift {
  const Lift({
    required this.id,
    required this.pose,
    required this.build,
    required this.steps,
    this.yaw = 0.9,
    this.pitch = 0.10,
    this.zoom = 1,
    this.look = const V3(0, 0, 0),
    this.lower = 2.0,
    this.lift = 1.2,
    this.startsLow = false,
  });

  final String id;
  final Pose Function(Rig rig, double t) pose;
  final void Function(Kit kit) build;

  /// How to do it, in the order it happens. Short enough to remember under the bar.
  final List<String> steps;

  /// The camera: turned by [yaw], looking at [look].
  final double yaw, pitch, zoom;
  final V3 look;

  /// Seconds down and seconds up.
  final double lower, lift;

  /// The bar starts at the bottom (a deadlift).
  final bool startsLow;

  double get length => lower + lift + 0.35 + 0.55;

  /// Where the bar is after [seconds] of the loop: 0 at the start of the lift, 1 at the far end.
  double phase(double seconds) {
    final s = seconds % length;
    final (first, hold, second) = startsLow ? (lift, 0.55, lower) : (lower, 0.35, lift);
    if (s < first) return _ease(s / first);
    if (s < first + hold) return 1;
    if (s < first + hold + second) return 1 - _ease((s - first - hold) / second);
    return 0;
  }

  static final all = [squat, bench, deadlift, press, row, romanian, romanianDumbbells, seatedPress, pulldown, cableRow, legPress, legCurl, legExtension, calfRaise, calfRaiseDumbbells, lateral, curl, pushdown, incline, facePull, crunch, goblet, benchDumbbells, oneArmRow, lunge, reverseFly, tricepsExtension];
  static Lift? of(String id) => all.where((l) => l.id == id).firstOrNull;
}

/// High on the traps, just under the neck.
const _onBack = V3(0, 0.672, -0.158);

/// Down until the hip fold is under the top of the knee; the bar stays over the middle of the foot.
final squat = Lift(
  id: 'Barbell_Squat',
  steps: const [
    'Bar on your upper back, feet as wide as your shoulders, toes a little out.',
    'Breathe in and sit down between your hips. Knees follow your toes.',
    'Go down until your hips are just below your knees, heels on the floor.',
    'Drive up through the whole foot. Hips and chest rise together.',
  ],
  yaw: 0.95,
  zoom: .97,
  look: const V3(0, -0.01, 0),
  build: (k) => k.barbell(),
  pose: (rig, t) {
    final pelvis = _mix(4, 37, t), spine = _mix(3, 38, t), chest = _mix(4, 33, t);
    final bar0 = rig.onChest(pelvis, spine, chest, _onBack);
    // How far the hips drop decides the depth; their place front to back is whatever keeps the bar over the foot.
    const feet = V3(0.235, _ankle, -0.055);
    final z = _midFoot - bar0.z;
    final hips = V3(0, _mix(rig.tall(feet, z), -0.555, t), z);
    return Pose(
      hips: hips,
      pelvis: pelvis,
      spine: spine,
      chest: chest,
      neck: _mix(2, 14, t),
      head: _mix(0, 6, t),
      bar: hips + bar0,
      feet: feet,
      toesOut: 20,
      kneesOut: _mix(0.30, 0.42, t),
      grip: 0.40,
      palm: V3(0, 0.25 - .3 * t, 1),
      elbow: const V3(0.15, -1, -0.8),
    );
  },
);

const _benchTop = floor + 0.50;

/// To the lower chest and back up over the shoulders, on a slightly curved path.
final bench = Lift(
  id: 'Barbell_Bench_Press_-_Medium_Grip',
  steps: const [
    'Pull your shoulder blades together and keep them on the bench. Feet flat.',
    'Lower the bar to the lower part of your chest, elbows a bit in, not straight out.',
    'Touch lightly, then press up and slightly back until it is over your shoulders.',
  ],
  yaw: 1.05,
  pitch: 0.36,
  zoom: 1.04,
  look: const V3(0, -0.34, -0.22),
  build: (k) => k
    ..barbell()
    ..bench(top: _benchTop, from: -1.02, to: 0.20),
  pose: (rig, t) {
    // On the back: hips and shoulders on the pad, a small arch between them, feet flat.
    const pelvis = -80.0, spine = -84.0, chest = -99.0;
    final sh = rig.shoulder(pelvis, spine, chest);
    final hips = V3(0, _benchTop + 0.105, 0.06);
    final shoulder = hips + sh;
    final touch = hips + rig.onChest(pelvis, spine, chest, const V3(0, 0.435, 0.105));
    final top = V3(0, shoulder.y + rig.armLength * 0.955 + 0.075, shoulder.z + 0.035);
    final k = t;
    return Pose(
      hips: hips,
      pelvis: pelvis,
      spine: spine,
      chest: chest,
      neck: -88,
      head: -88,
      bar: V3(0, _mix(top.y, touch.y + 0.018, k), _mix(top.z, touch.z, math.pow(k, 0.8).toDouble())),
      feet: const V3(0.29, _ankle, 0.42),
      toesOut: 14,
      kneesOut: 0.30,
      grip: 0.37,
      palm: const V3(0, 0.55, 1),
      elbow: V3(1, -0.5, _mix(0.5, 0.42, t)),
    );
  },
);

/// From the floor, arms straight as ropes, the bar straight up along the legs.
final deadlift = Lift(
  id: 'Barbell_Deadlift',
  steps: const [
    'Bar over the middle of your feet, shins almost touching it, hands just outside your legs.',
    'Back flat, arms straight. Take the slack out of the bar before you pull.',
    'Push the floor away. The bar slides up along your legs.',
    'Finish standing tall. Lower it the same way, hips back first.',
  ],
  startsLow: true,
  yaw: 2.12,
  zoom: .97,
  look: const V3(0, -0.01, 0),
  build: (k) => k.barbell(),
  pose: (rig, t) {
    // The legs push first, then the hips come through: the back keeps its angle until the bar is at the knees.
    final open = ((t - 0.28) / 0.72).clamp(0.0, 1.0);
    final back = _mix(_mix(66, 61, (t / 0.28).clamp(0.0, 1.0)), 0, _ease(open));
    const feet = V3(0.135, _ankle, -0.055), grip = 0.262;
    final pelvis = back * 1.02, spine = back, chest = back * 0.96;
    // The shoulders sit a little in front of the bar; how high they are is how long the arms are.
    final front = _mix(0.055, -0.105, _ease(open));
    final dx = grip - rig.rest(Bone.upperArm(0)).x, arm = rig.armLength * 0.9955;
    const wrist = V3(0, 0.118, -0.012);
    double above(double front) => wrist.y + math.sqrt(arm * arm - dx * dx - (front - wrist.z) * (front - wrist.z));
    final barZ = _mix(_midFoot + 0.012, 0.083, _ease(t));
    // Standing tall decides where the bar ends.
    final stand = rig.shoulder(0, 0, 0), top = rig.tall(feet, 0.083 - 0.105 - stand.z) + stand.y - above(-0.105);
    final bar = V3(0, _mix(floor + Kit.plateRadius, top, t), barZ);
    final sh = rig.shoulder(pelvis, spine, chest);
    final shoulder = V3(0, bar.y + above(front), bar.z + front);
    return Pose(
      hips: V3(0, shoulder.y - sh.y, shoulder.z - sh.z),
      pelvis: pelvis,
      spine: spine,
      chest: chest,
      neck: back * 0.72,
      head: back * 0.55,
      bar: bar,
      feet: feet,
      toesOut: 8,
      kneesOut: 0.16,
      grip: grip,
      palm: const V3(0, 0, -1),
      elbow: const V3(0.6, 0, -1),
    );
  },
);

/// From the collarbones to straight arms over the shoulders; the head makes way.
final press = Lift(
  id: 'edbv1_wdRZISl',
  steps: const [
    'Bar on your collarbones, hands just outside your shoulders, forearms upright.',
    'Squeeze your glutes, move your head back a little and press straight up.',
    'Once the bar passes your face, bring your head forward under it.',
  ],
  startsLow: true,
  yaw: 0.72,
  zoom: 0.80,
  look: const V3(0, 0.22, 0),
  build: (k) => k.barbell(plate: 0.205),
  pose: (rig, t) {
    final past = _ease((t / 0.45).clamp(0.0, 1.0)); // the bar is past the face
    final lean = _mix(-6, 1.5, past);
    const feet = V3(0.155, _ankle, -0.055);
    final z0 = _mix(-0.052, -0.072, past);
    final hips = V3(0, rig.tall(feet, z0), z0);
    final shoulder = hips + rig.shoulder(1, lean * .5, lean);
    final low = V3(0, 0.655, 0.125), top = V3(0, shoulder.y + rig.armLength + 0.150, -0.015);
    final z = _mix(low.z, top.z, _ease(((t - 0.15) / 0.65).clamp(0.0, 1.0)));
    return Pose(
      hips: hips,
      pelvis: 1,
      spine: lean * .5,
      chest: lean,
      neck: _mix(-14, 4, past),
      head: _mix(-16, 2, past),
      shrug: _mix(0, 17, _ease(t)),
      bar: V3(0, _mix(low.y, top.y, t), z),
      feet: feet,
      toesOut: 12,
      kneesOut: 0.16,
      grip: 0.31,
      palm: const V3(0, 0.5, 1),
      elbow: V3(_mix(0.35, 1, _ease((t / 0.5).clamp(0.0, 1.0))), -1, _mix(0.42, 0.10, _ease((t / 0.5).clamp(0.0, 1.0)))),
    );
  },
);

/// Bent over and still; the bar comes to the lower ribs, the elbows go behind the back.
final row = Lift(
  id: 'Bent_Over_Barbell_Row',
  steps: const [
    'Bend at the hips until your chest nearly faces the floor. Knees soft, back flat.',
    'Let the bar hang under your shoulders.',
    'Pull it to your lower ribs, elbows close. Your back stays still.',
    'Lower it slowly until your arms are straight.',
  ],
  startsLow: true,
  yaw: 2.05,
  zoom: 1.08,
  look: const V3(0, -0.20, 0.05),
  build: (k) => k.barbell(plate: 0.205),
  pose: (rig, t) {
    const pelvis = 60.0, spine = 60.0, chest = 58.0;
    final sh = rig.shoulder(pelvis, spine, chest);
    final hips = V3(0, -0.045, -0.265);
    final shoulder = hips + sh;
    final touch = hips + rig.onChest(pelvis, spine, chest, const V3(0, 0.36, 0.105));
    final hang = V3(0, shoulder.y - rig.armLength * 0.985 - 0.115, shoulder.z - 0.045);
    return Pose(
      hips: hips,
      pelvis: pelvis,
      spine: spine,
      chest: chest,
      neck: 44,
      head: 36,
      bar: V3(0, _mix(hang.y, touch.y - 0.02, t), _mix(hang.z, touch.z, _ease(t))),
      feet: const V3(0.165, _ankle, -0.055),
      toesOut: 10,
      kneesOut: 0.18,
      grip: 0.315,
      palm: V3(0, _mix(0, -.30, t), -1),
      elbow: V3(_mix(0.8, 0.62, t), 0.35, -1),
    );
  },
);

/// A hand that hangs with the thumb forward, as with a dumbbell at the side.
Hand _hanging(double x, double y, double z) => Hand(V3(x, y, z), thumb: V3.forward, palm: const V3(-1, 0, 0), elbow: const V3(0.3, 0, -1));

V3 _shoulder(Rig rig, V3 hips, double pelvis, double spine, double chest) => hips + rig.shoulder(pelvis, spine, chest);

/// From standing: hips back, knees almost still, the weight close to the legs down to the middle of the shins.
Pose _romanian(Rig rig, double t, {required bool bells}) {
  const feet = V3(0.135, _ankle, -0.055);
  final lean = _mix(0, 70, t), hipsZ = _mix(-0.085, -0.30, t);
  final hips = V3(0, rig.tall(feet, hipsZ) - _mix(0, 0.030, t), hipsZ);
  final pelvis = lean, spine = lean, chest = lean * 0.97;
  final sh = _shoulder(rig, hips, pelvis, spine, chest);
  final z = _mix(0.085, 0.075, t), arm = rig.armLength * 0.99, front = sh.z - z, grip = bells ? 0.215 : 0.275, dx = grip - sh.x;
  final y = sh.y - 0.118 - math.sqrt(arm * arm - front * front - dx * dx);
  final at = V3(grip, y, z);
  return Pose(
    hips: hips,
    pelvis: pelvis,
    spine: spine,
    chest: chest,
    neck: lean * 0.8,
    head: lean * 0.7,
    bar: V3(0, y, z),
    feet: feet,
    toesOut: 6,
    kneesOut: 0.12,
    hand: Hand(at, thumb: const V3(-1, 0, 0), palm: const V3(0, 0, -1), elbow: const V3(0.6, 0, -1)),
  );
}

const _hinge = [
  'Stand tall with the weight against your thighs. Knees soft.',
  'Push your hips straight back. The weight stays close to your legs.',
  'Stop when you feel the back of your thighs pull, about mid-shin. Back flat.',
  'Push your hips forward to stand up.',
];

final romanian = Lift(id: 'Romanian_Deadlift', steps: _hinge, yaw: 2.05, zoom: .97, look: const V3(0, -0.01, 0), lower: 2.2, build: (k) => k.barbell(), pose: (rig, t) => _romanian(rig, t, bells: false));
final romanianDumbbells = Lift(id: 'liftoff_dumbbell_romanian_deadlift', steps: _hinge, yaw: 2.05, zoom: .97, look: const V3(0, -0.01, 0), lower: 2.2, build: (k) => k.dumbbells(), pose: (rig, t) => _romanian(rig, t, bells: true));

const _seat = -0.505, _sit = -0.405;

/// Sitting with the thighs level and the feet flat in front.
const _seated = Leg(V3(0.19, _ankle, 0.40), toesOut: 10, knee: V3(0.15, 1, 0.4));

final seatedPress = Lift(
  id: 'Seated_Dumbbell_Press',
  steps: const [
    'Sit with your back against the pad, dumbbells beside your ears, palms forward.',
    'Press up until your arms are straight, the weights over your shoulders.',
    'Lower them slowly until your elbows are just under your shoulders.',
  ],
  startsLow: true,
  yaw: 0.75,
  zoom: 1.0,
  look: const V3(0, -0.08, 0),
  build: (k) => k
    ..dumbbells()
    ..seat(top: _seat, z: -0.03, lean: 12, back: .36),
  pose: (rig, t) {
    const hips = V3(0, _sit, -0.05), lean = -9.0;
    final sh = _shoulder(rig, hips, lean, lean, lean);
    final top = sh.y + rig.armLength + 0.142;
    return Pose(
      hips: hips,
      pelvis: lean,
      spine: lean,
      chest: lean,
      shrug: _mix(4, 16, t),
      leg: _seated,
      hand: Hand(V3(_mix(0.46, 0.27, _ease(t)), _mix(sh.y + 0.115, top, t), _mix(sh.z + 0.06, sh.z + 0.03, t)), thumb: const V3(-1, 0, 0), palm: const V3(0, 0.3, 1), elbow: const V3(1, -0.9, 0.15)),
    );
  },
);

final pulldown = Lift(
  id: 'Wide-Grip_Lat_Pulldown',
  steps: const [
    'Thighs under the pad, hands wider than your shoulders. Lean back a little.',
    'Pull your elbows down and in until the bar is at your upper chest.',
    'Let it rise slowly until your arms are straight and your back is stretched.',
  ],
  startsLow: true,
  yaw: 2.3,
  zoom: .92,
  look: const V3(0, 0.02, 0.08),
  build: (k) => k
    ..handle(.60)
    ..cable(Bone.bar, const V3(0, 0, 0), Bone.world, const V3(0, .955, .10))
    ..tower(z: .72, y: .96, height: 1.05, arm: true, armTo: .10)
    ..seat(top: _seat, z: -0.03, depth: .17)
    ..box(const V3(0, -.225, .30), const V3(.24, .035, .05), tag: Stuff.pad, soft: .7)
    ..box(const V3(0, -.225, .53), const V3(.022, .022, .20), tag: Stuff.frame),
  pose: (rig, t) {
    const hips = V3(0, _sit, -0.05);
    final lean = _mix(-6, -17, t);
    final sh = _shoulder(rig, hips, lean, lean, lean);
    final up = V3(0, sh.y + 0.665, .085), low = V3(0, sh.y - 0.02, sh.z + 0.185);
    return Pose(
      hips: hips,
      pelvis: lean,
      spine: lean,
      chest: lean,
      head: -6,
      shrug: _mix(17, 0, t),
      leg: _seated,
      bar: V3(0, _mix(up.y, low.y, t), _mix(up.z, low.z, _ease(t))),
      grip: 0.44,
      palm: const V3(0, 0.25, 1),
      elbow: V3(1, -1.2, _mix(0.1, -0.25, t)),
    );
  },
);

final cableRow = Lift(
  id: 'Seated_Cable_Rows',
  steps: const [
    'Feet on the plate, knees soft, chest up. Arms long.',
    'Pull the handle to your belly. Elbows close, shoulder blades together.',
    'Let it go forward slowly. Your back moves only a little.',
  ],
  startsLow: true,
  yaw: 2.05,
  zoom: 1.12,
  pitch: .16,
  look: const V3(0, -0.36, 0.12),
  build: (k) => k
    ..turned(const [(-.075, 0.0), (-.075, .014), (.075, .014), (.075, 0.0)], tag: Stuff.steel, sides: 10)
    ..cable(Bone.bar, const V3(0, 0, .02), Bone.world, const V3(0, -.46, .82))
    ..tower(z: .88, y: -.46, height: .55)
    ..box(const V3(0, -.70, -.12), const V3(.17, .04, .38), tag: Stuff.pad, soft: .55)
    ..box(const V3(0, -.87, -.12), const V3(.035, .13, .035), tag: Stuff.frame)
    ..box(const V3(0, -.95, .35), const V3(.03, .025, .55), tag: Stuff.frame)
    ..box(const V3(.15, -.70, .765), const V3(.10, .13, .015), tag: Stuff.frame, turn: Rot.lean(-12))
    ..box(const V3(-.15, -.70, .765), const V3(.10, .13, .015), tag: Stuff.frame, turn: Rot.lean(-12)),
  pose: (rig, t) {
    const hips = V3(0, -0.565, -0.21);
    final lean = _mix(14, -5, t);
    final sh = _shoulder(rig, hips, lean * .6, lean, lean);
    return Pose(
      hips: hips,
      pelvis: lean * .6,
      spine: lean,
      chest: lean,
      leg: const Leg(V3(0.13, -0.66, 0.665), lean: -78, toesOut: 4, knee: V3(0.2, 1, 0.2)),
      bar: V3(0, _mix(-.24, -.30, t), _mix(sh.z + .665, sh.z + .23, t)),
      barTurn: Rot.about(V3.forward, math.pi / 2),
      hand: Hand(V3(0.03, _mix(-.24, -.30, t), _mix(sh.z + .665, sh.z + .23, t)), thumb: const V3(0, 1, 0.15), palm: const V3(-1, 0, 0), elbow: V3(_mix(0.3, 0.42, t), -0.45, -1)),
    );
  },
);

final legPress = Lift(
  id: 'Leg_Press',
  steps: const [
    'Back and hips flat on the pad, feet in the middle of the plate.',
    'Lower the plate until your knees are bent to about a right angle. Hips stay down.',
    'Press through your whole foot. Stop just before your knees lock.',
  ],
  yaw: 1.30,
  zoom: 1.12,
  pitch: .14,
  look: const V3(0, -0.36, 0.10),
  build: (k) {
    final up = Rot.lean(45);
    k
      ..box(const V3(0, 0, 0), const V3(.30, .025, .24), tag: Stuff.frame, bone: Bone.sled)
      ..turned(const [(-.42, 0.0), (-.42, .02), (.42, .02), (.42, 0.0)], tag: Stuff.steel, bone: Bone.sled, at: const V3(0, .06, 0));
    for (final x in const [-.345, .345]) {
      final way = [(x - .03, 0.0), (x - .03, .19), (x - .022, .20), (x + .022, .20), (x + .03, .19), (x + .03, 0.0)];
      k.turned(way, tag: x > 0 ? Stuff.plateLeft : Stuff.plateRight, bone: Bone.sled, sides: 36, at: const V3(0, .06, 0));
      k.box(V3(x * .74, -.23, .36), const V3(.02, .85, .02), tag: Stuff.frame, turn: up);
    }
    k
      ..box(V3(0, -.60, -.47), const V3(.18, .36, .04), tag: Stuff.pad, soft: .55, turn: Rot.lean(-50))
      ..box(V3(0, -.86, -.05), const V3(.18, .04, .15), tag: Stuff.pad, soft: .55, turn: Rot.lean(-12))
      ..box(const V3(0, -.96, .1), const V3(.03, .025, .80), tag: Stuff.frame)
      ..box(const V3(0, -.90, -.35), const V3(.03, .09, .03), tag: Stuff.frame)
      ..box(const V3(0, -.90, -.05), const V3(.03, .07, .03), tag: Stuff.frame)
      ..box(const V3(.255, -.36, .86), const V3(.022, .63, .022), tag: Stuff.frame)
      ..box(const V3(-.255, -.36, .86), const V3(.022, .63, .022), tag: Stuff.frame)
      ..box(const V3(0, -.97, .86), const V3(.28, .02, .03), tag: Stuff.frame);
  },
  pose: (rig, t) {
    const hips = V3(0, -0.735, -0.10), lean = -50.0, d = V3(0, .7071, .7071);
    final ankle = hips + d * _mix(rig.thigh + rig.shin - .035, .60, t) + const V3(0, .02, .0);
    final sh = _shoulder(rig, hips, -42, lean, lean);
    return Pose(
      hips: hips,
      pelvis: -42,
      spine: lean,
      chest: lean,
      neck: -36,
      head: -30,
      leg: Leg(V3(.15, ankle.y, ankle.z), lean: -135, toesOut: 8, knee: const V3(.35, 1, -1)),
      sled: V3(0, ankle.y, ankle.z) + d * .105 + const V3(0, .7071, -.7071) * .04,
      sledTurn: Rot.lean(45),
      hand: Hand(V3(.235, -.74, sh.z + .40), thumb: const V3(0, .3, 1), palm: const V3(-1, 0, 0), elbow: const V3(1, -.3, -.6)),
    );
  },
);

/// A roller that rides on both shins: [z] in front of them or behind, near the ankle.
void _roller(Kit k, double z) {
  for (var s = 0; s < 2; s++) {
    final m = s == 0 ? 1.0 : -1.0;
    k.turned([(m * .175 - .11, 0.0), (m * .175 - .11, .05), (m * .175 - .10, .058), (m * .175 + .10, .058), (m * .175 + .11, .05), (m * .175 + .11, 0.0)], tag: Stuff.pad, bone: Bone.shin(s), sides: 16, at: V3(0, -.80, z));
  }
}

final legCurl = Lift(
  id: 'Lying_Leg_Curls',
  steps: const [
    'Lie face down, knees just past the edge, the roller above your heels.',
    'Curl your heels toward you. Hips stay on the pad.',
    'Lower slowly until your legs are almost straight.',
  ],
  startsLow: true,
  yaw: 1.95,
  zoom: .98,
  pitch: .26,
  look: const V3(0, -0.46, -0.14),
  build: (k) {
    _roller(k, -.155);
    k
      ..box(const V3(0, -.50, .28), const V3(.18, .04, .62), tag: Stuff.pad, soft: .55)
      ..box(const V3(0, -.76, .62), const V3(.035, .22, .035), tag: Stuff.frame)
      ..box(const V3(0, -.76, -.20), const V3(.035, .22, .035), tag: Stuff.frame)
      ..box(const V3(0, -.98, .62), const V3(.26, .02, .035), tag: Stuff.frame)
      ..box(const V3(0, -.98, -.20), const V3(.26, .02, .035), tag: Stuff.frame)
      ..box(const V3(0, -.96, .20), const V3(.025, .025, .42), tag: Stuff.frame)
      ..turned(const [(-.26, 0.0), (-.26, .016), (.26, .016), (.26, 0.0)], tag: Stuff.steel, bone: Bone.world, at: const V3(0, -.60, .74));
  },
  pose: (rig, t) {
    const hips = V3(0, -0.365, 0.08);
    final a = _mix(4, 122, t) * math.pi / 180;
    final shin = V3(0, math.sin(a), -math.cos(a));
    return Pose(
      hips: hips,
      pelvis: 88,
      spine: 86,
      chest: 88,
      neck: 80,
      head: 74,
      leg: Leg(rig.ankle(hips, const V3(0.02, -.06, -1), shin), lean: 90 + _mix(4, 122, t) - 8, toesOut: 0, knee: const V3(0, -1, -.25)),
      hand: const Hand(V3(.215, -.60, .74), thumb: V3(-1, 0, 0), palm: V3(0, 0, -1), elbow: V3(1, -.5, .2)),
    );
  },
);

final legExtension = Lift(
  id: 'Leg_Extensions',
  steps: const [
    'Sit back against the pad, knees at the edge, the roller on your lower shins.',
    'Straighten your legs. Hold for a moment at the top.',
    'Lower slowly. Do not let the weight drop.',
  ],
  startsLow: true,
  yaw: 1.05,
  zoom: 1.16,
  pitch: .14,
  look: const V3(0, -0.33, 0.12),
  build: (k) {
    _roller(k, .06);
    k
      ..box(const V3(0, -.465, .04), const V3(.19, .04, .30), tag: Stuff.pad, soft: .55)
      ..box(const V3(0, -.46, -.23) + Rot.lean(-14)(const V3(0, .36, -.03)), const V3(.16, .36, .035), tag: Stuff.pad, soft: .55, turn: Rot.lean(-14))
      ..box(const V3(0, -.74, -.05), const V3(.04, .24, .04), tag: Stuff.frame)
      ..box(const V3(0, -.98, -.05), const V3(.26, .02, .04), tag: Stuff.frame)
      ..box(const V3(0, -.97, -.05), const V3(.03, .025, .36), tag: Stuff.frame)
      ..turned(const [(-.27, 0.0), (-.27, .016), (.27, .016), (.27, 0.0)], tag: Stuff.steel, bone: Bone.world, at: const V3(0, -.52, -.05));
  },
  pose: (rig, t) {
    const hips = V3(0, -.355, -.06), lean = -13.0;
    final deg = _mix(-8, 84, t), a = deg * math.pi / 180;
    return Pose(
      hips: hips,
      pelvis: lean,
      spine: lean,
      chest: lean,
      leg: Leg(rig.ankle(hips, const V3(.05, .0, 1), V3(0, -math.cos(a), math.sin(a))), lean: -deg, toesOut: 4, knee: const V3(.05, 1, .3)),
      hand: const Hand(V3(.245, -.50, -.05), thumb: V3(-.4, 0, 1), palm: V3(-1, 0, -.4), elbow: V3(.5, 0, -1)),
    );
  },
);

/// Up on the balls of the feet: the ball stays where it is, everything else rides on it.
({Leg leg, double hips}) _onToes(Rig rig, double deg, {double x = .13, double floorY = floor}) {
  final ball = V3(x, floorY + .02, .085);
  final ankle = ball + Rot.lean(deg)(const V3(0, .06, -.14));
  return (leg: Leg(ankle, lean: deg, toesOut: 5, knee: const V3(.08, 0, 1)), hips: ankle.y + .9965);
}

final calfRaise = Lift(
  id: 'Standing_Calf_Raises',
  steps: const [
    'Balls of your feet on the step, shoulders under the pads, knees straight.',
    'Rise as high as you can on your toes. Pause at the top.',
    'Lower slowly until your heels are below the step.',
  ],
  startsLow: true,
  yaw: 2.2,
  zoom: .95,
  look: const V3(0, 0.02, 0),
  lift: 1.0,
  lower: 1.6,
  build: (k) {
    k
      ..box(const V3(0, -.94, .13), const V3(.26, .06, .10), tag: Stuff.pad, soft: .4)
      ..box(const V3(0, .02, .52), const V3(.04, 1.02, .04), tag: Stuff.frame)
      ..box(const V3(0, -.98, .52), const V3(.30, .02, .27), tag: Stuff.frame)
      ..box(const V3(0, .02, .43), const V3(.27, .035, .035), tag: Stuff.frame, bone: Bone.sled);
    for (final x in const [-.185, .185]) {
      k
        ..box(V3(x, 0, .0), const V3(.065, .04, .14), tag: Stuff.pad, soft: .6, bone: Bone.sled)
        ..box(V3(x, .02, .28), const V3(.025, .025, .16), tag: Stuff.frame, bone: Bone.sled);
    }
  },
  pose: (rig, t) {
    final f = _onToes(rig, _mix(-14, 34, t), floorY: floor + .10);
    final hips = V3(0, f.hips, -.055);
    final sh = _shoulder(rig, hips, 0, 0, 0);
    return Pose(
      hips: hips,
      pelvis: 0,
      spine: 0,
      chest: 0,
      leg: f.leg,
      sled: V3(0, sh.y + .118, sh.z + .03),
      hand: Hand(V3(.185, sh.y + .10, sh.z + .27), thumb: const V3(0, 1, .2), palm: const V3(-1, 0, 0), elbow: const V3(.5, -1, .2)),
    );
  },
);

final calfRaiseDumbbells = Lift(
  id: 'Standing_Dumbbell_Calf_Raise',
  steps: const [
    'Stand tall, a dumbbell in each hand, feet under your hips.',
    'Rise as high as you can on your toes. Pause at the top.',
    'Lower your heels slowly. A step under your toes makes it harder.',
  ],
  startsLow: true,
  yaw: 2.2,
  zoom: .98,
  lift: 1.0,
  lower: 1.6,
  build: (k) => k.dumbbells(),
  pose: (rig, t) {
    final f = _onToes(rig, _mix(0, 36, t));
    final hips = V3(0, f.hips, -.055), sh = _shoulder(rig, hips, 0, 0, 0);
    return Pose(hips: hips, pelvis: 0, spine: 0, chest: 0, leg: f.leg, hand: _hanging(.315, sh.y - rig.armLength * .985 - .115, sh.z + .02));
  },
);

/// Arms out to the side like wings: [deg] from hanging to level, the elbows a little bent.
Hand _wing(Rig rig, V3 sh, double deg, {double front = .10}) {
  final a = deg * math.pi / 180, r = rig.armLength * .955 + .11;
  return Hand(sh + V3(math.sin(a) * r, -math.cos(a) * r, front), thumb: const V3(0, 0, 1), palm: V3(-math.cos(a), -math.sin(a), 0), elbow: V3(.1, _mix(0, .5, deg / 90), -1));
}

final lateral = Lift(
  id: 'Side_Lateral_Raise',
  steps: const [
    'Stand tall, dumbbells at your sides, elbows a little bent.',
    'Raise your arms out to the side until your hands are at shoulder height.',
    'Lower them slowly. No swinging: if you need to swing, go lighter.',
  ],
  startsLow: true,
  yaw: .55,
  zoom: .98,
  build: (k) => k.dumbbells(head: .058),
  pose: (rig, t) {
    const hipsZ = -.079, feet = V3(.15, _ankle, -.055);
    final hips = V3(0, rig.tall(feet, hipsZ), hipsZ), sh = _shoulder(rig, hips, 2, 3, 4);
    return Pose(hips: hips, pelvis: 2, spine: 3, chest: 4, shrug: _mix(0, 7, t), feet: feet, hand: _wing(rig, sh, _mix(9, 86, t)));
  },
);

final reverseFly = Lift(
  id: 'Reverse_Flyes',
  steps: const [
    'Bend at the hips until your chest faces the floor. Arms hang down, palms in.',
    'Open your arms wide until they are level with your back.',
    'Lower them slowly. Your back stays still.',
  ],
  startsLow: true,
  yaw: 2.35,
  zoom: .98,
  pitch: .16,
  look: const V3(0, -0.18, 0.05),
  build: (k) => k.dumbbells(head: .058),
  pose: (rig, t) {
    const hips = V3(0, -.03, -.29), feet = V3(.15, _ankle, -.055);
    final sh = _shoulder(rig, hips, 72, 72, 70);
    return Pose(hips: hips, pelvis: 72, spine: 72, chest: 70, neck: 60, head: 52, feet: feet, hand: _wing(rig, sh, _mix(-4, 80, t), front: .05));
  },
);

/// The hand at the end of a forearm that points [deg] up from straight down, the elbow at [elbow].
Hand _forearm(Rig rig, V3 elbow, double deg, {required bool palmUp, double? x, required V3 pole}) {
  final a = deg * math.pi / 180, d = V3(0, -math.cos(a), math.sin(a)), n = V3(0, math.sin(a), math.cos(a));
  final at = elbow + d * (rig.foreArm + .118) + n * (palmUp ? .022 : -.022);
  return Hand(V3(x ?? at.x, at.y, at.z), thumb: V3(palmUp ? 1 : -1, 0, 0), palm: palmUp ? n : n * -1, elbow: pole);
}

final curl = Lift(
  id: 'Dumbbell_Bicep_Curl',
  steps: const [
    'Stand tall, arms straight, palms forward.',
    'Curl the weights up. Your elbows stay at your sides.',
    'Lower them slowly until your arms are straight again.',
  ],
  startsLow: true,
  yaw: .80,
  zoom: .98,
  build: (k) => k.dumbbells(head: .064),
  pose: (rig, t) {
    const hipsZ = -.079, feet = V3(.15, _ankle, -.055);
    final hips = V3(0, rig.tall(feet, hipsZ), hipsZ), sh = _shoulder(rig, hips, 0, 0, 0);
    final elbow = sh + V3(.045, -rig.upperArm * .985, _mix(-.02, .035, t));
    return Pose(hips: hips, pelvis: 0, spine: 0, chest: 0, feet: feet, hand: _forearm(rig, elbow, _mix(9, 136, t), palmUp: true, pole: V3(.15, _mix(-.2, -1, t), -1)));
  },
);

final pushdown = Lift(
  id: 'Triceps_Pushdown',
  steps: const [
    'Stand close to the cable, elbows at your sides, hands at chest height.',
    'Push the bar down until your arms are straight. Only your forearms move.',
    'Let it rise slowly until your forearms are a little above level.',
  ],
  startsLow: true,
  yaw: 1.95,
  zoom: .94,
  look: const V3(0, 0.0, 0.16),
  build: (k) => k
    ..handle(.23)
    ..cable(Bone.bar, const V3(0, 0, 0), Bone.world, const V3(0, .92, .30))
    ..tower(z: .72, y: .93, height: 1.03, arm: true, armTo: .30),
  pose: (rig, t) {
    const hipsZ = -.10, feet = V3(.13, _ankle, -.055);
    final hips = V3(0, rig.tall(feet, hipsZ) - .004, hipsZ), sh = _shoulder(rig, hips, 6, 9, 11);
    final elbow = sh + V3(.03, -rig.upperArm * .985, .0);
    final h = _forearm(rig, elbow, _mix(102, 14, t), palmUp: false, x: .20, pole: const V3(.2, -.6, -1));
    return Pose(hips: hips, pelvis: 6, spine: 9, chest: 11, feet: feet, bar: V3(0, h.at.y, h.at.z), hand: h);
  },
);

/// On the back, pressing dumbbells: [lean] is how far the trunk leans back.
Pose _dumbbellPress(Rig rig, double t, V3 hips, double lean, Leg leg) {
  final sh = _shoulder(rig, hips, lean + 4, lean, lean - 8);
  final top = V3(.235, sh.y + rig.armLength * .97 + .075, sh.z + .03);
  final low = V3(.43, sh.y + .125, sh.z + .16);
  return Pose(
    hips: hips,
    pelvis: lean + 4,
    spine: lean,
    chest: lean - 8,
    neck: lean,
    head: lean,
    leg: leg,
    hand: Hand(V3(_mix(top.x, low.x, _ease(t)), _mix(top.y, low.y, t), _mix(top.z, low.z, t)), thumb: const V3(-1, 0, .25), palm: const V3(.1, .5, 1), elbow: V3(1, -.8, .55)),
  );
}

final benchDumbbells = Lift(
  id: 'Dumbbell_Bench_Press',
  steps: const [
    'Lie down, dumbbells over your shoulders, shoulder blades together. Feet flat.',
    'Lower them beside your chest, elbows a bit in.',
    'Press up and slightly together until your arms are straight.',
  ],
  yaw: 1.05,
  pitch: .36,
  zoom: 1.12,
  look: const V3(0, -0.42, -0.22),
  build: (k) => k
    ..dumbbells()
    ..bench(top: _benchTop, from: -1.02, to: 0.20),
  pose: (rig, t) => _dumbbellPress(rig, t, V3(0, _benchTop + .105, .06), -88, const Leg(V3(.29, _ankle, .42), toesOut: 14, knee: V3(.3, 0, 1))),
);

final incline = Lift(
  id: 'Incline_Dumbbell_Press',
  steps: const [
    'Set the bench to about 30 degrees. Dumbbells over your shoulders.',
    'Lower them to the sides of your upper chest, elbows a bit in.',
    'Press straight up until your arms are straight.',
  ],
  yaw: 1.05,
  pitch: .24,
  zoom: 1.10,
  look: const V3(0, -0.28, -0.14),
  build: (k) => k
    ..dumbbells()
    ..box(const V3(0, -.545, .07), const V3(.16, .04, .17), tag: Stuff.pad, soft: .55)
    ..box(const V3(0, -.535, -.10) + Rot.lean(-58)(const V3(0, .44, -.035)), const V3(.155, .44, .04), tag: Stuff.pad, soft: .55, turn: Rot.lean(-58))
    ..box(const V3(0, -.79, .07), const V3(.035, .21, .035), tag: Stuff.frame)
    ..box(const V3(0, -.72, -.52), const V3(.03, .28, .03), tag: Stuff.frame)
    ..box(const V3(0, -.98, .07), const V3(.24, .02, .035), tag: Stuff.frame)
    ..box(const V3(0, -.98, -.52), const V3(.24, .02, .035), tag: Stuff.frame)
    ..box(const V3(0, -.96, -.22), const V3(.025, .025, .30), tag: Stuff.frame),
  pose: (rig, t) => _dumbbellPress(rig, t, const V3(0, -.405, .035), -55, const Leg(V3(.26, _ankle, .44), toesOut: 14, knee: V3(.3, .4, 1))),
);

final facePull = Lift(
  id: 'Face_Pull',
  steps: const [
    'Set the rope at face height. Step back until your arms are straight.',
    'Pull the rope toward your face and apart. Elbows high, hands beside your ears.',
    'Go back slowly. Do not lean.',
  ],
  startsLow: true,
  yaw: 2.35,
  zoom: 1.0,
  look: const V3(0, 0.0, 0.18),
  build: (k) => k
    ..cable(Bone.bar, const V3(0, 0, 0), Bone.world, const V3(0, .72, .98))
    ..cable(Bone.bar, const V3(0, 0, 0), Bone.held(0), const V3(-.09, 0, 0), radius: .013, tag: Stuff.pad)
    ..cable(Bone.bar, const V3(0, 0, 0), Bone.held(1), const V3(-.09, 0, 0), radius: .013, tag: Stuff.pad)
    ..tower(z: 1.05, y: .72),
  pose: (rig, t) {
    const hipsZ = -.10, feet = V3(.15, _ankle, -.055);
    final hips = V3(0, rig.tall(feet, hipsZ) - .003, hipsZ), sh = _shoulder(rig, hips, 0, -1, -2);
    final far = V3(.06, sh.y + .05, sh.z + .612), near = V3(.285, sh.y + .19, sh.z + .19);
    final at = V3(_mix(far.x, near.x, _ease(t)), _mix(far.y, near.y, t), _mix(far.z, near.z, t));
    return Pose(
      hips: hips,
      pelvis: 0,
      spine: -1,
      chest: -2,
      feet: feet,
      bar: V3(0, at.y + .02, at.z + _mix(.13, .20, t)),
      hand: Hand(at, thumb: V3(_mix(0, .25, t), .55, -1), palm: V3(-1, 0, _mix(0, .1, t)), elbow: V3(1, _mix(-.2, .12, t), _mix(-.1, -.45, t))),
    );
  },
);

final crunch = Lift(
  id: 'Cable_Crunch',
  steps: const [
    'Kneel under the cable and hold the rope beside your head.',
    'Curl your ribs down toward your hips. Your hips stay where they are.',
    'Come up slowly until your back is straight.',
  ],
  startsLow: true,
  yaw: 1.25,
  zoom: .92,
  look: const V3(0, -0.02, 0.12),
  build: (k) => k
    ..cable(Bone.bar, const V3(0, 0, 0), Bone.world, const V3(0, .92, .34))
    ..cable(Bone.bar, const V3(0, 0, 0), Bone.held(0), const V3(-.09, 0, 0), radius: .013, tag: Stuff.pad)
    ..cable(Bone.bar, const V3(0, 0, 0), Bone.held(1), const V3(-.09, 0, 0), radius: .013, tag: Stuff.pad)
    ..tower(z: .80, y: .93, height: 1.03, arm: true, armTo: .34)
    ..box(const V3(0, -.985, -.16), const V3(.26, .015, .42), tag: Stuff.pad, soft: .5),
  pose: (rig, t) {
    const hips = V3(0, -.455, -.10);
    final pelvis = _mix(12, 26, t), spine = _mix(16, 62, t), chest = _mix(18, 98, t);
    final neck = hips + Rig.trunk(rig.joints, pelvis, spine, chest, Bone.neck), face = Rot.lean(chest);
    final at = neck + face(const V3(.115, .10, .17));
    return Pose(
      hips: hips,
      pelvis: pelvis,
      spine: spine,
      chest: chest,
      neck: _mix(22, 104, t),
      head: _mix(24, 112, t),
      leg: Leg(V3(.14, -.905, -.565), lean: 84, toesOut: 0, knee: const V3(.1, -1, 1)),
      bar: neck + face(const V3(0, .30, .22)),
      hand: Hand(at, thumb: face(const V3(-.2, 1, .1)), palm: face(const V3(-1, -.2, 0)), elbow: face(const V3(.55, -1, .25))),
    );
  },
);

final goblet = Lift(
  id: 'edbv1_yn8yg1r',
  steps: const [
    'Hold one dumbbell upright against your chest. Feet as wide as your shoulders.',
    'Sit straight down. Elbows go between your knees, chest stays up.',
    'Go until your hips are below your knees, then drive up through the whole foot.',
  ],
  yaw: .90,
  look: const V3(0, -0.06, 0),
  build: (k) => k.dumbbell(bone: Bone.bar, head: .088, length: .19),
  pose: (rig, t) {
    const feet = V3(.24, _ankle, -.055);
    final pelvis = _mix(0, 30, t), spine = _mix(0, 28, t), chest = _mix(0, 20, t);
    final z = _mix(-.079, -.30, t), hips = V3(0, _mix(rig.tall(feet, z), -.56, t), z);
    final at = hips + rig.onChest(pelvis, spine, chest, const V3(0, .52, .200)), turn = Rot.lean(chest * .6);
    final up = turn(V3.up);
    return Pose(
      hips: hips,
      pelvis: pelvis,
      spine: spine,
      chest: chest,
      neck: _mix(0, 10, t),
      feet: feet,
      toesOut: 22,
      kneesOut: _mix(.3, .48, t),
      bar: at,
      barTurn: Rot.about(V3.forward, math.pi / 2).then(turn),
      hand: Hand(at + V3(.052, 0, 0) + up * .035, thumb: turn(const V3(-.25, .35, 1)), palm: turn(const V3(-1, .35, 0)), elbow: const V3(.35, -1, .15)),
    );
  },
);

final oneArmRow = Lift(
  id: 'One-Arm_Dumbbell_Row',
  steps: const [
    'One knee and one hand on the bench, back flat, the dumbbell under your shoulder.',
    'Pull it toward your hip. Your elbow brushes your side.',
    'Lower it slowly until your arm is straight. Your back does not turn.',
  ],
  startsLow: true,
  yaw: 1.85,
  zoom: 1.12,
  pitch: .16,
  look: const V3(0, -0.28, 0.08),
  build: (k) => k
    ..dumbbell(side: 1, head: .080)
    ..box(const V3(.17, -.545, .13), const V3(.13, .04, .60), tag: Stuff.pad, soft: .55)
    ..box(const V3(.17, -.79, .55), const V3(.03, .21, .03), tag: Stuff.frame)
    ..box(const V3(.17, -.79, -.28), const V3(.03, .21, .03), tag: Stuff.frame)
    ..box(const V3(.17, -.98, .55), const V3(.22, .02, .03), tag: Stuff.frame)
    ..box(const V3(.17, -.98, -.28), const V3(.22, .02, .03), tag: Stuff.frame)
    ..box(const V3(.17, -.95, .13), const V3(.025, .025, .42), tag: Stuff.frame),
  pose: (rig, t) {
    const hips = V3(0, .035, -.16);
    final sh = _shoulder(rig, hips, 80, 81, 82);
    return Pose(
      hips: hips,
      pelvis: 80,
      spine: 81,
      chest: 82,
      neck: 74,
      head: 68,
      leg: const Leg(V3(.16, -.445, -.60), lean: 84, toesOut: 0, knee: V3(.05, -1, 1)),
      rightLeg: const Leg(V3(.20, _ankle, -.20), toesOut: 10, knee: V3(.1, 0, 1)),
      hand: Hand(V3(.19, -.455, sh.z + .06), thumb: const V3(-1, 0, .2), palm: const V3(0, -.25, -1), elbow: const V3(1, 0, -.4)),
      rightHand: Hand(V3(_mix(sh.x, .25, t), _mix(sh.y - rig.armLength * .985 - .115, sh.y - .215, t), _mix(sh.z, sh.z - .245, _ease(t))), thumb: const V3(0, 0, 1), palm: const V3(-1, 0, 0), elbow: V3(.12, .55, -1)),
    );
  },
);

final lunge = Lift(
  id: 'Dumbbell_Lunges',
  steps: const [
    'Stand tall, a dumbbell in each hand.',
    'Take a big step forward and sink until both knees are bent to a right angle.',
    'Push off your front foot to come back. Then the other leg.',
  ],
  yaw: 1.25,
  zoom: .98,
  look: const V3(0, 0.0, 0.14),
  lower: 1.9,
  lift: 1.6,
  build: (k) => k.dumbbells(),
  pose: (rig, t) {
    final step = _ease((t / .55).clamp(0.0, 1.0)), sink = _ease(((t - .25) / .75).clamp(0.0, 1.0));
    final heel = _mix(0, 52, sink), ball = V3(.13, floor + .02, .085);
    final back = ball + Rot.lean(heel)(const V3(0, .06, -.14));
    final front = V3(.13, _ankle + .11 * math.sin(math.pi * step), _mix(-.055, .72, step));
    final z = _mix(-.079, .22, step);
    final tall = math.min(rig.tall(V3(back.x, back.y, back.z), z), rig.tall(front, z));
    final hips = V3(0, _mix(tall, -.425, sink), z), sh = _shoulder(rig, hips, 2, 4, 5);
    return Pose(
      hips: hips,
      pelvis: 2,
      spine: 4,
      chest: 5,
      leg: Leg(back, lean: heel, toesOut: 2, knee: const V3(.02, -.3, 1)),
      rightLeg: Leg(front, lean: -14 * math.sin(math.pi * step), toesOut: 4, knee: const V3(.08, 0, 1)),
      hand: _hanging(.315, sh.y - rig.armLength * .985 - .115, sh.z + .01),
    );
  },
);

final tricepsExtension = Lift(
  id: 'edbv1_kont8Ut',
  steps: const [
    'Sit tall, one dumbbell held overhead with both hands.',
    'Bend your elbows and lower it behind your head. Elbows point up.',
    'Straighten your arms until it is overhead again.',
  ],
  yaw: 1.50,
  zoom: 0.96,
  look: const V3(0, 0.02, 0),
  build: (k) => k
    ..dumbbell(bone: Bone.bar, head: .085, length: .18)
    ..seat(top: _seat, z: -0.03, lean: 6, back: .28),
  pose: (rig, t) {
    const hips = V3(0, _sit, -.04);
    final sh = _shoulder(rig, hips, -3, -2, -2);
    // The elbows stay up beside the head; the forearms swing behind it.
    final deg = _mix(8, 128, t) * math.pi / 180;
    final elbow = V3(.15, sh.y + rig.upperArm * _mix(.985, .95, t), sh.z + .05);
    final d = V3(0, math.cos(deg), -math.sin(deg)), at = elbow + d * (rig.foreArm + .115);
    final turn = Rot.about(V3.right, -deg);
    return Pose(
      hips: hips,
      pelvis: -3,
      spine: -2,
      chest: -2,
      neck: _mix(4, 10, t),
      head: _mix(4, 10, t),
      shrug: 20,
      leg: _seated,
      bar: V3(0, at.y, at.z) - d * .045,
      barTurn: Rot.about(V3.forward, math.pi / 2).then(turn),
      hand: Hand(V3(.05, at.y, at.z), thumb: turn(const V3(-.45, -.2, -1)), palm: turn(const V3(-1, .55, .3)), elbow: V3(.45, .5, 1)),
    );
  },
);
