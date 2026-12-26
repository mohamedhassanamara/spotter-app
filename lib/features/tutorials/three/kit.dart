import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/three/mesh.dart';
import 'rig.dart';
import 'vec.dart';

/// What the equipment is made of; follows the body's tags (0 to 21).
abstract final class Stuff {
  static const steel = 22, plateLeft = 23, plateRight = 24, pad = 25, frame = 26, collarLeft = 27, collarRight = 28, bell = 29, cable = 30;
  static const count = 31;
}

/// One point of a cable: [t] of the way from [a] on one bone to [b] on another, on a ring of [radius] at [angle].
class Hanging {
  const Hanging(this.index, this.from, this.a, this.to, this.b, this.t, this.angle, this.radius);
  final int index, from, to;
  final V3 a, b;
  final double t, angle, radius;
}

/// Builds barbells and benches out of rings and boxes. 1 unit = 0.9 m (the lifter is 1.80 m and 2 units tall), so a bar is 2.44 long
/// and a big plate 0.5 across, as in the gym.
class Kit {
  final _p = <double>[], _n = <double>[], _shade = <int>[], _tag = <int>[], _bone = <int>[], _t = <int>[];

  int _v(V3 p, V3 n, int tag, int bone, double shade) {
    _p.addAll([p.x, p.y, p.z]);
    _n.addAll([n.x, n.y, n.z]);
    _shade.add((shade * 255).round());
    _tag.add(tag);
    _bone.add(bone);
    return _shade.length - 1;
  }

  /// A solid turned round the left–right axis: [profile] goes from left to right as (x, radius); a sharp edge between two points
  /// that share neither.
  void turned(List<(double, double)> profile, {required int tag, int bone = Bone.bar, int sides = 14, double shade = 1, V3 at = const V3(0, 0, 0)}) {
    for (var i = 0; i + 1 < profile.length; i++) {
      final (x0, r0) = profile[i];
      final (x1, r1) = profile[i + 1];
      final l = math.sqrt((x1 - x0) * (x1 - x0) + (r1 - r0) * (r1 - r0));
      if (l < 1e-9) continue;
      final nx = -(r1 - r0) / l, nr = (x1 - x0) / l;
      final base = _shade.length;
      for (var k = 0; k <= sides; k++) {
        final a = 2 * math.pi * k / sides, c = math.cos(a), s = math.sin(a);
        final n = V3(nx, nr * c, nr * s);
        _v(at + V3(x0, r0 * c, r0 * s), n, tag, bone, shade);
        _v(at + V3(x1, r1 * c, r1 * s), n, tag, bone, shade);
      }
      for (var k = 0; k < sides; k++) {
        final a = base + k * 2;
        _t.addAll([a, a + 2, a + 1, a + 1, a + 2, a + 3]);
      }
    }
  }

  /// A box with soft edges, cut into small pieces so that a body lying on it sorts right.
  void box(V3 mid, V3 half, {required int tag, int bone = Bone.world, double shade = 1, double soft = 0.25, Rot turn = Rot.none}) {
    void face(V3 n, V3 u, V3 v, int cu, int cv) {
      final base = _shade.length;
      for (var i = 0; i <= cu; i++) {
        for (var j = 0; j <= cv; j++) {
          final a = i / cu * 2 - 1, b = j / cv * 2 - 1;
          final edge = (V3(n.x, n.y, n.z) + u.unit * (a.abs() == 1 ? a * soft : 0) + v.unit * (b.abs() == 1 ? b * soft : 0)).unit;
          _v(mid + turn(V3(n.x * half.x, n.y * half.y, n.z * half.z) + u * a + v * b), turn(edge), tag, bone, shade);
        }
      }
      for (var i = 0; i < cu; i++) {
        for (var j = 0; j < cv; j++) {
          final a = base + i * (cv + 1) + j;
          _t.addAll([a, a + cv + 1, a + 1, a + 1, a + cv + 1, a + cv + 2]);
        }
      }
    }

    int cut(double h) => (h / 0.045).round().clamp(1, 24);
    final x = V3(half.x, 0, 0), y = V3(0, half.y, 0), z = V3(0, 0, half.z);
    face(V3.right, y, z, cut(half.y), cut(half.z));
    face(const V3(-1, 0, 0), z, y, cut(half.z), cut(half.y));
    face(V3.up, z, x, cut(half.z), cut(half.x));
    face(const V3(0, -1, 0), x, z, cut(half.x), cut(half.z));
    face(V3.forward, x, y, cut(half.x), cut(half.y));
    face(const V3(0, 0, -1), y, x, cut(half.y), cut(half.x));
  }

  static const plateRadius = 0.25, barRadius = 0.0155;

  /// An Olympic bar with one plate a side.
  void barbell({double plate = plateRadius}) {
    const r = barRadius, inner = 0.728, end = 1.222, sleeve = 0.0278;
    // The shaft in short pieces: each sorts against the body on its own.
    const cuts = 26;
    turned([for (var i = 0; i <= cuts; i++) (-inner + 2 * inner * i / cuts, r)], tag: Stuff.steel, sides: 12);
    for (final m in const [-1.0, 1.0]) {
      final left = m > 0;
      List<(double, double)> way(List<(double, double)> l) => left ? l : [for (final (x, y) in l.reversed) (-x, y)];
      turned(way(const [(inner, r), (inner, 0.042), (inner + 0.03, 0.042), (inner + 0.03, sleeve)]), tag: left ? Stuff.collarLeft : Stuff.collarRight, sides: 24);
      const a = inner + 0.032, b = a + 0.062;
      turned(
        way([(a, 0.03), (a, plate * .34), (a + .012, plate * .38), (a + .012, plate * .60), (a + .012, plate * .80), (a, plate * .84), (a, plate * .97), (a + .008, plate), (b - .008, plate), (b, plate * .97), (b, plate * .84), (b - .012, plate * .80), (b - .012, plate * .60), (b - .012, plate * .38), (b, plate * .34), (b, 0.03)]),
        tag: left ? Stuff.plateLeft : Stuff.plateRight,
        sides: 44,
      );
      turned(way(const [(b, sleeve), (b + .03, sleeve), (b + .12, sleeve), (end, sleeve), (end, 0)]), tag: left ? Stuff.collarLeft : Stuff.collarRight, sides: 18);
    }
  }

  /// A dumbbell in a hand (or, with [bone], held by both).
  void dumbbell({int side = 0, int? bone, double head = 0.072, double length = 0.175}) {
    final b = bone ?? Bone.held(side);
    turned([(-length * .45, .0165), (0, .0165), (length * .45, .0165)], tag: Stuff.steel, bone: b, sides: 10);
    for (final m in const [-1.0, 1.0]) {
      final way = [(length * .42, 0.0), (length * .42, head * .82), (length * .50, head), (length * .92, head), (length, head * .82), (length, head * .4), (length, 0.0)];
      turned(m > 0 ? way : [for (final (x, y) in way.reversed) (-x, y)], tag: Stuff.bell, bone: b, sides: 22);
    }
  }

  void dumbbells({double head = 0.072}) {
    dumbbell(head: head);
    dumbbell(side: 1, head: head);
  }

  /// A straight handle for a cable, [half] to each side of the middle.
  void handle(double half, {int bone = Bone.bar}) =>
      turned([(-half, 0.0), (-half, .019), for (var i = 0; i <= 12; i++) (-half + half * i / 6, .015), (half, .019), (half, 0.0)], tag: Stuff.steel, bone: bone, sides: 12);

  /// A cable or a rope from a point on one bone to a point on another: it stretches as they part.
  void cable(int from, V3 a, int to, V3 b, {double radius = .0065, int tag = Stuff.cable}) {
    const cuts = 10, sides = 6;
    final base = _shade.length;
    for (var i = 0; i <= cuts; i++) {
      for (var k = 0; k < sides; k++) {
        _v(a, V3.up, tag, from, 1);
        _hanging.add(Hanging(_shade.length - 1, from, a, to, b, i / cuts, 2 * math.pi * k / sides, radius));
      }
    }
    for (var i = 0; i < cuts; i++) {
      for (var k = 0; k < sides; k++) {
        final p = base + i * sides + k, q = base + i * sides + (k + 1) % sides;
        _t.addAll([p, q, p + sides, q, q + sides, p + sides, p, p + sides, q, q, p + sides, q + sides]);
      }
    }
  }

  final _hanging = <Hanging>[];

  /// The points of the cables; [Stage] places them each frame. Their numbers count from the end of the body.
  List<Hanging> get hanging => _hanging;

  /// An upright with a pulley at [y], in front of the lifter at [z] (behind when negative).
  void tower({required double z, required double y, double height = 1.02, bool arm = false, double armTo = 0}) {
    box(V3(0, (height - 1) / 2, z), V3(.035, (height + 1) / 2, .035), tag: Stuff.frame);
    box(V3(0, -.98, z), V3(.28, .02, .035), tag: Stuff.frame);
    if (arm) box(V3(0, height - .03, (z + armTo) / 2), V3(.03, .03, (z - armTo).abs() / 2 + .03), tag: Stuff.frame);
    turned(const [(-.014, 0), (-.014, .045), (.014, .045), (.014, 0)].map((e) => (e.$1, e.$2.toDouble())).toList(), tag: Stuff.steel, bone: Bone.world, sides: 18, at: V3(0, y, arm ? armTo : z - .06));
  }

  /// A seat with, when [lean] is given, a back rest leaning that far back.
  void seat({required double top, required double z, double depth = .20, double? lean, double back = .40}) {
    box(V3(0, top - .04, z), V3(.17, .04, depth), tag: Stuff.pad, soft: .55);
    box(V3(0, (top - .08 - 1) / 2, z), V3(.035, (top - .08 + 1) / 2, .035), tag: Stuff.frame);
    box(V3(0, -.98, z), V3(.24, .02, .035), tag: Stuff.frame);
    box(V3(0, -.98, z), V3(.03, .02, .28), tag: Stuff.frame);
    if (lean != null) {
      final r = Rot.lean(-lean);
      box(V3(0, top - .02, z - depth) + r(V3(0, back, -.04)), V3(.15, back, .035), tag: Stuff.pad, soft: .55, turn: r);
    }
  }

  /// A flat bench along the lifter: its top at [top], from [from] (head) to [to] (hips).
  void bench({required double top, required double from, required double to}) {
    final mid = (from + to) / 2, half = (to - from) / 2;
    box(V3(0, top - 0.045, mid), V3(0.155, 0.045, half), tag: Stuff.pad, soft: .55);
    for (final z in [from + 0.16, to - 0.16]) {
      box(V3(0, (top - 0.09 - 1) / 2, z), V3(0.03, (top - 0.09 + 1) / 2, 0.03), tag: Stuff.frame);
      box(V3(0, -0.98, z), V3(0.26, 0.02, 0.03), tag: Stuff.frame);
    }
    box(V3(0, -0.93, mid), V3(0.025, 0.025, half - 0.16), tag: Stuff.frame);
  }

  /// The body and the equipment in one model: only then can every triangle be drawn in the right order.
  Mesh with_(Mesh body) {
    final nb = body.vertexCount, n = nb + _shade.length;
    Float32List floats(Float32List a, List<double> b) => Float32List(a.length + b.length)
      ..setAll(0, a)
      ..setAll(a.length, b);
    Uint8List bytes(Uint8List a, List<int> b) => Uint8List(a.length + b.length)
      ..setAll(0, a)
      ..setAll(a.length, b);

    final bi = Uint8List(n * 3)..setAll(0, body.boneIndex), bw = Uint8List(n * 3)..setAll(0, body.boneWeight);
    for (var i = 0; i < _bone.length; i++) {
      bi[(nb + i) * 3] = _bone[i];
      bw[(nb + i) * 3] = 255;
    }
    return Mesh(
      positions: floats(body.positions, _p),
      normals: floats(body.normals, _n),
      shade: bytes(body.shade, _shade),
      tags: bytes(body.tags, _tag),
      core: Uint8List(n)..setAll(0, body.core),
      boneIndex: bi,
      boneWeight: bw,
      triangles: Uint16List(body.triangles.length + _t.length)
        ..setAll(0, body.triangles)
        ..setAll(body.triangles.length, [for (final i in _t) i + nb]),
      boneParents: body.boneParents,
      joints: body.joints,
    );
  }
}
