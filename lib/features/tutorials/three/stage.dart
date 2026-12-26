import 'dart:math' as math;
import 'dart:ui';

import '../../../core/domain/muscles.dart';
import '../../../core/theme/stage_palette.dart';
import '../../../core/three/mesh.dart';
import '../../../core/three/raster.dart';
import 'kit.dart';
import 'lifts.dart';
import 'rig.dart';
import 'vec.dart';

/// One lift on its stage: poses the model and draws it. Reused from frame to frame.
class Stage {
  factory Stage(Lift lift, Mesh body, {required Set<Muscle> works, required Set<Muscle> helps}) {
    final kit = Kit();
    lift.build(kit);
    return Stage._(lift, kit.with_(body), kit.hanging, body.vertexCount, works, helps);
  }
  Stage._(this.lift, Mesh mesh, this._cables, this._from, this.works, this.helps)
      : rig = Rig(mesh),
        _raster = Raster(mesh);

  final Set<Muscle> works, helps;
  final List<Hanging> _cables;
  final int _from;

  final Lift lift;
  final Rig rig;
  final Raster _raster;

  static final _surfaces = [
    for (var i = 0; i < Stuff.count; i++)
      switch (i) { Stuff.steel || Stuff.collarLeft || Stuff.collarRight || Stuff.frame || Stuff.cable => Surface.metal, _ => Surface.skin },
  ];

  /// The floor, as nothing but the shadow on it.
  void _shadow(Canvas canvas, Size size, double yaw, double pitch, Color color) {
    final scale = size.shortestSide * 0.45 * lift.zoom, mid = (rig.at[Bone.foot(0)] + rig.at[Bone.foot(1)] + rig.at[Bone.pelvis] + rig.at[Bone.head]) * .25;
    final x = mid.x - lift.look.x, y = floor - lift.look.y, z = mid.z - lift.look.z;
    final x1 = x * math.cos(yaw) + z * math.sin(yaw), z1 = z * math.cos(yaw) - x * math.sin(yaw);
    final y1 = y * math.cos(pitch) - z1 * math.sin(pitch);
    canvas.save();
    canvas.translate(size.width / 2 + x1 * scale, size.height / 2 - y1 * scale);
    canvas.scale(1, math.max(0.10, math.sin(pitch)));
    final r = scale * 0.85;
    canvas.drawCircle(Offset.zero, r, Paint()..shader = Gradient.radial(Offset.zero, r, [color, color.withValues(alpha: color.a * .45), color.withValues(alpha: 0)], const [0, .45, 1]));
    canvas.restore();
  }

  void paint(Canvas canvas, Size size, Image light, {required double t, required StageColors colors, double? yaw, double? pitch}) {
    final y = yaw ?? lift.yaw;
    rig.solve(lift.pose(rig, t));
    _raster.pose(rig.matrices);
    for (final h in _cables) {
      final a = rig.now(h.from, h.a), b = rig.now(h.to, h.b), d = (b - a).unit;
      final u = d.cross(d.y.abs() > .9 ? V3.right : V3.up).unit, v = d.cross(u);
      final n = u * math.cos(h.angle) + v * math.sin(h.angle), p = V3.lerp(a, b, h.t) + n * h.radius;
      _raster.place(_from + h.index, p.x, p.y, p.z, n.x, n.y, n.z);
    }
    // The plate between us and the lifter turns to glass: it would hide what matters.
    final near = math.sin(y) > 0;
    final body = colors.body;
    Color plate(bool front) => colors.plate.withValues(alpha: front ? 0.16 : 1);
    Color collar(bool front) => colors.steel.withValues(alpha: front ? 0.35 : 1);
    final list = [
      for (var i = 0; i < 22; i++)
        i < Muscle.values.length && _tagMuscle[i] != null
            ? (works.contains(_tagMuscle[i]) ? colors.work : helps.contains(_tagMuscle[i]) ? colors.help : body)
            : body,
      colors.steel,
      plate(!near),
      plate(near),
      colors.pad,
      colors.frame,
      collar(!near),
      collar(near),
      colors.plate,
      colors.steel,
    ];
    final surfaces = [
      for (var i = 0; i < Stuff.count; i++) i < 20 && works.contains(_tagMuscle[i]) ? Surface.ember : _surfaces[i],
    ];
    _shadow(canvas, size, y, pitch ?? lift.pitch, colors.shadow);
    _raster.project(
      yaw: y,
      pitch: pitch ?? lift.pitch,
      scale: size.shortestSide * 0.45 * lift.zoom,
      center: size.center(Offset.zero),
      originX: lift.look.x,
      originY: lift.look.y,
      originZ: lift.look.z,
      colors: list,
      surfaces: surfaces,
      edge: colors.edge,
    );
    _raster.draw(canvas, light);
  }
}

/// The model's muscle numbers (tool/body3d/build_body.py) → the app's muscles.
final List<Muscle?> _tagMuscle = [
  for (final n in const ['biceps', 'triceps', 'forearms', 'quadriceps', 'hamstrings', 'glutes', 'calves', 'adductors', 'abductors', 'abdominals', 'obliques', 'front_delt', 'middle_delt', 'rear_delt', 'upper_chest', 'lower_chest', 'lats', 'upper_back', 'traps', 'lower_back'])
    Muscle.fromKey(n),
];
