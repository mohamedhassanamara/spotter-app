import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/coach/domain/guardrail.dart';
import 'package:spotter/features/coach/domain/suggestion_engine.dart';

/// Yellow and Red days: less weight, never less work, and nothing about it costs progress.
void main() {
  final now = DateTime(2027, 1, 4, 18);
  const yellow = 45, red = 30, green = 70;
  WeightGrid step(double s, [double from = 0, double to = 200]) => WeightGrid([for (var w = from; w <= to; w += s) w]);

  LoggedSet set(double w, int r, {double? rpe = 10, int min = 6, int max = 8, double? suggested, (double, int, int)? full, int? rir}) => LoggedSet(
        weight: w, reps: r, rpe: rpe, targetMin: min, targetMax: max, suggestedWeight: suggested ?? w, slotRir: rir ?? 0, targetRir: rir ?? 0, //
        fullWeight: full?.$1, fullReps: full?.$2, fullRir: full?.$3,
      );
  ExerciseSessionLog log(int daysAgo, List<LoggedSet> sets) => ExerciseSessionLog(sessionId: daysAgo, date: now.subtract(Duration(days: daysAgo)), sets: sets);

  Suggestion run(
    List<ExerciseSessionLog> history,
    int score, {
    RepRange range = const RepRange(6, 8),
    int? sets,
    WeightGrid? grid,
    bool compound = false,
    EquipmentKind kind = EquipmentKind.machineCable,
    double bodyweight = 0,
    bool failure = true,
    int rir = 0,
    int earlier = 0,
    bool redStreak = false,
    bool deload = false,
    FreezeState? freeze,
  }) =>
      const SuggestionEngine().suggest(SuggestionInput(
        range: range, targetSets: sets ?? history.last.workingSets.length, targetRir: rir, increment: 2.5, equipment: kind, history: history, //
        readiness: ExerciseReadiness(score: score, calibrating: false), now: now, grid: grid ?? step(2.5), compound: compound, bodyweight: bodyweight,
        failureAllowed: failure, earlierToday: earlier, redStreak: redStreak, deload: deload, freeze: freeze,
      ));

  List<(double, int)> plan(Suggestion s) => [for (final t in s.perSet) (t.weight, t.reps)];
  List<(double, int)?> drops(Suggestion s) => [for (final t in s.perSet) t.drop == null ? null : (t.drop!.weight, t.drop!.reps)];

  /// What today's sets would be in the history when done as planned.
  List<LoggedSet> done(Suggestion s, {int min = 6, int max = 8}) => [
        for (final t in s.perSet) ...[
          set(t.weight, t.reps, rpe: 10.0 - t.rir, min: min, max: max, rir: t.rir, full: t.full == null ? null : (t.full!.weight, t.full!.reps, t.full!.rir)),
          if (t.drop != null) LoggedSet(weight: t.drop!.weight, reps: t.drop!.reps, isDrop: true, slotRir: t.drop!.rir),
        ],
      ];

  final bench = [log(7, [set(80, 8), set(80, 7), set(80, 6)])];

  group('the days', () {
    test('Green goes up, Yellow keeps the first set, Red is lighter throughout', () {
      Suggestion b(int score) => run(bench, score, compound: true, kind: EquipmentKind.barbell);
      expect(b(green).weight, 82.5);
      expect(plan(b(yellow)), [(80, 8), (75, 8), (75, 7)]);
      expect(plan(b(red)), [(72.5, 9), (72.5, 8), (72.5, 7)]);
      expect((b(yellow).lighterDay!.before, b(yellow).lighterDay!.work, b(yellow).lighterDay!.percent), (1680, 1765, 5));
      expect((b(red).lighterDay!.work, b(red).lighterDay!.percent), (1740, 4));
      expect(b(red).headline, startsWith('Lighter: 72.5 kg'));
      expect(b(red).downNote, contains('Red day: lighter weight, more reps'));
      expect(b(red).perSet.map((t) => t.rir), everyElement(greaterThanOrEqualTo(2)));
      expect(b(red).perSet.map((t) => t.full?.weight), [80, 80, 80]);
      expect(b(yellow).perSet.map((t) => t.full?.reps), [null, 7, 6]);
      expect(b(green).lighterDay, isNull);
    });

    test('dumbbells with big steps: the weight stays and a drop set finishes the work', () {
      final h = [log(7, [for (final r in [15, 13, 12]) set(10, r, min: 12, max: 15)])];
      Suggestion l(int score) => run(h, score, range: const RepRange(12, 15), kind: EquipmentKind.dumbbell);
      expect(plan(l(yellow)), [(10, 15), (10, 13), (10, 10)]);
      expect(drops(l(yellow)), [null, null, (7.5, 5)]);
      expect(plan(l(red)), [(10, 12), (10, 10), (10, 9)]);
      expect(drops(l(red)).every((d) => d != null && d.$1 == 7.5), isTrue);
      for (final s in [l(yellow), l(red)]) {
        expect(s.lighterDay!.work, greaterThanOrEqualTo(412));
      }
    });

    test('no drop on a heavy barbell lift or where failure is off limits: last time is repeated', () {
      final h = [log(7, [set(20, 8), set(20, 7)])];
      final coarse = step(5);
      expect(run(h, red, grid: coarse, compound: true, kind: EquipmentKind.barbell).repeat, 'readiness');
      expect(run(h, red, grid: coarse, failure: false).lighterDay, isNull);
      expect(run(h, red, grid: coarse).lighterDay, isNotNull);
    });

    test('a pull-up cannot get lighter: the set is split by a short pause', () {
      final h = [log(7, [set(0, 9), set(0, 8), set(0, 7)])];
      for (final bw in [80.0, 0.0]) {
        final s = run(h, red, range: const RepRange(6, 10), kind: EquipmentKind.bodyweight, bodyweight: bw, compound: true);
        expect(plan(s), [(0, 6), (0, 5), (0, 4)]);
        expect(s.perSet.map((t) => t.drop!.pause), everyElement(20));
        final reps = s.perSet.fold(0, (a, t) => a + t.reps + t.drop!.reps);
        expect(reps, 25, reason: 'one more than the 24 of last time');
      }
    });

    test('a single set stays as it is on Yellow and gets lighter on Red; a back-off slot is lighter on both', () {
      final h = [log(7, [set(80, 8)])];
      expect(run(h, yellow).repeat, 'readiness');
      expect(run(h, red).weight, 72.5);
      expect(run(h, yellow, earlier: 1).weight, 75);
    });

    test('Red for days in a row: lighter, but no asking for more; a deload week and an ego freeze go first', () {
      expect(run(bench, red, redStreak: true).lighterDay!.work, lessThan(1680));
      expect(run(bench, red, deload: true).lighterDay, isNull);
      expect(run(bench, red, deload: true).techniqueDay, isTrue);
      expect(run(bench, red, freeze: FreezeState(until: now.add(const Duration(days: 3)), baseWeight: 80)).lighterDay, isNull);
    });
  });

  group('progress is safe', () {
    test('after a Red day the next Green day starts from the last full session', () {
      final h = [...bench, log(3, done(run(bench, red)))];
      expect(plan(run(h, green)), plan(run(bench, green)));
    });

    test('after a Yellow day the full first set counts, and the lighter ones stand for what they were', () {
      final held = [log(7, [set(80, 7), set(80, 7), set(80, 6)])];
      final s = run(held, yellow);
      final better = done(s);
      better[0] = set(80, 8);
      final next = run([...held, log(3, better)], green);
      expect(next.weight, 82.5, reason: 'the first set reached the top of its range');
      expect(plan(run([...held, log(3, done(s))], green)).map((x) => x.$1), everyElement(80), reason: 'never stuck at the lighter weight');
    });

    test('lighter days never pile up into ever lighter ones; the third Yellow is full, Red is not', () {
      var h = bench;
      for (var i = 0; i < 4; i++) {
        final s = run(h, red);
        expect(plan(s), [(72.5, 9), (72.5, 8), (72.5, 7)]);
        h = [...h, log(6 - i, done(s))];
      }
      final third = run(h, yellow);
      expect((third.repeat, third.weight), ('readiness', 80));
      expect(plan(third), [(80, 8), (80, 7), (80, 6)]);
    });

    test('last time’s weight on a lighter day is never ego lifting nor an override; heavier than that still is', () {
      const g = Guardrail();
      expect(g.isOverride(weight: 80, suggested: 72.5, isWarmup: false, full: 80), isFalse);
      expect(g.isOverride(weight: 80, suggested: 72.5, isWarmup: false), isTrue);
      expect(g.isOverride(weight: 87.5, suggested: 72.5, isWarmup: false, full: 80), isTrue);
    });

    test('a lighter set is disciplined, and says nothing to ranks and records; last time’s weight does', () {
      final lighter = set(72.5, 9, suggested: 72.5, full: (80, 8, 0), rpe: 7);
      expect((lighter.isLighter, lighter.isValidForRecords, lighter.followedSuggestion, lighter.belowRange), (true, false, true, false));
      final strong = set(80, 8, suggested: 72.5, full: (80, 8, 0));
      expect((strong.isLighter, strong.isValidForRecords, strong.followedSuggestion), (false, true, true));
      final early = set(10, 11, min: 12, max: 15, suggested: 10, full: (10, 15, 0));
      expect((early.isLighter, early.belowRange), (true, false));
      expect(set(10, 15, min: 12, max: 15, suggested: 10, full: (10, 15, 0)).isLighter, isFalse);
    });

    test('a suggestion keeps last time’s set through storage', () {
      for (final t in run(bench, red).perSet) {
        final b = SetTarget.fromJson(Map<String, dynamic>.from(t.toJson()));
        expect((b.full, b.rir), (t.full, t.rir));
      }
    });
  });

  test('10,000 random histories: never less work, never more weight, never closer to failure than prescribed', () {
    final rng = math.Random(7);
    var lighter = 0, same = 0, withDrops = 0;
    for (var i = 0; i < 10000; i++) {
      final lo = 4 + rng.nextInt(14), range = RepRange(lo, lo + rng.nextInt(5)), rir = rng.nextInt(3);
      final grid = step([1.25, 2.0, 2.5, 5.0, 10.0][rng.nextInt(5)]);
      final w = grid.values[1 + rng.nextInt(math.min(40, grid.values.length - 2))], n = 1 + rng.nextInt(4);
      final h = [
        log(7, [
          for (var k = 0; k < n; k++)
            LoggedSet(weight: w, reps: math.max(3, range.max - k - rng.nextInt(3)), rpe: 10.0 - rng.nextInt(3), targetMin: range.min, targetMax: range.max, slotRir: rir, suggestedWeight: w),
        ]),
      ];
      final isRed = rng.nextBool(), earlier = rng.nextInt(2);
      final s = run(h, isRed ? red : yellow, range: range, grid: grid, rir: rir, failure: rng.nextInt(4) > 0, earlier: earlier);
      final l = s.lighterDay, why = '${h.single.workingSets.map((x) => '${x.weight}x${x.reps}@${x.rpe}')} $range red=$isRed → ${s.headline} ${drops(s)}';
      expect(s.perSet, hasLength(n), reason: why);
      if (l == null) {
        same++;
        continue;
      }
      lighter++;
      if (s.perSet.any((t) => t.drop != null)) withDrops++;
      final sum = s.perSet.fold(0.0, (a, t) => a + t.weight * t.reps + (t.drop == null ? 0 : t.drop!.weight * t.drop!.reps));
      expect(sum, closeTo(l.work, 0.01), reason: why);
      expect(l.work, greaterThanOrEqualTo(l.before - 0.01), reason: why);
      expect(l.work, lessThanOrEqualTo(l.before * 1.03 + w * 1.01 + n * 3 * w), reason: why);
      for (var k = 0; k < n; k++) {
        final t = s.perSet[k], was = h.single.workingSets[k];
        expect(t.weight, lessThanOrEqualTo(was.weight), reason: why);
        if (t.weight < was.weight) expect(t.reps, greaterThanOrEqualTo(was.reps), reason: why);
        if (t.full != null) expect(t.rir, greaterThanOrEqualTo(math.min(math.min(3, rir), (10 - was.rpe!).round())), reason: why);
      }
      if (!isRed && earlier == 0) expect((s.perSet.first.weight, s.perSet.first.reps), (w, h.single.workingSets.first.reps), reason: why);
    }
    // ignore: avoid_print
    print('lighter $lighter (with drops $withDrops), repeated $same');
    expect(lighter, greaterThan(6000));
  });
}
