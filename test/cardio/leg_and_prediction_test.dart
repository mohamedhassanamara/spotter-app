import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/cardio/domain/leg_days.dart';
import 'package:spotter/features/cardio/domain/lift_prediction.dart';

const _squat = MuscleTargets({Muscle.quadriceps: 1.0, Muscle.glutes: 0.7, Muscle.hamstrings: 0.3, Muscle.adductors: 0.2, Muscle.lowerBack: 0.2});
const _legExt = MuscleTargets({Muscle.quadriceps: 1.0});
const _rdl = MuscleTargets({Muscle.hamstrings: 1.0, Muscle.glutes: 0.6, Muscle.lowerBack: 0.5});
const _bench = MuscleTargets({Muscle.lowerChest: 1.0, Muscle.triceps: 0.4});

final _push = const RotationRoutine(id: 1, name: 'Push', isLeg: false);
final _pull = const RotationRoutine(id: 2, name: 'Pull', isLeg: false);
final _lower = const RotationRoutine(id: 3, name: 'Lower', isLeg: true, legSets: 13);
final _upper = const RotationRoutine(id: 4, name: 'Upper', isLeg: false);
final _arms = const RotationRoutine(id: 5, name: 'Arms', isLeg: false);
final _rotation = [_push, _pull, _lower, _upper, _arms];

DateTime _d(int y, int m, int d) => DateTime(y, m, d);

/// Mon 2026-10-05 … a user who lifts Mon / Tue / Thu / Fri through the 5-routine rotation.
List<PastLift> _pattern({required DateTime until, List<int> weekdays = const [1, 2, 4, 5], int weeks = 7}) {
  final out = <PastLift>[];
  var ri = 0;
  final start = until.subtract(Duration(days: weeks * 7));
  for (var d = start; !d.isAfter(until); d = d.add(const Duration(days: 1))) {
    if (weekdays.contains(d.weekday)) {
      out.add(PastLift(date: d, routineId: _rotation[ri % 5].id));
      ri++;
    }
  }
  return out;
}

void main() {
  group('leg-day detection by weighted leg sets', () {
    test('each working set adds the exercise\'s leg contribution weights', () {
      expect(weightedLegSets([const LegSetInput(exerciseId: 'sq', sets: 4, targets: _squat)]), closeTo(4 * 2.2, 1e-9));
      expect(weightedLegSets([const LegSetInput(exerciseId: 'le', sets: 3, targets: _legExt)]), 3);
      expect(weightedLegSets([const LegSetInput(exerciseId: 'bp', sets: 5, targets: _bench)]), 0);
    });
    test('threshold 8: lower body is a leg day, push is not; the threshold is editable', () {
      final lower = weightedLegSets([
        const LegSetInput(exerciseId: 'sq', sets: 3, targets: _squat),
        const LegSetInput(exerciseId: 'rdl', sets: 3, targets: _rdl),
        const LegSetInput(exerciseId: 'le', sets: 3, targets: _legExt),
      ]);
      expect(lower, closeTo(3 * 2.2 + 3 * 1.6 + 3, 1e-9));
      expect(isLegDay(lower), isTrue);
      expect(isLegDay(0), isFalse);
      expect(isLegDay(7.9), isFalse);
      expect(isLegDay(8), isTrue);
      expect(isLegDay(lower, threshold: 20), isFalse);
    });
    test('abductors, adductors and calves count; back and arms do not', () {
      const t = MuscleTargets({Muscle.calves: 1, Muscle.abductors: 0.5, Muscle.adductors: 0.5, Muscle.lowerBack: 1, Muscle.biceps: 1});
      expect(weightedLegSets([const LegSetInput(exerciseId: 'x', sets: 1, targets: t)]), 2);
    });
    test('label', () {
      expect(legDayLabel('Lower', 13), 'Lower: 13 leg sets ≥ 8');
      expect(legDayLabel('Push', 0), 'Push: 0 leg sets < 8');
      expect(legDayLabel('Mixed', 7.5, threshold: 8), 'Mixed: 7.5 leg sets < 8');
    });
  });

  group('lifting prediction', () {
    // Fri 2026-11-06 was the last session of the Mon/Tue/Thu/Fri rotation.
    final fri = _d(2026, 11, 6);

    test('rotation continues after the last completed routine', () {
      final h = [PastLift(date: _d(2026, 11, 2), routineId: 1), PastLift(date: _d(2026, 11, 3), routineId: 2)];
      expect(nextRotationIndex(_rotation, h), 2);
      expect(nextRotationIndex(_rotation, [PastLift(date: fri, routineId: 5)]), 0, reason: 'wraps around');
      expect(nextRotationIndex(_rotation, const []), 0);
      expect(nextRotationIndex(_rotation, [PastLift(date: fri, routineId: null)]), 0, reason: 'unknown routines are ignored');
    });

    test('habits: frequency and rest pattern from the last 6 weeks', () {
      final h = estimateHabits(_pattern(until: fri), fri);
      expect(h.perWeek, closeTo(4, 0.7));
      expect(h.typicalGap, 2);
      expect(h.weekdayFrequency[1]!, greaterThan(0.7));
      expect(h.weekdayFrequency[3]!, 0);
    });

    test('a regular Mon/Tue/Thu/Fri lifter: the next days follow the habit and the rotation', () {
      final hist = _pattern(until: fri);
      final p = predictLifting(rotation: _rotation, history: hist, today: _d(2026, 11, 7));
      expect([for (final x in p) x.date.weekday].take(4), [1, 2, 4, 5]);
      final next = nextRotationIndex(_rotation, hist);
      expect(p.first.routine.id, _rotation[next].id);
      expect(p.first.date, _d(2026, 11, 9));
      expect(p[1].routine.id, _rotation[(next + 1) % 5].id);
    });

    test('a skipped day: the prediction moves to the best day from today on', () {
      // Lifts Mon / Wed / Fri; it is Thursday and Wednesday was skipped.
      final thu = _d(2026, 11, 5);
      final hist = _pattern(until: _d(2026, 11, 2), weekdays: [1, 3, 5]);
      final p = predictLifting(rotation: _rotation, history: hist, today: thu);
      expect(p.first.date.isBefore(thu), isFalse);
      expect(p.first.date.weekday, 5, reason: 'Friday is the habit day');
    });

    test('lifted today: not predicted again today', () {
      final hist = _pattern(until: fri);
      final p = predictLifting(rotation: _rotation, history: hist, today: fri);
      expect(p.any((x) => x.date == fri), isFalse);
      expect(p.first.date.isAfter(fri), isTrue);
    });

    test('no history: every other day from today, starting with the first routine', () {
      final p = predictLifting(rotation: _rotation, history: const [], today: fri);
      expect(p.first.routine.id, 1);
      expect(p.first.date, fri);
      expect(p[1].date.difference(p[0].date).inDays, 2);
    });

    test('no routines: nothing to predict', () {
      expect(predictLifting(rotation: const [], history: const [], today: fri), isEmpty);
    });

    test('predictions never repeat a day and stay inside the horizon', () {
      final p = predictLifting(rotation: _rotation, history: _pattern(until: fri), today: fri);
      expect({for (final x in p) x.date}.length, p.length);
      expect(p.every((x) => x.date.difference(fri).inDays <= PredictionConfig.horizonDays), isTrue);
    });

    test('leg day shows up in the week ahead: Lower is the third routine', () {
      final hist = _pattern(until: fri);
      final p = predictLifting(rotation: _rotation, history: hist, today: fri.add(const Duration(days: 1)));
      expect(p.where((x) => x.routine.isLeg), isNotEmpty);
    });

    test('backtest on a regular lifter predicts nearly every leg day', () {
      final today = _d(2026, 11, 9);
      final hist = _pattern(until: today.subtract(const Duration(days: 1)), weeks: 10);
      final b = backtest(rotation: _rotation, history: hist, today: today);
      expect(b.length, 21);
      final correct = b.where((x) => x.legCorrect).length;
      expect(correct / b.length, greaterThanOrEqualTo(0.9));
    });

    test('after an unexpected change the rotation re-predicts from the last completed routine', () {
      // The user did Lower early (instead of Pull's day): the next routine is Upper.
      final hist = [..._pattern(until: _d(2026, 11, 3)), PastLift(date: _d(2026, 11, 4), routineId: 3)];
      final p = predictLifting(rotation: _rotation, history: hist, today: _d(2026, 11, 5));
      expect(p.first.routine.id, 4);
    });
  });
}
