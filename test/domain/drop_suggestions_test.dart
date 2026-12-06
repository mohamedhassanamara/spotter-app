// Logger v3: suggested drop sets. The missed-minimum drop (weight window, easy change, e1RM aim), the safety exception, and drops
// never counting for e1RM, ranks or PRs.
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/plates.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/workout/domain/drop_suggestions.dart';

import 'engine_v2_test.dart' show pairGrid, stackGrid;

void main() {
  final pairs = LoadModel(plate: const PlateSpec(twoSided: true), inventory: PlateInventory.defaults);

  group('missed-minimum drop', () {
    test('aim from the e1RM: 50 × 3 at failure → 11 fresh at 40, minus the 3 done → aim 8+', () {
      expect(dropAim(weight: 50, reps: 3, dropWeight: 40), 8);
      expect(dropAim(weight: 50, reps: 1, dropWeight: 49), 2, reason: 'never under 2');
    });

    test('only after a set below the bottom of the range', () {
      expect(missedRangeDrop(weight: 100, reps: 8, rangeMin: 8, grid: stackGrid), isNull);
      expect(missedRangeDrop(weight: 100, reps: 0, rangeMin: 8, grid: stackGrid), isNull);
      expect(missedRangeDrop(weight: 100, reps: 5, rangeMin: 8, grid: stackGrid), isNotNull);
    });

    test('20–25 % lighter; the lighter cut (20 %) first on a stack', () {
      final d = missedRangeDrop(weight: 100, reps: 5, rangeMin: 8, grid: stackGrid)!;
      expect(d.weight, 80);
      expect(d.aim, 8);
    });

    test('plates: an easy change inside the window wins (100 → 80 = remove 10 each side)', () {
      final d = missedRangeDrop(weight: 100, reps: 5, rangeMin: 8, grid: pairGrid, model: pairs)!;
      expect(d.weight, 80);
      final move = pairs.move(pairs.move(null, 100)!.to, 80)!;
      expect(move.easy, isTrue);
      expect(move.text, 'remove 10 each side');
    });

    test('plates: an easy change just outside the window beats a swap inside it; a far one does not', () {
      // 35 (15 + 2.5 / side): 30 is −14 %, but only takes off the 2.5s; nothing on the 5 kg grid lands inside 20–25 %.
      expect(missedRangeDrop(weight: 35, reps: 15, rangeMin: 18, grid: pairGrid, model: pairs)!.weight, 30);
      // 60 (20 + 10 / side): 40 is easy but −33 %, too far; 45 is inside the window.
      expect(missedRangeDrop(weight: 60, reps: 5, rangeMin: 8, grid: pairGrid, model: pairs)!.weight, 45);
      // 90: 80 (remove 5) is easy but only −11 %: 70 instead.
      expect(missedRangeDrop(weight: 90, reps: 5, rangeMin: 6, grid: pairGrid, model: pairs)!.weight, 70);
    });

    test('the plates actually on the machine decide what is easy (built up through the warm-ups, not the simplest loadout)', () {
      // 65 kg built up as 15 + 5 + 5 + 5 + 2.5 per side: 50 (−23 %) only takes off a 5 and the 2.5. From the simplest 65
      // (20 + 10 + 2.5) it would need a swap, and the choice would fall to 45 (−31 %).
      final built = Loadout({15.0: 1, 5.0: 3, 2.5: 1});
      expect(missedRangeDrop(weight: 65, reps: 2, rangeMin: 4, grid: pairGrid, model: pairs, loaded: built)!.weight, 50);
      expect(missedRangeDrop(weight: 65, reps: 2, rangeMin: 4, grid: pairGrid, model: pairs)!.weight, 45);
    });

    test('bodyweight-loaded lifts aim from the full load', () {
      final plain = missedRangeDrop(weight: 20, reps: 4, rangeMin: 6, grid: stackGrid)!;
      final bw = missedRangeDrop(weight: 20, reps: 4, rangeMin: 6, grid: stackGrid, bodyweight: 80)!;
      expect(bw.weight, plain.weight);
      expect(bw.aim, lessThan(plain.aim), reason: 'the drop takes off a smaller share of the real load');
    });
  });

  group('safety: never to failure on these lifts', () {
    test('Hack / Pendulum squat and Smith bench: no drop; everything else may', () {
      for (final n in ['Hack Squat', 'Sled Hack Squat', 'Pendulum Squat', 'Smith Machine Bench Press', 'Smith Bench Press']) {
        expect(failureAllowed(exerciseName: n), isFalse, reason: n);
      }
      for (final n in ['Leg Press', 'Machine Chest Press', 'Smith Machine Squat', 'Barbell Bench Press']) {
        expect(failureAllowed(exerciseName: n), isTrue, reason: n);
      }
      expect(failureAllowed(exerciseName: 'Leg Press', slotAllowsFailure: false), isFalse, reason: 'the program slot says no');
      expect(restAndRepeatNote, contains('Rest 2–3 min and repeat'));
    });
  });

  group('drops count for volume only', () {
    const drop = LoggedSet(weight: 90, reps: 12, rpe: 10, isDrop: true);
    const working = LoggedSet(weight: 100, reps: 5, rpe: 10);

    test('never valid for records (e1RM, ranks, PRs all read isValidForRecords)', () {
      expect(drop.isValidForRecords, isFalse);
      expect(working.isValidForRecords, isTrue);
      expect(drop.e1rm(), greaterThan(working.e1rm()), reason: 'the drop would have raised the e1RM if it counted');
    });

    test('not a working set for progression, but in the volume', () {
      final log = ExerciseSessionLog(sessionId: 1, date: DateTime(2026, 12, 1), sets: const [working, drop]);
      expect(log.workingSets, [working]);
      expect(log.volume, 100 * 5 + 90 * 12);
    });
  });
}
