// A Red day end to end: planned lighter, logged, saved, read back. It earns no penalty, raises no rank, offers no extra drop, leaves the
// routine alone, and the next Green day starts from the last full session.
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/ranks/domain/exercise_rank_state.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/watch/domain/watch_protocol.dart';
import 'package:spotter/features/workout/domain/lighter_switch.dart';
import 'package:spotter/features/workout/domain/set_kinds.dart';

import '../support/library_ids.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime(2027, 1, 4, 18);
  final grid = WeightGrid([for (var w = 2.5; w <= 200; w += 2.5) w]);

  late AppDatabase db;
  late SessionRepository sessions;
  late Map<String, ExerciseInfo> catalog;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    await ExerciseRepository(db).ensureSeeded();
    catalog = await ExerciseRepository(db).watchCatalog().first;
    sessions = SessionRepository(db);
  });
  late Session first0;
  tearDown(() => db.close());

  Future<CoachContext> coach(int score, ReadinessBand band, {TrainingHistory? history}) async => CoachContext(
        history: history ?? await HistoryRepository(db).load(catalog),
        readiness: ReadinessResult(
          date: now, score: score, band: band, calibrating: false, baselineDays: 30, combinedZ: 0, reason: '', missing: const [], //
          hrv: const MetricReading(), restingHr: const MetricReading(), sleep: const MetricReading(),
        ),
        overloaded: const {},
        freezes: const {},
        increments: Increments.defaults,
        now: now,
      );

  Future<ActiveExercise> begin(String id, CoachContext c, {RepRange range = const RepRange(6, 8)}) async {
    final s = await sessions.start(name: 'T', coach: c, catalog: catalog);
    await sessions.addExercise(sessionId: s, info: catalog[v2(id)]!, range: range, targetSets: 3, restSeconds: 90, targetRir: 0, coach: c);
    return (await sessions.watchActive().first)!.exercises.single;
  }

  Future<void> log(WorkoutSet s, double w, int r, {double rpe = 10}) async {
    await sessions.completeSet((await sessions.workoutSet(s.id))!, weight: w, reps: r, rpe: rpe, isWarmup: false, now: now, exerciseRepMin: 6);
  }

  Future<void> end(int daysAgo) async {
    // The very first session of an exercise only finds its weight; here it stands for any full session.
    await (db.update(db.sessionExercises)..where((t) => t.suggestionKind.equals('calibration'))).write(const SessionExercisesCompanion(suggestionKind: Value('none')));
    final at = now.subtract(Duration(days: daysAgo));
    await (db.update(db.sessions)..where((t) => t.status.equals('active'))).write(SessionsCompanion(status: const Value('finished'), startedAt: Value(at), endedAt: Value(at)));
  }

  List<WorkoutSet> work(ActiveExercise e) => [for (final s in e.sets) if (s.isWorkingSet && !s.isWarmup) s];

  test('a Red bench day: lighter rows, no penalty, no rank, and Green carries on from the full session', () async {
    const bench = 'Barbell_Bench_Press_-_Medium_Grip';
    final first = await begin(bench, await coach(70, ReadinessBand.green, history: TrainingHistory.empty));
    for (final (i, s) in work(first).indexed) {
      await log(s, 80, 8 - i);
    }
    await end(7);
    final planned = (await coach(70, ReadinessBand.green)).suggest(catalog[v2(bench)]!, const RepRange(6, 8), 3, 0);
    expect(planned.weight, greaterThan(80));

    final e = await begin(bench, await coach(30, ReadinessBand.red));
    final sets = work(e);
    expect(sets.every((s) => s.weight < 80 && s.fullWeight == 80), isTrue);
    expect(sets.map((s) => s.fullReps), [8, 7, 6]);
    expect(e.suggestion!.lighterDay!.work, greaterThan(1680));
    for (final s in sets) {
      await log(s, s.weight, s.reps, rpe: 8);
      final row = (await sessions.workoutSet(s.id))!;
      expect((row.isOverride, countsForRank(row)), (false, false));
      expect((await sessions.suggestMissedDrop(row, grid: grid, exerciseRepMin: 6)).id, isNull);
    }
    // Feeling strong: last time's weight is a normal set again, never an override.
    expect(sessions.wouldOverride(sets.first, 80), isFalse);
    expect(sessions.needsReason(sets.first, weight: 80, reps: 3, exerciseRepMin: 6), isFalse);
    expect(sessions.wouldOverride(sets.first, 87.5), isTrue);
    await end(3);

    final history = await HistoryRepository(db).load(catalog);
    final last = history.logsFor(v2(bench)).last;
    expect((last.isLighter, last.startsLighter), (true, true));
    expect(last.workingSets.every((s) => s.followedSuggestion && !s.isEgoSet && !s.isCleanOverride && !s.belowRange), isTrue);
    final next = (await coach(70, ReadinessBand.green)).suggest(catalog[v2(bench)]!, const RepRange(6, 8), 3, 0);
    expect([for (final t in next.perSet) (t.weight, t.reps)], [for (final t in planned.perSet) (t.weight, t.reps)]);
  });

  test('a Red pull-up day: each set is split, its second half a follow-up row at the same weight', () async {
    const pullUp = 'Pullups';
    final first = await begin(pullUp, await coach(70, ReadinessBand.green, history: TrainingHistory.empty), range: const RepRange(6, 10));
    for (final (i, s) in work(first).indexed) {
      await log(s, 0, 9 - i);
    }
    await end(7);
    final e = await begin(pullUp, await coach(30, ReadinessBand.red), range: const RepRange(6, 10));
    expect(work(e).map((s) => s.reps), [6, 5, 4]);
    final rest = [for (final s in e.sets) if (s.kind == SetKind.drop) s];
    expect(rest, hasLength(3));
    expect(rest.every((s) => s.weight == 0 && s.reps >= 2 && (s.targetRir ?? 0) > 0), isTrue);
    expect(e.suggestion!.setTargets.every((t) => t.drop?.pause == 20), isTrue, reason: 'the pause survives storage');
  });

  test('feeling good: open sets go to last time’s weights and back, done and hand-changed sets stay, and the watch is told both plans', () async {
    const raise = 'Side_Lateral_Raise', range = RepRange(12, 15);
    final first = await begin(raise, await coach(70, ReadinessBand.green, history: TrainingHistory.empty), range: range);
    for (final (i, s) in work(first).indexed) {
      await log(s, 10, [15, 13, 12][i]);
    }
    await end(7);
    var e = await begin(raise, await coach(30, ReadinessBand.red), range: range);
    final planned = [for (final s in e.sets) (s.weight, s.reps, s.technique, s.targetRir)];
    expect(e.sets.where(isLighterFollowUp), hasLength(3));
    Map<String, Object?> watch(ActiveExercise x) =>
        ((watchSession(ActiveSession(session: first0, exercises: [x]), nameOf: (_) => 'Raise', gridOf: (_) => grid, lastOf: (_) => const [])['exercises']! as List).single as Map).cast();
    first0 = (await sessions.loadActive())!.session;
    expect(watch(e)['day'], 'lighter');
    final told = ((watch(e)['sets']! as List).first as Map)['alt'] as Map;
    expect((told['w'], told['r'], told['rest']), (10, 15, 90), reason: 'with the drop gone, the normal rest comes back');

    await sessions.useFullWeights([e], full: true);
    e = (await sessions.loadActive())!.exercises.single;
    expect([for (final s in e.sets) (s.weight, s.reps, s.fullWeight)], [(10, 15, null), (10, 13, null), (10, 12, null)]);
    expect(watch(e)['day'], 'full');
    await sessions.useFullWeights([e], full: false);
    e = (await sessions.loadActive())!.exercises.single;
    expect([for (final s in e.sets) (s.weight, s.reps, s.technique, s.targetRir)], planned, reason: 'there and back changes nothing');

    // Set 1 done lighter, set 2 typed by hand: only set 3 changes.
    await log(work(e)[0], 10, work(e)[0].reps, rpe: 7);
    await sessions.updateSet(work(e)[1].id, weight: 12.5, reps: 10);
    e = (await sessions.loadActive())!.exercises.single;
    await sessions.useFullWeights([e], full: true);
    e = (await sessions.loadActive())!.exercises.single;
    expect(work(e).map((s) => (s.weight, s.reps)), [(10, work(e)[0].reps), (12.5, 10), (10, 12)]);
    expect(e.sets.where(isLighterFollowUp), hasLength(2), reason: 'the drops of sets 1 and 2 stay');
  });
}
