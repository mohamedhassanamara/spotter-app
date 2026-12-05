// Engine v2: set-1-driven progression, per-set targets, rep bands, the Repeat fix, the recovery rule, e1RM extension and overshoot,
// per-set weights that are cheap to change, deload, re-anchoring corrections and the unlogged-effort default.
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
    test('after an increase set 1 aims for the bottom of the range up to what the e1RM says, later sets show fatigue', () {
      final s = run([log([(50, 6, 10), (50, 3, 10)])]);
      expect(s.weight, 55);
      final t = s.perSet;
      expect(t[0].reps, 4);
      expect(t[0].repsHi, greaterThanOrEqualTo(4));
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

  group('Repeat on readiness and recovery days', () {
    const yellow = ExerciseReadiness(score: 45, calibrating: false);
    const red = ExerciseReadiness(score: 30, calibrating: false);

    test('Repeat is what I did on each set, never the best reps on every set', () {
      final h = [log([(50, 6, 10), (50, 4, 10), (50, 3, 10)])];
      final s = run(h, efforts: const [0, 0, 0], readiness: yellow);
      expect(s.repeat, 'readiness');
      expect(s.perSet.map((t) => t.reps), [6, 4, 3]);
      expect(s.perSet.map((t) => t.weight), [50, 50, 50]);
      expect(s.headline, startsWith('Repeat:'));
    });

    test('a Repeat is never harder than last time on any set', () {
      final h = [log([(50, 6, 10), (50, 4, 10)])];
      for (final r in [yellow, red]) {
        final s = run(h, readiness: r);
        for (var i = 0; i < 2; i++) {
          expect(s.perSet[i].reps, lessThanOrEqualTo(h.single.workingSets[i].reps));
        }
      }
    });

    test('Red: the weight stays, and stopping one rep short is offered', () {
      final s = run([log([(50, 6, 10), (50, 4, 10)])], readiness: red);
      expect(s.weight, 50);
      expect(s.redOption, contains('stop 1 rep before failure'));
      expect(s.why.any((w) => w.contains('stop 1 rep before failure')), isTrue);
      expect(run([log([(50, 6, 10)])], readiness: yellow).redOption, isNull);
    });

    test('readiness never lowers the weight or the sets', () {
      final s = run([log([(50, 4, 10), (50, 4, 10)])], readiness: red, efforts: const [0, 0, 0]);
      expect(s.weight, greaterThanOrEqualTo(50));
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

  group('big jumps: take it, drop sets fill the volume (logger v3, no rep extensions)', () {
    // 15–20 on a 5 kg stack: 40 → 45 is +12.5 %. 40 × 20 at failure → e1RM 66.7 → about 14 reps at 45: one under the range.
    final grid = WeightGrid([30, 35, 40, 45, 50]);
    const range = RepRange(15, 20);

    test('the jump is taken at once, with a drop back to the old weight after set 1', () {
      final s = run([log([(40, 20, 10)])], range: range, efforts: const [0], grid: grid);
      expect(s.kind, SuggestionKind.increase);
      expect(s.weight, 45);
      expect(s.reps, lessThanOrEqualTo(range.max), reason: 'never an extension at today\'s weight');
      final d = s.perSet.first.drop!;
      expect(d.weight, 40, reason: 'back to the weight before the jump');
      // Short by 1 (14 vs 15) plus a couple → 3; the e1RM allows 5 after 14 at 45.
      expect(d.reps, 3);
      expect(s.why.any((w) => w.startsWith('Big jump → take it, drop set to fill the volume')), isTrue);
      expect(s.why.any((w) => w.contains('down to 13 is expected today and is not Failed')), isTrue);
    });

    test('first session at the new weight: down to 2 under the range is expected, not Failed, and the drops continue', () {
      for (final got in [14, 13]) {
        final s = run([log([(40, 20, 10)], day: 1), log([(45, got, 10)], day: 2)], range: range, efforts: const [0], grid: grid);
        expect(s.weight, 45);
        expect(s.reps, got + 1, reason: 'beat last time, not "try again for 15"');
        expect(s.why.any((w) => w.contains('is expected, not Failed')), isTrue, reason: '$got');
        expect(s.perSet.first.drop?.weight, 40, reason: 'set 1 still under the range → drop again');
        expect(s.perSet.first.drop!.reps, 15 - got + 2);
      }
      // Three under is beyond the allowance: Failed as usual.
      final failed = run([log([(40, 20, 10)], day: 1), log([(45, 12, 10)], day: 2)], range: range, efforts: const [0], grid: grid);
      expect(failed.why.any((w) => w.contains('fell below')), isTrue);
    });

    test('the drops stop once set 1 is back inside the range', () {
      final s = run([log([(40, 20, 10)], day: 1), log([(45, 14, 10)], day: 2), log([(45, 15, 10)], day: 3)], range: range, efforts: const [0], grid: grid);
      expect(s.perSet.every((t) => t.drop == null), isTrue);
      expect(s.why.any((w) => w.startsWith('Drop sets')), isFalse);
    });

    test('hard cap: set 1 would land more than 2 under the range → the jump with a clear note, or add-ons', () {
      // 8–10 on 5 kg steps 20 → 25 (+25 %): about 2 reps at 25.
      final s = run([log([(20, 10, 10)])], range: const RepRange(8, 10), efforts: const [0], grid: WeightGrid([15, 20, 25, 30]));
      expect(s.weight, 25);
      expect(s.stepAdvice, contains('more than 2 under'));
      expect(s.stepAdvice, contains('add-on'));
      expect(s.perSet.first.drop?.weight, 20);
    });

    test('add-ons make the step smaller, so there is no big jump and no drop', () {
      final fine = const GymEquipment(stack: StackSpec(start: 5, step: 5, addOns: [2.5])).gridFor(exerciseId: 'x', type: LoadType.stack);
      final s = run([log([(40, 10, 10)])], range: const RepRange(8, 10), efforts: const [0], grid: fine);
      expect(s.kind, SuggestionKind.increase);
      expect(s.weight, 42.5);
      expect(s.perSet.every((t) => t.drop == null), isTrue);
    });

    test('safety: no drop where failure is forbidden; a rest-and-repeat note instead', () {
      final s = run([log([(40, 20, 10)])], range: range, efforts: const [0], grid: grid, failureAllowed: false);
      expect(s.weight, 45);
      expect(s.perSet.every((t) => t.drop == null), isTrue);
      expect(s.dropNote, restAndRepeatNote);
    });

    // Regression (Chest Press ×20, 35 × 22 → "35 × 28"): the old extension aimed at the slot's nominal 20 at the next weight and was
    // capped from the band top (22 + 6 = 28), so a ×20 slot asked for 28 reps. Now a ×20 slot never asks for more than its band top.
    for (final (name, g) in [('plate pairs', pairGrid), ('stack', stackGrid)]) {
      test('×20 slot after 35 × 22 asks for 40 × 20, not 35 × 28 ($name)', () {
        final s = run([log([(35, 22, null)], slotRir: 0)], range: const RepRange(20, 20), efforts: const [0], grid: g);
        expect(s.kind, SuggestionKind.increase);
        expect(s.weight, 40);
        expect(s.reps, 20);
        expect(s.perSet.every((t) => t.reps <= 22), isTrue);
        expect(s.perSet.first.drop?.weight, 35);
      });
    }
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

    test('readiness, recovery and nutrition never lower the weight (only a deload you accepted does)', () {
      final h = [log([(50, 6, 10), (50, 5, 10)])];
      for (final r in [ExerciseReadiness.neutral, const ExerciseReadiness(score: 45, calibrating: false), const ExerciseReadiness(score: 20, calibrating: false)]) {
        for (final f in [const <String>[], const ['Lats']]) {
          final s = run(h, readiness: r, fatigued: f, energy: const EnergyContext(avg7: 100, slopePerWeek: -0.5));
          expect(s.perSet.every((t) => t.weight >= 50), isTrue);
          expect(s.downNote, isNull);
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
