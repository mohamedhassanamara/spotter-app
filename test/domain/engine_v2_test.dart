// Engine v2: set-1-driven progression, per-set targets, rep bands, the Repeat fix, the recovery rule, e1RM extension and overshoot,
// per-set weights that are cheap to change, deload, re-anchoring corrections and the unlogged-effort default.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/load_types.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/core/domain/plates.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/coach/domain/deload.dart';
import 'package:spotter/features/coach/domain/energy.dart';
import 'package:spotter/features/coach/domain/suggestion_engine.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';
import 'package:spotter/features/workout/domain/drop_suggestions.dart';
import 'package:spotter/features/recovery/domain/recovery.dart';

final now = DateTime(2026, 11, 2, 9);

ExerciseSessionLog log(List<(double, int, double?)> sets, {int day = 1, int? slotRir, SuggestionKind kind = SuggestionKind.none, bool technique = false}) => ExerciseSessionLog(
      sessionId: day,
      date: DateTime(2026, 10, day),
      suggestionKind: kind,
      techniqueDay: technique,
      sets: [for (final s in sets) LoggedSet(weight: s.$1, reps: s.$2, rpe: s.$3, slotRir: slotRir)],
    );

final stackGrid = const GymEquipment().gridFor(exerciseId: 'pec', type: LoadType.stack);
final pairGrid = const GymEquipment().gridFor(exerciseId: 'press', type: LoadType.plateBothSides);

Suggestion run(
  List<ExerciseSessionLog> h, {
  RepRange range = const RepRange(4, 6),
  List<int> efforts = const [0, 0],
  WeightGrid? grid,
  LoadModel? model,
  ExerciseReadiness readiness = ExerciseReadiness.neutral,
  List<String> fatigued = const [],
  bool recoveryGates = true,
  EnergyContext energy = EnergyContext.none,
  double bodyweight = 0,
  bool deload = false,
  int earlierToday = 0,
  bool rangeMatched = true,
  bool failureAllowed = true,
}) =>
    const SuggestionEngine().suggest(SuggestionInput(
      range: range,
      targetSets: efforts.length,
      targetRir: efforts.first,
      efforts: efforts,
      increment: 2.5,
      equipment: EquipmentKind.machineCable,
      history: h,
      readiness: readiness,
      now: now,
      grid: grid ?? stackGrid,
      model: model,
      fatigued: fatigued,
      recoveryGates: recoveryGates,
      energy: energy,
      bodyweight: bodyweight,
      deload: deload,
      earlierToday: earlierToday,
      rangeMatched: rangeMatched,
      failureAllowed: failureAllowed,
    ));

void main() {
  group('set 1 drives progression', () {
    test('set 1 at the top and later sets within 1 rep of the bottom → the weight goes up', () {
      // 4–6: set 1 reaches 6, set 2 gets 3 (one under the bottom of 4): expected fatigue, not a failure.
      final s = run([log([(50, 6, 10), (50, 3, 10)])]);
      expect(s.kind, SuggestionKind.increase);
      expect(s.weight, 55);
      expect(s.sets, 2);
    });

    test('a later set more than 1 rep under the bottom holds the weight (not failed, not increased)', () {
      final s = run([log([(50, 6, 10), (50, 2, 10)])]);
      expect(s.kind, SuggestionKind.addReps);
      expect(s.weight, 50);
      expect(s.why.join(' '), isNot(contains('try again')));
      expect(s.why.join(' '), contains('set 2'));
    });

    test('failed only when set 1 misses the bottom of the range', () {
      final failed = run([log([(50, 3, 10), (50, 6, 10)])]);
      expect(failed.why.join(' '), contains('set 1 (3 reps) fell below'));
      expect(failed.weight, 50);
      expect(failed.reps, 4);
      final fine = run([log([(50, 5, 10), (50, 1, 10)])]);
      expect(fine.why.join(' '), isNot(contains('fell below')));
    });

    test('a lighter later set you chose is not a regression: progression reads from set 1, the lighter set keeps its weight', () {
      final s = run([log([(60, 5, 10), (50, 6, 10)])]);
      expect(s.weight, 60);
      expect(s.perSet.map((t) => t.weight), [60, 50]);
      expect(s.downNote, isNull);
    });

    test('later sets are judged at their own prescribed effort', () {
      // Set 2 is prescribed with 2 in reserve but was taken to failure: its 4 reps are 2 at the prescribed effort, 2 under the bottom.
      final s = run([log([(50, 6, 10), (50, 4, 10)])], efforts: const [0, 2]);
      expect(s.kind, SuggestionKind.addReps);
    });
  });

  group('a target per set', () {
    test('after an increase set 1 aims for what the e1RM says at the new weight (never the nominal number), later sets show fatigue', () {
      final s = run([log([(50, 6, 10), (50, 3, 10)])]);
      expect(s.weight, 55);
      final t = s.perSet;
      // 50 × 6 at failure → e1RM 60 → 2.7 reps at 55: aim 2, not "4".
      expect(t[0].reps, 2);
      expect(t[0].repsHi, 2);
      expect(s.why.any((w) => w.startsWith('Target: the e1RM says about 2 reps')), isTrue);
      expect(t[1].reps, lessThan(t[0].reps), reason: 'fatigue takes reps away');
      expect(t[1].note, 'fatigue expected');
    });

    test('holding: set 1 beats its reps, later sets get a realistic band from their own last reps', () {
      final s = run([log([(50, 5, 10), (50, 4, 10)])]);
      expect(s.weight, 50);
      expect(s.perSet[0].reps, 6);
      expect(s.perSet[1].reps, 4);
      expect(s.perSet[1].repsHi, 5, reason: '4–5');
      expect(s.perSet.every((t) => t.weight == 50), isTrue);
    });

    test('mixed-effort slots (F/2): each set aims at its own effort from its own history', () {
      // Last time set 2 went to failure for 6 although 2 in reserve is prescribed: at 2 left it is about 4 reps.
      final s = run([log([(50, 5, 10), (50, 6, 10)])], efforts: const [0, 2]);
      expect(s.perSet[0].rir, 0);
      expect(s.perSet[1].rir, 2);
      expect(s.perSet[1].reps, 4);
    });

    test('F/1/1 and 1/2 slots keep one effort per set in the target', () {
      final a = run([log([(50, 5, 10), (50, 5, 9), (50, 5, 9)])], efforts: const [0, 1, 1]);
      expect(a.perSet.map((t) => t.rir), [0, 1, 1]);
      final b = run([log([(50, 5, 9), (50, 5, 8)])], range: const RepRange(6, 8), efforts: const [1, 2]);
      expect(b.perSet.map((t) => t.rir), [1, 2]);
    });

    test('the number of sets is the routine\'s, whatever the history had', () {
      final s = run([log([(50, 5, 10)])], efforts: const [0, 0, 0]);
      expect(s.sets, 3);
      expect(s.perSet.length, 3);
    });
  });

  group('per-set weights, only when cheap', () {
    // 4–6 on a stack: set 1 earns 55; set 2 at 55 would be 2 reps, at 50 it keeps its 4.
    final h = [log([(50, 6, 10), (50, 4, 10)])];

    test('stack / cable: any weight is one pin move away, so set 2 stays at last time\'s weight', () {
      final s = run(h);
      expect(s.perSet.map((t) => t.weight), [55, 50]);
      expect(s.perSet[1].weightNote, 'at 50 kg');
      expect(s.why.any((w) => w.startsWith('Equipment: set 2 stays at 50 kg')), isTrue);
    });

    test('plate machine, only taking a plate off: easy, so set 2 stays at the old weight and the note names the change', () {
      final model = const GymEquipment().modelFor('press', LoadType.plateBothSides);
      final grid = WeightGrid([55, 60, 65, 70]);
      // 60 = 20 + 10 per side, 65 = 20 + 10 + 2.5: going back to 60 only takes the 2.5 off.
      final s = run([log([(60, 6, 10), (60, 4, 10)])], model: model, grid: grid);
      expect(s.perSet.map((t) => t.weight), [65, 60]);
      expect(s.perSet[1].weightNote, 'remove 2.5 each side');
    });

    test('plate machine, awkward change: one weight for every set', () {
      final model = const GymEquipment().modelFor('press', LoadType.plateBothSides);
      final grid = WeightGrid([50, 55, 60, 65]);
      // 55 = 20 + 5 + 2.5 per side, 60 = 20 + 10: going back swaps the 10 for a 5 and a 2.5.
      final s = run([log([(55, 6, 10), (55, 4, 10)])], model: model, grid: grid);
      expect(s.perSet.map((t) => t.weight), [60, 60]);
      expect(s.why.any((w) => w.startsWith('Equipment: set 2 would stay in the range at 55 kg, but going back is awkward')), isTrue);
    });

    test('no per-set weights when set 2 would stay in the range at the new weight anyway', () {
      final s = run([log([(50, 6, 10), (50, 6, 10)])], grid: WeightGrid([50, 52.5]));
      expect(s.perSet.map((t) => t.weight), [52.5, 52.5]);
    });
  });

  group('rep bands for single-number slots', () {
    test('±10 %, rounded: 10 → 9–11, 20 → 18–22, 30 → 27–33', () {
      expect(SuggestionEngine.bandOf(const RepRange(10, 10)), const RepRange(9, 11));
      expect(SuggestionEngine.bandOf(const RepRange(20, 20)), const RepRange(18, 22));
      expect(SuggestionEngine.bandOf(const RepRange(30, 30)), const RepRange(27, 33));
      expect(SuggestionEngine.bandOf(const RepRange(6, 8)), const RepRange(6, 8));
    });

    test('below the band is failed, the top of the band is an increase, inside it holds', () {
      const r = RepRange(20, 20);
      expect(run([log([(40, 17, 10)])], range: r, efforts: const [0]).why.join(' '), contains('fell below'));
      expect(run([log([(40, 18, 10)])], range: r, efforts: const [0]).why.join(' '), isNot(contains('fell below')));
      final fine = WeightGrid([37.5, 40, 42.5, 45]);
      final up = run([log([(40, 22, 10)])], range: r, efforts: const [0], grid: fine);
      expect(up.kind, SuggestionKind.increase);
      expect(up.weight, 42.5);
      final hold = run([log([(40, 20, 10)])], range: r, efforts: const [0]);
      expect(hold.weight, 40);
      expect(hold.reps, 21);
    });

    test('a 1×20 no longer flips between failed and increase on a one-rep difference', () {
      const r = RepRange(20, 20);
      final a = run([log([(40, 19, 10)])], range: r, efforts: const [0]);
      final b = run([log([(40, 21, 10)])], range: r, efforts: const [0]);
      expect(a.weight, 40);
      expect(b.weight, 40);
      expect(a.why.join(' '), isNot(contains('fell below')));
    });

    test('the UI shows the band: "20 (18–22)"', () {
      final s = run([log([(40, 20, 10)])], range: const RepRange(20, 20), efforts: const [0]);
      expect(s.repBand, const RepRange(18, 22));
      expect(s.headline, contains('21 (18–22)'));
      expect(s.perSet.first.band, const RepRange(18, 22));
    });
  });

  // Yellow and Red days with room for a lighter plan: lighter_day_test.dart. Here, the Repeat that stays for the rest.
  group('Repeat on readiness and recovery days', () {
    const yellow = ExerciseReadiness(score: 45, calibrating: false);
    const red = ExerciseReadiness(score: 30, calibrating: false);

    test('Repeat is what I did on each set, never the best reps on every set', () {
      final h = [log([(50, 6, 10), (50, 4, 10), (50, 3, 10)])];
      final s = run(h, efforts: const [0, 0, 0], fatigued: const ['Lats']);
      expect(s.repeat, 'recovery');
      expect(s.perSet.map((t) => t.reps), [6, 4, 3]);
      expect(s.perSet.map((t) => t.weight), [50, 50, 50]);
      expect(s.headline, startsWith('Repeat:'));
    });

    test('a Repeat is never harder than last time on any set', () {
      final h = [log([(50, 6, 10), (50, 4, 10)])];
      final s = run(h, fatigued: const ['Lats']);
      for (var i = 0; i < 2; i++) {
        expect(s.perSet[i].reps, lessThanOrEqualTo(h.single.workingSets[i].reps));
      }
    });

    test('Red with no lighter plan (the next weight down is far, and no failure on this lift): the weight stays, and stopping one rep short is offered', () {
      final s = run([log([(50, 6, 10), (50, 4, 10)])], readiness: red, grid: WeightGrid([30, 50, 70]), failureAllowed: false);
      expect(s.weight, 50);
      expect(s.redOption, contains('stop 1 rep before failure'));
      expect(s.why.any((w) => w.contains('stop 1 rep before failure')), isTrue);
      expect(run([log([(50, 6, 10)])], readiness: yellow).redOption, isNull);
    });

    test('readiness never lowers the work or the sets', () {
      final s = run([log([(50, 4, 10), (50, 4, 10)])], readiness: red, efforts: const [0, 0, 0]);
      expect(s.weight, lessThan(50));
      expect(s.lighterDay!.work, greaterThan(s.lighterDay!.before));
      expect(s.sets, 3);
    });
  });

  group('recovery: direct fatigue on the prime mover, synergists at half weight', () {
    RecoveryState state(Map<Muscle, double> pct) => RecoveryState({
          for (final m in Muscle.values) m: MuscleRecovery(muscle: m, fatigue: 0, pct: pct[m] ?? 100, hoursToReady: 0),
        }, speed: 1);
    const targets = MuscleTargets({Muscle.lats: 1.0, Muscle.biceps: 0.6, Muscle.rearDelt: 0.2});

    test('a fatigued synergist alone does not make the exercise Fatigued', () {
      expect(fatiguedMuscles(state({Muscle.biceps: 20}), targets), isEmpty);
    });

    test('a fatigued prime mover does', () {
      expect(fatiguedMuscles(state({Muscle.lats: 30}), targets), [Muscle.lats]);
    });

    test('a tired prime mover and a very tired synergist together do, and both are named', () {
      expect(fatiguedMuscles(state({Muscle.lats: 62, Muscle.biceps: 10}), targets), [Muscle.biceps]);
    });

    test('muscles that are only minor (weight under 0.5) never count', () {
      expect(fatiguedMuscles(state({Muscle.rearDelt: 0}), targets), isEmpty);
    });

    test('the backtest kept recovery as a gate: Fatigued turns an increase into a Repeat', () {
      expect(SuggestionEngine.recoveryGatesSuggestion, isTrue);
      final h = [log([(50, 6, 10), (50, 6, 10)])];
      final gated = run(h, fatigued: const ['Lats']);
      expect(gated.repeat, 'recovery');
      expect(gated.weight, 50);
    });

    test('information only (above 20 % of a day): a badge and the why text, the suggestion is unchanged', () {
      final h = [log([(50, 6, 10), (50, 6, 10)])];
      final s = run(h, fatigued: const ['Lats'], recoveryGates: false);
      expect(s.repeat, isNull);
      expect(s.weight, 55, reason: 'still the increase');
      expect(s.recoveryInfo, 'lats');
      expect(s.why.any((w) => w.startsWith('Recovery: lats Fatigued (information only')), isTrue);
    });
  });

  group('big jumps: hold + one drop set until the jump is earned', () {
    // 15–20 on a 5 kg stack: 40 → 45 is +12.5 %. 45 × 15 needs an e1RM of 67.5 → 20.6 → 21 reps at 40.
    final grid = WeightGrid([30, 35, 40, 45, 50]);
    const range = RepRange(15, 20);
    ExerciseSessionLog withDrop(double w, int r, double dw, int dr, {int day = 1}) => ExerciseSessionLog(
          sessionId: day,
          date: DateTime(2026, 10, day),
          sets: [LoggedSet(weight: w, reps: r, rpe: 10), LoggedSet(weight: dw, reps: dr, rpe: 10, isDrop: true)],
        );

    test('readiness math: required reps from Epley, effective = set 1 + 0.3 × the drop (70–85 %, to failure)', () {
      expect(SuggestionEngine.requiredReps(current: 35, next: 40, targetMin: 18), 25, reason: '40 × 18 → 64 → 24.9 → 25 at 35');
      expect(SuggestionEngine.requiredReps(current: 40, next: 45, targetMin: 15), 21);
      expect(SuggestionEngine.creditDrop(withDrop(35, 22, 27.5, 10), 35)?.reps, 10, reason: '27.5 is 79 %');
      expect(SuggestionEngine.creditDrop(withDrop(35, 22, 30, 10), 35), isNull, reason: '30 is 86 %: too light a cut to count');
      expect(SuggestionEngine.creditDrop(withDrop(35, 22, 20, 10), 35), isNull, reason: '57 %: too far');
      final easy = ExerciseSessionLog(sessionId: 1, date: DateTime(2026, 10, 1), sets: const [
        LoggedSet(weight: 35, reps: 22, rpe: 10),
        LoggedSet(weight: 27.5, reps: 10, rpe: 8, isDrop: true),
      ]);
      expect(SuggestionEngine.creditDrop(easy, 35), isNull, reason: 'not to failure');
    });

    test('top of the range but not ready: hold, beat set 1, one drop after the LAST working set, the "Ready for" line', () {
      final s = run([log([(40, 20, 10), (40, 18, 10)])], range: range, efforts: const [0, 0], grid: grid);
      expect(s.kind, SuggestionKind.addReps);
      expect(s.perSet.map((t) => t.weight), [40, 40]);
      expect(s.reps, 21, reason: 'beat 20; above the range is allowed up to the cap (26)');
      expect(s.perSet.first.drop, isNull, reason: 'not after every set');
      final d = s.perSet.last.drop!;
      expect(d.weight, 30, reason: '−25 %: 35 (−12.5 %) is outside the 70–85 % credit window');
      expect(d.reps, dropAim(weight: 40, reps: s.perSet.last.reps, dropWeight: 30), reason: 'first time: aim from the e1RM');
      expect(s.jumpReady!.line, 'Ready for 45 kg: 20 / 21 effective reps');
      expect(s.why.any((w) => w.startsWith('Ready: Ready for 45 kg')), isTrue);
      expect(s.why.any((w) => w.startsWith('Drop set: after set 2')), isTrue);
    });

    test('the drop aims to match last time\'s drop at the same weight', () {
      // 19 + 0.3 × 6 = 20.8 < 21: hold; the drop at 30 again aims for last time's 6+.
      final hold = run([withDrop(40, 19, 30, 6)], range: range, efforts: const [0], grid: grid);
      expect(hold.kind, SuggestionKind.addReps);
      expect(hold.jumpReady!.effective, closeTo(20.8, 1e-9));
      expect(hold.jumpReady!.line, 'Ready for 45 kg: 20.8 / 21 effective reps');
      expect(hold.perSet.single.drop!.weight, 30);
      expect(hold.perSet.single.drop!.reps, 6);
      // 20 + 0.3 × 6 = 21.8 ≥ 21: move up.
      expect(run([withDrop(40, 20, 30, 6)], range: range, efforts: const [0], grid: grid).kind, SuggestionKind.increase);
    });

    test('ready: the next session moves up, set 1 aims for the e1RM estimate there (under the range is expected, not Failed)', () {
      final s = run([withDrop(40, 20, 30, 4)], range: range, efforts: const [0], grid: grid);
      expect(s.kind, SuggestionKind.increase);
      expect(s.weight, 45);
      // 40 × 20 → e1RM 66.7 → 14.4 at 45.
      expect(s.reps, 14);
      expect(s.perSet.every((t) => t.drop == null), isTrue, reason: 'no drops after the jump');
      expect(s.jumpReady, isNull);
      expect(s.why.any((w) => w.contains('down to 13 is expected on this first session')), isTrue);
    });

    test('first session at the new weight: down to 2 under the range is expected, not Failed; 3 under is Failed', () {
      for (final got in [14, 13]) {
        final s = run([withDrop(40, 20, 30, 6, day: 1), log([(45, got, 10)], day: 2)], range: range, efforts: const [0], grid: grid);
        expect(s.weight, 45);
        expect(s.reps, got + 1, reason: 'beat last time, not "try again for 15"');
        expect(s.why.any((w) => w.contains('is expected, not Failed')), isTrue, reason: '$got');
        expect(s.perSet.every((t) => t.drop == null), isTrue);
      }
      final failed = run([withDrop(40, 20, 30, 6, day: 1), log([(45, 12, 10)], day: 2)], range: range, efforts: const [0], grid: grid);
      expect(failed.why.any((w) => w.contains('fell below')), isTrue);
    });

    test('cap: when even the cap plus a drop cannot earn it, say so and suggest add-ons; at the cap the jump is taken anyway', () {
      // 8–10 on 15 / 20 / 30: 20 → 30 is +50 %. 30 × 8 needs 27 reps at 20; the cap is 16 (+ a drop's credit ≈ 3).
      final g = WeightGrid([10, 15, 20, 30]);
      final s = run([log([(20, 10, 10)])], range: const RepRange(8, 10), efforts: const [0], grid: g);
      expect(s.weight, 20);
      expect(s.jumpReady!.unreachable, isTrue);
      expect(s.stepAdvice, contains('more than the cap of 16'));
      expect(s.stepAdvice, contains('add-on'));
      final atCap = run([log([(20, 16, 10)])], range: const RepRange(8, 10), efforts: const [0], grid: g);
      expect(atCap.weight, 30);
      expect(atCap.stepAdvice, contains('add-on'));
    });

    test('add-ons make the step smaller, so there is no big jump and no drop', () {
      final fine = const GymEquipment(stack: StackSpec(start: 5, step: 5, addOns: [2.5])).gridFor(exerciseId: 'x', type: LoadType.stack);
      final s = run([log([(40, 10, 10)])], range: const RepRange(8, 10), efforts: const [0], grid: fine);
      expect(s.kind, SuggestionKind.increase);
      expect(s.weight, 42.5);
      expect(s.perSet.every((t) => t.drop == null), isTrue);
    });

    test('safety: no drop where failure is forbidden; a rest-and-repeat note instead (the hold stays)', () {
      final s = run([log([(40, 20, 10)])], range: range, efforts: const [0], grid: grid, failureAllowed: false);
      expect(s.weight, 40);
      expect(s.perSet.every((t) => t.drop == null), isTrue);
      expect(s.dropNote, restAndRepeatNote);
    });

    // Chest Press ×20 (band 18–22). Logger v3 asked for 40 × 20 after 35 × 22, but 35 × 22 at failure supports only 15.5 reps at 40.
    // Now: hold 35 with a drop; 22 + 0.3 × 10 = 25 ≥ 25 needed → 40, aiming for the e1RM's 15.
    for (final (name, g) in [('plate pairs', pairGrid), ('stack', stackGrid)]) {
      test('×20 slot: 35 × 22 → hold 35 + drop; 22 + 0.3 × 10 ≥ 25 → 40 × 15 ($name)', () {
        final hold = run([log([(35, 22, null)], slotRir: 0)], range: const RepRange(20, 20), efforts: const [0], grid: g);
        expect(hold.kind, SuggestionKind.addReps);
        expect(hold.weight, 35);
        expect(hold.reps, 23);
        expect(hold.perSet.single.drop, isNotNull);
        expect(hold.perSet.single.drop!.weight, inInclusiveRange(35 * 0.70, 35 * 0.85));
        expect(hold.jumpReady!.line, 'Ready for 40 kg: 22 / 25 effective reps');
        final ready = run([withDrop(35, 22, 27.5, 10)], range: const RepRange(20, 20), efforts: const [0], grid: g);
        expect(ready.kind, SuggestionKind.increase);
        expect(ready.weight, 40);
        expect(ready.reps, 15, reason: 'the e1RM estimate at 40, not the nominal 20');
      });
    }

    test('realistic targets (property): a new weight never asks for more reps than the base session\'s e1RM supports there', () {
      final grids = [stackGrid, pairGrid, grid, WeightGrid([for (var w = 2.5; w <= 60; w += 2.5) w]), WeightGrid([10, 15, 20, 30])];
      final ranges = [const RepRange(4, 6), const RepRange(6, 8), const RepRange(8, 12), const RepRange(15, 20), const RepRange(20, 20), const RepRange(10, 10)];
      var checked = 0;
      for (final g in grids) {
        for (final r in ranges) {
          for (final w in g.values.where((w) => w >= 10 && w <= 60)) {
            for (final reps in [r.min, r.max, r.max + 2, r.max + 6]) {
              for (final drop in [0, 8]) {
                final h = [
                  ExerciseSessionLog(sessionId: 1, date: DateTime(2026, 10, 1), sets: [
                    LoggedSet(weight: w, reps: reps, rpe: 10),
                    if (drop > 0) LoggedSet(weight: w * 0.8, reps: drop, rpe: 10, isDrop: true),
                  ]),
                ];
                final s = run(h, range: r, efforts: const [0], grid: g);
                if (s.weight <= w + 0.01) continue;
                checked++;
                final e1rm = LoggedSet(weight: w, reps: reps, rpe: 10).e1rm();
                expect(s.reps, lessThanOrEqualTo(SuggestionEngine.repsAt(e1rm, s.weight, 0)), reason: '$w × $reps ($r) → ${s.weight} × ${s.reps}');
                expect(s.perSet.first.repsHi, lessThanOrEqualTo(math.max(SuggestionEngine.repsAt(e1rm, s.weight, 0), s.reps)));
              }
            }
          }
        }
      }
      expect(checked, greaterThan(100));
    });
  });

  group('overshoot fast-track', () {
    final grid = WeightGrid([for (var w = 40.0; w <= 120; w += 2.5) w]);

    test('set 1 beats the top by 3+ reps: the next weight comes from the e1RM, capped, with the reason', () {
      // 4–6, 60 kg for 11 at failure → e1RM 82 → about 70 kg for 4 reps; capped at +15 % (69) → grid.
      final s = run([log([(60, 11, 10), (60, 6, 10)])], grid: grid);
      expect(s.fastTrack, isTrue);
      expect(s.weight, greaterThan(65));
      expect(s.weight, lessThanOrEqualTo(60 * 1.15 + 0.01));
      expect(s.why.any((w) => w.contains('you beat the range by 5 reps')), isTrue);
    });

    test('reaching the top with 2+ more in reserve than prescribed also counts', () {
      final s = run([log([(60, 6, 8), (60, 5, 10)])], grid: grid);
      expect(s.fastTrack, isTrue);
      expect(s.why.any((w) => w.contains('more in reserve than prescribed')), isTrue);
    });

    test('capped at 3 grid steps', () {
      final fine = WeightGrid([60, 61, 62, 63, 64, 65, 66, 67, 68, 69, 70]);
      final s = run([log([(60, 20, 10), (60, 6, 10)])], grid: fine);
      expect(s.weight, 63, reason: '3 steps');
    });

    test('an ordinary top of the range is one step, not a fast-track', () {
      final s = run([log([(60, 6, 10), (60, 5, 10)])], grid: grid);
      expect(s.fastTrack, isFalse);
      expect(s.weight, grid.next(60));
    });

    test('later sets that fell apart stop a fast-track too (set 1 is not enough)', () {
      final s = run([log([(60, 11, 10), (60, 1, 10)])], grid: grid);
      expect(s.fastTrack, isFalse);
      expect(s.weight, 60);
    });
  });

  group('unlogged effort', () {
    test('a set of a program slot logged without effort counts at the slot\'s prescribed effort (failure for an F slot)', () {
      expect(const LoggedSet(weight: 50, reps: 6, slotRir: 0).effectiveRpe, 10);
      expect(const LoggedSet(weight: 50, reps: 6, slotRir: 2).effectiveRpe, 8);
      expect(const LoggedSet(weight: 50, reps: 6).effectiveRpe, 9, reason: 'outside a program slot: RPE 9');
      expect(const LoggedSet(weight: 50, reps: 6, slotRir: 0, rpe: 8.5).effectiveRpe, 8.5);
    });

    test('so an F slot logged without effort at the top of the range is an increase (it used to hold at RPE 9)', () {
      final s = run([log([(50, 6, null), (50, 5, null)], slotRir: 0)]);
      expect(s.kind, SuggestionKind.increase);
    });

    test('and e1RM uses it: 50 × 6 at failure, not at RPE 9', () {
      expect(const LoggedSet(weight: 50, reps: 6, slotRir: 0).e1rm(), closeTo(60, 1e-9));
      expect(const LoggedSet(weight: 50, reps: 6).e1rm(), closeTo(60 + 50 / 30, 1e-9));
    });
  });

  group('re-anchoring corrections', () {
    // A slot with no sets of its own is re-derived from the best e1RM of the last sessions.
    final other = [log([(50, 10, 10)])]; // e1RM 66.7

    test('a slot under 15 reps is not corrected', () {
      final s = run(other, range: const RepRange(4, 6), efforts: const [0], rangeMatched: false);
      expect(s.reanchored, isTrue);
      expect(s.weight, 55, reason: '66.7 / (1 + 4/30)');
    });

    test('15+ reps: a 0.9 factor on the e1RM weight', () {
      final s = run(other, range: const RepRange(20, 20), efforts: const [0], rangeMatched: false);
      // 66.7 / (1 + 20/30) = 40 → × 0.9 = 36 → snapped down on the grid
      expect(s.weight, 35);
      expect(s.why.any((w) => w.contains('high-rep slot')), isTrue);
    });

    test('and another −10 % when the same exercise was done earlier in the workout', () {
      final s = run(other, range: const RepRange(20, 20), efforts: const [0], rangeMatched: false, earlierToday: 1);
      // 40 × 0.9 × 0.9 = 32.4 → 30
      expect(s.weight, 30);
      expect(s.why.any((w) => w.contains('already done earlier in the workout')), isTrue);
    });

    test('the earlier-set correction only applies to the high-rep slots', () {
      final s = run(other, range: const RepRange(4, 6), efforts: const [0], rangeMatched: false, earlierToday: 1);
      expect(s.weight, 55);
    });
  });

  group('deload', () {
    test('an accepted deload week: about 87.5 % on my grid, 3 reps before failure, not a base for progression', () {
      final s = run([log([(80, 6, 10), (80, 5, 10)])], deload: true);
      expect(s.kind, SuggestionKind.plateauDeload);
      expect(s.perSet.every((t) => t.weight == 70), isTrue, reason: '87.5 % of 80 = 70, on the stack');
      expect(s.perSet.every((t) => t.rir == 3), isTrue);
      expect(s.techniqueDay, isTrue);
      expect(s.downNote, contains('deload week you accepted'));
      expect(s.headline, startsWith('Deload:'));
    });

    test('a deload session is skipped as a progression base', () {
      final base = log([(80, 6, 10), (80, 6, 10)], day: 1);
      final deload = log([(70, 8, 7), (70, 8, 7)], day: 8, technique: true);
      final s = run([base, deload]);
      expect(s.kind, SuggestionKind.increase);
      expect(s.weight, 85);
    });

    test('3+ exercises that stall or regress in the same week suggest a deload', () {
      final h = _history({
        'a': [(8, 60.0, 6), (12, 60.0, 6)],
        'b': [(8, 40.0, 8), (12, 40.0, 7)],
        'c': [(8, 100.0, 5), (12, 100.0, 5)],
        'd': [(8, 20.0, 10), (12, 22.5, 8)],
      });
      final advice = DeloadAdvisor.advise(history: h, now: DateTime(2026, 10, 14));
      expect(advice, isNotNull);
      expect(advice!.stalled.length, 3);
      expect(advice.reason, contains('3 exercises stalled'));
    });

    test('two stalls are not enough, and old stalls do not count', () {
      final two = _history({
        'a': [(8, 60.0, 6), (12, 60.0, 6)],
        'b': [(8, 40.0, 8), (12, 40.0, 7)],
        'd': [(8, 20.0, 10), (12, 22.5, 8)],
      });
      expect(DeloadAdvisor.advise(history: two, now: DateTime(2026, 10, 14)), isNull);
      final three = _history({
        'a': [(1, 60.0, 6), (2, 60.0, 6)],
        'b': [(1, 40.0, 8), (2, 40.0, 7)],
        'c': [(1, 100.0, 5), (2, 100.0, 5)],
      });
      expect(DeloadAdvisor.advise(history: three, now: DateTime(2026, 10, 20)), isNull, reason: 'those stalls are older than a week');
    });

    test('Red readiness three days in a row suggests one, two does not; a dismissal keeps it quiet', () {
      const r = ReadinessBand.red, g = ReadinessBand.green;
      final empty = _history({});
      expect(DeloadAdvisor.advise(history: empty, now: now, redStreakBands: const [g, r, r, r])?.redStreak, isTrue);
      expect(DeloadAdvisor.advise(history: empty, now: now, redStreakBands: const [r, g, r, r]), isNull);
      expect(DeloadAdvisor.advise(history: empty, now: now, redStreakBands: const [r, r, null]), isNull);
      expect(DeloadAdvisor.advise(history: empty, now: now, redStreakBands: const [r, r, r], quietUntil: now.add(const Duration(days: 3))), isNull);
    });
  });

  group('deficit', () {
    test('in a detected deficit the lighter option comes after 2 sessions below the range, not 3', () {
      final bad = [log([(80, 3, 10), (80, 3, 10)], day: 1), log([(80, 3, 10), (80, 3, 10)], day: 2)];
      expect(run(bad, range: const RepRange(6, 8), efforts: const [0, 0]).lighterOption, isNull);
      final s = run(bad, range: const RepRange(6, 8), efforts: const [0, 0], energy: const EnergyContext(avg7: 100, slopePerWeek: -0.5));
      expect(s.lighterOption, isNotNull);
      expect(s.lighterOption!, lessThan(80));
      expect(s.weight, 80, reason: 'never applied');
    });
  });

  group('invariants', () {
    test('the number of sets never changes, whatever the coaching inputs', () {
      for (final r in [ExerciseReadiness.neutral, const ExerciseReadiness(score: 30, calibrating: false)]) {
        for (final f in [const <String>[], const ['Lats']]) {
          for (final d in [false, true]) {
            for (final n in [1, 2, 3, 4]) {
              final s = run([log([(50, 6, 10), (50, 5, 10)])], efforts: List.filled(n, 0), readiness: r, fatigued: f, deload: d);
              expect(s.sets, n);
              expect(s.perSet.length, n);
            }
          }
        }
      }
    });

    test('recovery and nutrition never lower the weight; readiness may, but never the work, and it says so', () {
      final h = [log([(50, 6, 10), (50, 5, 10)])];
      for (final r in [ExerciseReadiness.neutral, const ExerciseReadiness(score: 45, calibrating: false), const ExerciseReadiness(score: 20, calibrating: false)]) {
        for (final f in [const <String>[], const ['Lats']]) {
          final s = run(h, readiness: r, fatigued: f, energy: const EnergyContext(avg7: 100, slopePerWeek: -0.5));
          if (s.lighterDay == null) {
            expect(s.perSet.every((t) => t.weight >= 50), isTrue);
            expect(s.downNote, isNull);
          } else {
            expect(r.score, lessThan(55));
            expect(s.lighterDay!.work, greaterThanOrEqualTo(s.lighterDay!.before));
            expect(s.downNote, contains('${s.band.label} day'));
          }
        }
      }
    });

    test('only weights that exist are suggested, for every set', () {
      final grid = WeightGrid([10, 20, 30, 40, 50, 60]);
      final s = run([log([(50, 6, 10), (50, 5, 10)])], grid: grid);
      for (final t in s.perSet) {
        expect(grid.contains(t.weight), isTrue);
      }
    });
  });
}

/// History for several exercises: id → [(day of October, weight, reps)] of one set each (taken to failure).
TrainingHistory _history(Map<String, List<(int, double, int)>> byEx) {
  var id = 0;
  final sessions = <HistSession>[];
  for (final e in byEx.entries) {
    for (final (day, w, reps) in e.value) {
      id++;
      sessions.add(HistSession(
        id: id,
        name: 'Day',
        routineId: null,
        startedAt: DateTime(2026, 10, day, 9),
        endedAt: DateTime(2026, 10, day, 10),
        notes: '',
        readinessScore: null,
        readinessBand: null,
        xpEarned: 0,
        exercises: [
          HistExercise(
            id: id,
            exerciseId: e.key,
            name: 'Exercise ${e.key}',
            targets: MuscleTargets.empty,
            equipment: EquipmentKind.machineCable,
            range: const RepRange(4, 6),
            targetSets: 1,
            suggestionKind: SuggestionKind.none,
            suggestedWeight: null,
            suggestedReps: null,
            notes: '',
            sets: [HistSet(id: id, set: LoggedSet(weight: w, reps: reps, rpe: 10), completedAt: null)],
          ),
        ],
      ));
    }
  }
  return TrainingHistory(sessions);
}
