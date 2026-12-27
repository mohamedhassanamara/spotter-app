import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/cardio/data/imported_session_repository.dart';
import 'package:spotter/features/cardio/domain/session_analysis.dart';
import 'package:spotter/features/gamification/data/streak_service.dart';
import 'package:spotter/features/gamification/domain/streaks.dart';
import 'package:spotter/features/history/data/duplicate_audit.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/workout/data/finish_service.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/session_writer.dart';
import '../support/fake_cardio.dart';

DateTime _at(int day, [int h = 9, int m = 0]) => DateTime(2026, 11, day, h, m);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const calc = DayStreakCalculator();
  final now = _at(10, 20);

  group('the calculator counts each calendar day once', () {
    test('two workouts in one day are one streak day', () {
      final one = calc.compute(workoutStarts: [_at(10, 8)], now: now);
      final two = calc.compute(workoutStarts: [_at(10, 8), _at(10, 18)], now: now);
      expect(one.days, 1);
      expect(two.days, 1);
      expect(two.longestDays, 1);
    });

    test('a lift and a cardio session on every day of a run: the run is as long as the days, not the workouts', () {
      final starts = [for (var d = 6; d <= 10; d++) ...[_at(d, 7), _at(d, 18)]];
      final s = calc.compute(workoutStarts: starts, now: now);
      expect(s.days, 5);
      expect(s.longestDays, 5);
    });

    test('the liftoff carry-over stays: 177 days on the import date, then one day a workout', () {
      final offset = StreakOffset(date: _at(5, 0), days: 177);
      final s = calc.compute(workoutStarts: [_at(6, 9), _at(6, 17), _at(7, 9)], now: _at(7, 21), offset: offset);
      expect(s.days, 179);
      expect(s.carriedOver, isTrue);
    });

    test('midnight edges: 23:59 and 00:01 are two days; a session that crosses midnight stays on the day it started; DST-length days are one day', () {
      expect(calc.compute(workoutStarts: [_at(8, 23, 59), _at(9, 0, 1)], now: _at(9, 12)).days, 2);
      expect(calc.compute(workoutStarts: [_at(9, 23, 30)], now: _at(10, 8)).days, 1, reason: 'a workout started on the 9th is the 9th, even if it ended on the 10th');
      expect(calc.compute(workoutStarts: [_at(9, 23, 30), _at(10, 0, 5)], now: _at(10, 12)).days, 2);
      final springForward = [DateTime(2026, 3, 28, 22), DateTime(2026, 3, 29, 22), DateTime(2026, 3, 30, 22)];
      expect(calc.compute(workoutStarts: springForward, now: DateTime(2026, 3, 30, 23)).days, 3);
    });

    test('recomputing after a duplicate record exists gives the same streak as before it', () {
      final base = [_at(7, 9), _at(8, 9), _at(10, 9)];
      final before = calc.compute(workoutStarts: base, now: now);
      final after = calc.compute(workoutStarts: [...base, _at(8, 9, 30), _at(10, 9, 5)], now: now);
      expect(after.days, before.days);
      expect(after.longestDays, before.longestDays);
    });
  });

  group('with a database', () {
    late AppDatabase db;
    late Map<String, ExerciseInfo> catalog;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await bootstrapDatabase(db);
      catalog = await ExerciseRepository(db).watchCatalog().first;
    });
    tearDown(() => db.close());

    Future<SessionSummary> lift(DateTime start, {int minutes = 50, String source = 'app'}) async {
      final id = await writeSession(db, name: 'Push', startedAt: start, endedAt: start.add(Duration(minutes: minutes)), source: source, exercises: [
        WrittenExercise(exerciseId: 'Barbell_Bench_Press_-_Medium_Grip', sets: [
          for (var i = 0; i < 3; i++) WrittenSet(warmup: false, weight: 60, reps: 8, at: start.add(Duration(minutes: 5 + i * 3))),
        ]),
      ]);
      return FinishService(db).finish(sessionId: id, now: now, catalog: catalog, settings: const SettingsModel(), endedAt: start.add(Duration(minutes: minutes)));
    }

    Future<void> imported(DateTime start, {int minutes = 30}) => ImportedSessionRepository(db).insertImported(
          healthWorkoutId: 'hk-${start.toIso8601String()}',
          activityType: 'running',
          title: 'Running',
          start: start,
          end: start.add(Duration(minutes: minutes)),
          analysis: SessionAnalysis(durationSec: minutes * 60, zoneSeconds: const {2: 1500}, mainZone: 2, mainZonePct: 100, avgHr: 140, maxHr: 150, hrDriftPct: null, hrRecovery1m: null, load: 50),
          importedAt: start,
        );

    test('ROOT CAUSE: a lift after cardio the same day does not grow the streak a second time', () async {
      await imported(_at(10, 7));
      final s = await lift(_at(10, 17));
      expect(s.streakBefore, 1, reason: 'the cardio session already earned today');
      expect(s.streakAfter, 1);
      expect(s.streakGrew, isFalse);
    });

    test('a lift then cardio, and the screen the lift shows, agree with Home', () async {
      final s = await lift(_at(10, 8));
      expect(s.streakBefore, 0);
      expect(s.streakAfter, 1);
      await imported(_at(10, 18));
      final h = await HistoryRepository(db).load(catalog);
      expect((await StreakService(db).compute(h, now)).days, 1);
    });

    test('longest streak for achievements counts imported cardio days too, once each', () async {
      await imported(_at(8, 7));
      await lift(_at(8, 18));
      await lift(_at(9, 18));
      final h = await HistoryRepository(db).load(catalog);
      final s = await StreakService(db).compute(h, now);
      expect(s.days, 2 + 1 /* day 10 is a rest day that has not ended */ - 1);
      expect(s.longestDays, greaterThanOrEqualTo(2));
    });

    test('a backfilled workout on a day that already has one does not double count', () async {
      final first = await lift(_at(10, 8));
      final second = await lift(_at(10, 18));
      expect(first.streakAfter, 1);
      expect(second.streakBefore, 1);
      expect(second.streakAfter, 1);
    });

    test('XP is per workout: a duplicate record covering the same time pays nothing', () async {
      final a = await lift(_at(9, 18));
      final b = await lift(_at(9, 18, 10), minutes: 40);
      expect(a.xpSession, greaterThan(0));
      expect(b.xpSession, 0, reason: 'the same session, recorded twice');
      final c = await lift(_at(9, 21));
      expect(c.xpSession, greaterThan(0), reason: 'a separate session later that day is its own workout');
    });

    test('launch recompute works the streak out from the data and keeps no counter', () async {
      await lift(_at(9, 8));
      await lift(_at(10, 8));
      final h = await HistoryRepository(db).load(catalog);
      final s = await StreakService(db).compute(h, now);
      expect(s.days, 2);
      expect(s.longestDays, 2);
    });

    test('duplicate audit: overlapping times on one day and workouts created from Health are listed, nothing is deleted', () async {
      await lift(_at(9, 18));
      await lift(_at(9, 18, 10), minutes: 40);
      await lift(_at(9, 21));
      final linked = await lift(_at(8, 9), source: 'watch');
      final audit = await auditDatabase(db);
      expect(audit.overlapping.length, 1);
      expect(audit.overlapping.single.length, 2);
      expect(audit.fromHealth.map((w) => w.id), [linked.sessionId]);
      expect((await db.select(db.sessions).get()).length, 4, reason: 'nothing deleted');
    });
  });

  test('the audit alone: no overlap, no suspects', () {
    final a = auditWorkouts([
      WorkoutSpan(id: 1, name: 'A', start: _at(9, 8), end: _at(9, 9), source: 'app'),
      WorkoutSpan(id: 2, name: 'B', start: _at(9, 18), end: _at(9, 19), source: 'app'),
    ]);
    expect(a.isEmpty, isTrue);
    // Overlap across midnight is a different calendar day: not flagged.
    final b = auditWorkouts([
      WorkoutSpan(id: 1, name: 'A', start: _at(9, 23, 30), end: _at(10, 0, 30), source: 'app'),
      WorkoutSpan(id: 2, name: 'B', start: _at(10, 0, 10), end: _at(10, 1), source: 'app'),
    ]);
    expect(b.overlapping, isEmpty);
  });
}
