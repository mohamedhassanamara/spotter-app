import 'dart:math' as math;

/// A point or a direction. The demos need no more vector maths than this file.
class V3 {
  const V3(this.x, this.y, this.z);
  final double x, y, z;

  static const up = V3(0, 1, 0), right = V3(1, 0, 0), forward = V3(0, 0, 1);

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);
  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => math.sqrt(dot(this));
  V3 get unit {
    final l = length;
    return l < 1e-9 ? this : this * (1 / l);
  }

  /// Without its part along [n] (a unit vector).
  V3 off(V3 n) => this - n * dot(n);
  double angleTo(V3 o) => math.acos((dot(o) / (length * o.length)).clamp(-1.0, 1.0));
  static V3 lerp(V3 a, V3 b, double t) => a + (b - a) * t;

  @override
  String toString() => '(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)}, ${z.toStringAsFixed(3)})';
}

/// A rotation, as where it takes the three axes.
class Rot {
  const Rot(this.a, this.b, this.c);
  final V3 a, b, c;

  static const none = Rot(V3.right, V3.up, V3.forward);

  /// About the left–right axis: positive leans forward.
  factory Rot.lean(double deg) {
    final t = deg * math.pi / 180, c = math.cos(t), s = math.sin(t);
    return Rot(V3.right, V3(0, c, s), V3(0, -s, c));
  }

  factory Rot.about(V3 n, double rad) {
    final c = math.cos(rad), s = math.sin(rad);
    V3 turn(V3 v) => v * c + n.cross(v) * s + n * (n.dot(v) * (1 - c));
    return Rot(turn(V3.right), turn(V3.up), turn(V3.forward));
  }

  /// Takes the pair ([d0], [h0]) to ([d1], [h1]): the direction exactly, the other as well as it can.
  factory Rot.match(V3 d0, V3 h0, V3 d1, V3 h1) {
    final p = d0.unit, q = h0.off(p).unit, r = p.cross(q), p1 = d1.unit, q1 = h1.off(p1).unit, r1 = p1.cross(q1);
    V3 turn(V3 v) => p1 * p.dot(v) + q1 * q.dot(v) + r1 * r.dot(v);
    return Rot(turn(V3.right), turn(V3.up), turn(V3.forward));
  }

  V3 call(V3 v) => a * v.x + b * v.y + c * v.z;
  Rot then(Rot o) => Rot(o(a), o(b), o(c));
  Rot get inverse => Rot(V3(a.x, b.x, c.x), V3(a.y, b.y, c.y), V3(a.z, b.z, c.z));
}
