import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/ranks/domain/weight_rank_change.dart';

RankSummary summaryAt(double bw) {
  final s = StrengthStandard(
    id: 'bench',
    name: 'Bench',
    kind: StandardKind.free,
    exerciseIds: ['bench'],
    anchors: [0.5, 0.75, 1.0, 1.4, 1.6],
    scaling: BodyweightScaling.allometric,
  );
  final e = scoringE1rm(load: 100, reps: 5, rpe: 8);
  final r = ExerciseRank(
    exerciseId: 'bench',
    name: 'Bench',
    standard: s,
    score: s.scoreForRatio(s.ratioFor(e, bw)),
    bestE1rm: e,
    bodyweight: bw,
    weight: 100,
    reps: 5,
    rpe: 8,
    date: DateTime(2026, 12, 1),
    targets: const MuscleTargets({Muscle.triceps: 1.0}),
    nextThresholdKg: null,
  );
  return const RankSummary(exercises: [], muscles: {}, regions: {}, overall: null, unrankedHints: {}).copyWithExercises([r]);
}

extension on RankSummary {
  RankSummary copyWithExercises(List<ExerciseRank> ex) =>
      RankSummary(exercises: ex, muscles: muscles, regions: regions, overall: overall, unrankedHints: unrankedHints).atBodyweight(ex.first.bodyweight);
}

void main() {
  group('detectWeightChange', () {
    test('the first reading is only the baseline', () {
      expect(detectWeightChange(prev: null, next: (id: 1, kg: 80)), isNull);
    });

    test('same entry, or a new entry at the same weight, is not a change', () {
      expect(detectWeightChange(prev: (id: 1, kg: 80), next: (id: 1, kg: 80)), isNull);
      expect(detectWeightChange(prev: (id: 1, kg: 80), next: (id: 2, kg: 80.02)), isNull);
    });

    test('a new latest weigh-in that moved is a change', () {
      expect(detectWeightChange(prev: (id: 1, kg: 80), next: (id: 2, kg: 78.5)), (fromKg: 80.0, toKg: 78.5));
    });
  });

  group('weightRankChange', () {
    test('losing weight raises the global rank of a loaded lift', () {
      final c = weightRankChange(summaryAt(80), fromKg: 80, toKg: 76);
      expect(c.before, isNotNull);
      expect(c.after!.value, greaterThan(c.before!.value));
      expect(c.deltaRr, greaterThan(0));
      expect(c.deltaKg, -4);
    });

    test('gaining weight lowers it', () {
      final c = weightRankChange(summaryAt(80), fromKg: 80, toKg: 84);
      expect(c.deltaRr, lessThan(0));
    });

    test('no lifts: no global rank either side', () {
      final c = weightRankChange(RankSummary.empty, fromKg: 80, toKg: 76);
      expect(c.before, isNull);
      expect(c.after, isNull);
      expect(c.deltaRr, 0);
    });
  });
}
