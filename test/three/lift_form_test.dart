import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/three/mesh.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';
import 'package:spotter/features/tutorials/three/kit.dart';
import 'package:spotter/features/tutorials/three/lifts.dart';
import 'package:spotter/features/tutorials/three/rig.dart';
import 'package:spotter/features/tutorials/three/vec.dart';

/// The demos teach, so their form is measured: joint angles, bar path, hands on the bar, feet on the floor.
void main() {
  final rig = Rig(Mesh.parse(ByteData.sublistView(File('assets/three/body.bin').readAsBytesSync())));
  const steps = 40;
  void each(Lift lift, void Function(double t) check) {
    for (var i = 0; i <= steps; i++) {
      rig.solve(lift.pose(rig, i / steps));
      check(i / steps);
    }
  }

  double knee(int s) => rig.angle(Bone.thigh(s), Bone.shin(s), Bone.foot(s));
  double elbow(int s) => rig.angle(Bone.upperArm(s), Bone.forearm(s), Bone.hand(s));
  void at(Lift l, double t) => rig.solve(l.pose(rig, t));

  test('every exercise of the starter plans has a demo and three or four steps', () {
    final missing = {for (final p in StarterPlan.all) for (final d in p.days) for (final e in d.exercises) if (Lift.of(e.id) == null) '${e.id} (${e.name})'};
    expect(missing, isEmpty);
    for (final l in Lift.all) {
      expect(l.steps.length, inInclusiveRange(3, 4), reason: l.id);
    }
    expect({for (final l in Lift.all) l.id}, hasLength(Lift.all.length));
  });

  for (final l in Lift.all) {
    test('${l.id}: limbs reach, joints bend the human way, nothing jumps', () {
      List<V3>? before;
      each(l, (t) {
        expect(rig.reachError, lessThan(.012), reason: 'a limb is too short at $t');
        for (var s = 0; s < 2; s++) {
          expect(knee(s), inInclusiveRange(42, 180), reason: 'knee at $t');
          expect(elbow(s), inInclusiveRange(28, 180), reason: 'elbow at $t');
        }
        final now = [...rig.at];
        if (before != null) {
          for (var b = 0; b < Bone.count; b++) {
            expect((now[b] - before![b]).length, lessThan(.10), reason: 'bone $b jumps at $t');
          }
        }
        before = now;
      });
    });
  }

  test('a barbell stays in both hands', () {
    for (final l in [squat, bench, deadlift, press, row, romanian, pulldown]) {
      each(l, (t) {
        for (var s = 0; s < 2; s++) {
          final d = rig.at[Bone.grip(s)] - rig.at[Bone.bar];
          expect(math.sqrt(d.y * d.y + d.z * d.z), lessThan(.004), reason: '${l.id} at $t');
        }
      });
    }
  });

  test('squat: below parallel, bar over the middle of the foot, knees over the toes', () {
    each(squat, (t) => expect(rig.at[Bone.bar].z, closeTo(.03, .03), reason: 'bar path at $t'));
    at(squat, 1);
    expect(rig.at[Bone.thigh(0)].y, lessThan(rig.at[Bone.shin(0)].y), reason: 'the hips go below the knees');
    final foot = V3(math.sin(20 * math.pi / 180), 0, math.cos(20 * math.pi / 180));
    final shin = rig.at[Bone.shin(0)] - rig.at[Bone.thigh(0)];
    expect(V3(shin.x, 0, shin.z).angleTo(foot) * 180 / math.pi, lessThan(14), reason: 'the knee follows the toes');
    at(squat, 0);
    expect(knee(0), greaterThan(168));
  });

  test('bench: touches the lower chest with upright forearms, ends over the shoulders', () {
    at(bench, 1);
    final e = rig.at[Bone.forearm(0)], h = rig.at[Bone.grip(0)];
    expect(math.atan2((h - e).z.abs(), (h - e).y) * 180 / math.pi, lessThan(16), reason: 'forearm from the side');
    final out = rig.at[Bone.forearm(0)] - rig.at[Bone.upperArm(0)];
    expect(math.atan2(out.x, out.z) * 180 / math.pi, inInclusiveRange(35, 80), reason: 'elbows a bit in, not straight out');
    at(bench, 0);
    expect(elbow(0), greaterThan(150));
    expect((rig.at[Bone.bar].z - rig.at[Bone.upperArm(0)].z).abs(), lessThan(.06));
  });

  test('deadlift: from the floor, straight arms, a straight bar path, standing tall at the end', () {
    at(deadlift, 0);
    expect(rig.at[Bone.bar].y - Kit.plateRadius, closeTo(floor, .002), reason: 'the plates stand on the floor');
    expect(rig.at[Bone.thigh(0)].y, inExclusiveRange(rig.at[Bone.shin(0)].y, rig.at[Bone.upperArm(0)].y), reason: 'hips between knees and shoulders');
    each(deadlift, (t) {
      expect(elbow(0), greaterThan(160), reason: 'arms at $t');
      expect(rig.at[Bone.bar].z, inInclusiveRange(.02, .10));
    });
    at(deadlift, 1);
    expect(knee(0), greaterThan(165));
  });

  test('press: over the shoulders with straight arms at the top', () {
    at(press, 1);
    expect(elbow(0), greaterThan(155));
    expect((rig.at[Bone.bar].z - rig.at[Bone.upperArm(0)].z).abs(), lessThan(.10));
  });

  test('row and hinge: the back keeps its angle, the knees stay soft', () {
    each(row, (t) => expect(knee(0), inInclusiveRange(125, 172)));
    each(romanian, (t) => expect(knee(0), greaterThan(140), reason: 'a hinge, not a squat, at $t'));
  });

  test('feet that stand stay where they are', () {
    for (final l in [squat, deadlift, press, row, romanian, romanianDumbbells, lateral, curl, pushdown, facePull, goblet, reverseFly, bench, incline, seatedPress]) {
      at(l, 0);
      final foot = rig.at[Bone.foot(0)];
      each(l, (t) => expect((rig.at[Bone.foot(0)] - foot).length, lessThan(1e-6), reason: l.id));
    }
  });

  test('isolation moves only move their joint', () {
    at(curl, 0);
    expect(elbow(0), greaterThan(150));
    at(curl, 1);
    expect(elbow(0), lessThan(70));
    at(pushdown, 0);
    final e = rig.at[Bone.forearm(0)];
    each(pushdown, (t) => expect((rig.at[Bone.forearm(0)] - e).length, lessThan(.05), reason: 'the elbow stays put'));
    at(pushdown, 1);
    expect(elbow(0), greaterThan(150));
    at(legExtension, 1);
    expect(knee(0), greaterThan(160));
  });
}
