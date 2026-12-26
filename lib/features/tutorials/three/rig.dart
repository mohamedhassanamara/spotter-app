import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/three/mesh.dart';
import 'vec.dart';

/// The lifter's bones, in the order the model file has them (tool/body3d/build_body.py).
abstract final class Bone {
  static const pelvis = 0, spine = 1, chest = 2, neck = 3, head = 4;
  static const _arm = 5, _side = 7;
  static int clavicle(int s) => _arm + s * _side;
  static int upperArm(int s) => _arm + 1 + s * _side;
  static int forearm(int s) => _arm + 2 + s * _side;
  static int hand(int s) => _arm + 3 + s * _side;
  static int thigh(int s) => _arm + 4 + s * _side;
  static int shin(int s) => _arm + 5 + s * _side;
  static int foot(int s) => _arm + 6 + s * _side;

  /// Not bones: where a bar lies in the hand, further along it towards the thumb, and out of the palm.
  static int grip(int s) => 19 + s * 3;
  static int axis(int s) => 20 + s * 3;
  static int palm(int s) => 21 + s * 3;
  static const count = 25;

  /// Not of the body: what both hands hold, what stands still, what each hand holds, and the part of a machine that moves.
  static const bar = 25, world = 26, sled = 29, total = 30;
  static int held(int s) => 27 + s;
}

/// A hand that holds something. Said for the left; the right one mirrors it.
class Hand {
  const Hand(this.at, {required this.thumb, required this.palm, required this.elbow});

  /// Where the handle is, which way it runs (to the thumb), where the palm looks, and where the elbow points.
  final V3 at, thumb, palm, elbow;
}

/// A foot that is not flat on the floor. Said for the left; the right one mirrors it.
class Leg {
  const Leg(this.ankle, {this.lean = 0, this.toesOut = 8, this.knee = const V3(0.15, 0, 1)});
  final V3 ankle, knee;

  /// The foot's tilt: heel up is positive.
  final double lean;
  final double toesOut;
}

/// One instant of a lift, said the way a coach would: where the hips are, how the back leans, where the bar is. Everything else
/// (knees, elbows, wrists) follows from feet that stay put and hands that stay on the bar.
class Pose {
  const Pose({
    required this.hips,
    required this.pelvis,
    required this.spine,
    required this.chest,
    this.bar = const V3(0, 0, 0),
    this.feet = const V3(0.15, -0.92, -0.055),
    this.barTurn,
    this.hand,
    this.rightHand,
    this.leg,
    this.rightLeg,
    this.sled = const V3(0, 0, 0),
    this.sledTurn = Rot.none,
    this.neck = 0,
    this.head = 0,
    this.shrug = 0,
    this.toesOut = 12,
    this.kneesOut = 0.25,
    this.grip = 0.30,
    this.palm = const V3(0, 0, -1),
    this.elbow = const V3(0.4, 0, -1),
  });

  /// The middle of the hips.
  final V3 hips;

  /// Leans in degrees, each against the world: 0 upright, 90 face down, −90 on the back.
  final double pelvis, spine, chest, neck, head;

  /// How far the shoulders are lifted, in degrees.
  final double shrug;

  /// The middle of the bar.
  final V3 bar;

  /// The left ankle; the right one mirrors it.
  final V3 feet;
  final double toesOut, kneesOut;

  /// Half the distance between the hands.
  final double grip;

  /// Where the left palm looks, and where the left elbow points.
  final V3 palm, elbow;

  /// Hands that hold something other than a barbell, and feet that leave the floor.
  final Hand? hand, rightHand;
  final Leg? leg, rightLeg;
  final Rot? barTurn;
  final V3 sled;
  final Rot sledTurn;
}

/// Turns a [Pose] into bone matrices for the mesh, and remembers where every joint went so that a test can measure it.
class Rig {
  Rig(this.mesh) : _rest = [for (var i = 0; i < Bone.count; i++) V3(mesh.joints[i * 3], mesh.joints[i * 3 + 1], mesh.joints[i * 3 + 2])];

  final Mesh mesh;
  final List<V3> _rest;
  final matrices = Float32List(Bone.total * 12);
  final at = List<V3>.filled(Bone.total, const V3(0, 0, 0));

  /// How far a hand or a foot is from where it should be, because the arm or the leg is too short. A good pose has 0.
  double reachError = 0;

  V3 rest(int bone) => _rest[bone];
  List<V3> get joints => _rest;

  void _put(int bone, Rot r, V3 to) {
    at[bone] = to;
    final from = bone < Bone.count ? _rest[bone] : const V3(0, 0, 0);
    final t = to - r(from);
    final o = bone * 12;
    matrices[o] = r.a.x;
    matrices[o + 1] = r.b.x;
    matrices[o + 2] = r.c.x;
    matrices[o + 3] = t.x;
    matrices[o + 4] = r.a.y;
    matrices[o + 5] = r.b.y;
    matrices[o + 6] = r.c.y;
    matrices[o + 7] = t.y;
    matrices[o + 8] = r.a.z;
    matrices[o + 9] = r.b.z;
    matrices[o + 10] = r.c.z;
    matrices[o + 11] = t.z;
  }

  /// Where a joint of the trunk lands. Used by the lifts to work out the hips from the bar.
  static V3 trunk(List<V3> rest, double pelvis, double spine, double chest, int to) {
    final hips = (rest[Bone.thigh(0)] + rest[Bone.thigh(1)]) * 0.5;
    var p = Rot.lean(pelvis)(rest[Bone.spine] - hips);
    p += Rot.lean(spine)(rest[Bone.chest] - rest[Bone.spine]);
    return p + Rot.lean(chest)(rest[to] - rest[Bone.chest]);
  }

  V3 shoulder(double pelvis, double spine, double chest) => trunk(_rest, pelvis, spine, chest, Bone.upperArm(0));

  /// A spot that sits on the chest in the model's own standing pose, after leaning.
  V3 onChest(double pelvis, double spine, double chest, V3 spot) {
    final hips = (_rest[Bone.thigh(0)] + _rest[Bone.thigh(1)]) * 0.5;
    return Rot.lean(pelvis)(_rest[Bone.spine] - hips) + Rot.lean(spine)(_rest[Bone.chest] - _rest[Bone.spine]) + Rot.lean(chest)(spot - _rest[Bone.chest]);
  }

  double get armLength => (_rest[Bone.forearm(0)] - _rest[Bone.upperArm(0)]).length + (_rest[Bone.hand(0)] - _rest[Bone.forearm(0)]).length;

  /// Where a point of a bone (as the model file has it) is now.
  V3 now(int bone, V3 v) {
    final o = bone * 12, m = matrices;
    return V3(m[o] * v.x + m[o + 1] * v.y + m[o + 2] * v.z + m[o + 3], m[o + 4] * v.x + m[o + 5] * v.y + m[o + 6] * v.z + m[o + 7], m[o + 8] * v.x + m[o + 9] * v.y + m[o + 10] * v.z + m[o + 11]);
  }

  /// How high the hips are when standing tall: legs straight, not locked back.
  double tall(V3 feet, double hipsZ) {
    final leg = ((_rest[Bone.shin(0)] - _rest[Bone.thigh(0)]).length + (_rest[Bone.foot(0)] - _rest[Bone.shin(0)]).length) * 0.9985;
    final dx = feet.x - _rest[Bone.thigh(0)].x, dz = feet.z - hipsZ;
    return feet.y + math.sqrt(leg * leg - dx * dx - dz * dz);
  }

  double get upperArm => (_rest[Bone.forearm(0)] - _rest[Bone.upperArm(0)]).length;
  double get foreArm => (_rest[Bone.hand(0)] - _rest[Bone.forearm(0)]).length;
  double get thigh => (_rest[Bone.shin(0)] - _rest[Bone.thigh(0)]).length;
  double get shin => (_rest[Bone.foot(0)] - _rest[Bone.shin(0)]).length;

  /// Where the ankle is when the thigh and the shin point these ways (from hips in the middle at [hips]).
  V3 ankle(V3 hips, V3 thighTo, V3 shinTo) => hips + V3(_rest[Bone.thigh(0)].x, 0, 0) + thighTo.unit * thigh + shinTo.unit * shin;

  /// Bends a two-bone limb so that its end is at [end]; the joint in between points to [pole].
  V3 _bend(V3 root, V3 end, double a, double b, V3 pole) {
    final d = end - root;
    final l = d.length;
    final reach = l.clamp((a - b).abs() + 1e-4, (a + b) * 0.9995);
    reachError = math.max(reachError, (l - reach).abs());
    final n = d.unit, k = (a * a + reach * reach - b * b) / (2 * reach);
    return root + n * k + pole.off(n).unit * math.sqrt(math.max(0, a * a - k * k));
  }

  void solve(Pose p) {
    reachError = 0;
    final hips0 = (_rest[Bone.thigh(0)] + _rest[Bone.thigh(1)]) * 0.5;
    final rp = Rot.lean(p.pelvis), rs = Rot.lean(p.spine), rc = Rot.lean(p.chest), rn = Rot.lean(p.neck), rh = Rot.lean(p.head);
    _put(Bone.pelvis, rp, p.hips + rp(_rest[Bone.pelvis] - hips0));
    final spine = p.hips + rp(_rest[Bone.spine] - hips0);
    _put(Bone.spine, rs, spine);
    final chest = spine + rs(_rest[Bone.chest] - _rest[Bone.spine]);
    _put(Bone.chest, rc, chest);
    final neck = chest + rc(_rest[Bone.neck] - _rest[Bone.chest]);
    _put(Bone.neck, rn, neck);
    _put(Bone.head, rh, neck + rn(_rest[Bone.head] - _rest[Bone.neck]));
    _put(Bone.bar, p.barTurn ?? Rot.none, p.bar);
    _put(Bone.world, Rot.none, const V3(0, 0, 0));
    _put(Bone.sled, p.sledTurn, p.sled);

    for (var s = 0; s < 2; s++) {
      final m = s == 0 ? 1.0 : -1.0;
      V3 side(V3 v) => V3(v.x * m, v.y, v.z);
      // The leg.
      final hip = p.hips + rp(_rest[Bone.thigh(s)] - hips0), leg = (s == 1 ? p.rightLeg : null) ?? p.leg ?? Leg(p.feet, toesOut: p.toesOut, knee: V3(p.kneesOut, 0, 1)), ankle = side(leg.ankle);
      final t0 = _rest[Bone.shin(s)] - _rest[Bone.thigh(s)], t1 = _rest[Bone.foot(s)] - _rest[Bone.shin(s)];
      final out = side(leg.knee);
      final knee = _bend(hip, ankle, t0.length, t1.length, out);
      final hinge = out.cross(ankle - hip), hinge0 = V3.forward.cross(_rest[Bone.foot(s)] - _rest[Bone.thigh(s)]);
      _put(Bone.thigh(s), Rot.match(t0, hinge0, knee - hip, hinge), hip);
      _put(Bone.shin(s), Rot.match(t1, hinge0, ankle - knee, hinge), knee);
      _put(Bone.foot(s), Rot.about(V3.up, leg.toesOut * m * math.pi / 180).then(Rot.lean(leg.lean)), ankle);

      // The shoulder rides on the chest and lifts a little when the arm goes up.
      final rcl = Rot.about(V3.forward, p.shrug * m * math.pi / 180).then(rc);
      final cl = chest + rc(_rest[Bone.clavicle(s)] - _rest[Bone.chest]);
      _put(Bone.clavicle(s), rcl, cl);
      final sh = cl + rcl(_rest[Bone.upperArm(s)] - _rest[Bone.clavicle(s)]);

      // The hand holds the bar: its grip lies on it, the thumb towards the middle.
      final g0 = _rest[Bone.grip(s)], ax0 = _rest[Bone.axis(s)] - g0, pl0 = _rest[Bone.palm(s)] - g0;
      final hold = (s == 1 ? p.rightHand : null) ?? p.hand ?? Hand(V3(p.grip, p.bar.y, p.bar.z), thumb: const V3(-1, 0, 0), palm: p.palm, elbow: p.elbow);
      final hand = Rot.match(ax0, pl0, side(hold.thumb), side(hold.palm));
      final grip = side(hold.at);
      final wrist = grip - hand(g0 - _rest[Bone.hand(s)]);
      final u0 = _rest[Bone.forearm(s)] - _rest[Bone.upperArm(s)], f0 = _rest[Bone.hand(s)] - _rest[Bone.forearm(s)];
      final pole = side(hold.elbow);
      final elbow = _bend(sh, wrist, u0.length, f0.length, pole);
      final whole0 = _rest[Bone.hand(s)] - _rest[Bone.upperArm(s)], pole0 = u0.off(whole0.unit);
      final h0 = pole0.cross(whole0), h1 = pole.cross(wrist - sh);
      _put(Bone.upperArm(s), Rot.match(u0, h0, elbow - sh, h1), sh);
      final fore = Rot.match(f0, h0, wrist - elbow, h1), along = (wrist - elbow).unit;
      // The forearm turns with the hand, as the two bones in it do.
      final hingeNow = h1.off(along).unit, turned = hand(fore.inverse(hingeNow)).off(along).unit;
      final twist = math.atan2(hingeNow.cross(turned).dot(along), hingeNow.dot(turned));
      _put(Bone.forearm(s), fore.then(Rot.about(along, twist * 0.55)), elbow);
      _put(Bone.hand(s), hand, wrist);
      _put(Bone.held(s), Rot.match(V3.right, V3.up, side(hold.thumb), side(hold.palm)), grip);
      at[Bone.grip(s)] = wrist + hand(g0 - _rest[Bone.hand(s)]);
    }
  }

  /// The angle at a knee or an elbow, 180 when straight.
  double angle(int a, int b, int c) => (at[a] - at[b]).angleTo(at[c] - at[b]) * 180 / math.pi;
}
