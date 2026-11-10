import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_snapshot.dart';
import 'package:spotter/features/cardio/data/health_access.dart';
import 'package:spotter/features/cardio/data/imported_providers.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart' show HrSample;
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/features/health_import/data/health_import_service.dart';
import 'package:spotter/features/health_import/domain/health_import.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart' show TimedValue;
import 'package:spotter/features/workout/data/backfill_service.dart';
import 'package:spotter/features/workout/domain/backfill_draft.dart';

final _now = DateTime(2026, 11, 9, 20);
DateTime _day(int ago, [int hour = 18]) => DateTime(2026, 11, 9 - ago, hour);

HealthWorkout _hw(String id, {String kind = 'cardio', String type = 'running', String label = 'Running', DateTime? start, int min = 50, String source = 'com.apple.health.watch'}) =>
    HealthWorkout(id: id, type: type, label: label, kind: kind, start: start ?? _day(0, 17), end: (start ?? _day(0, 17)).add(Duration(minutes: min)), avgHr: 121, kcal: 300, source: source);

TimedValue _v(int daysAgo, double v) => TimedValue(_day(daysAgo, 8), _day(daysAgo, 8), v);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  TestWidgetsFlutterBinding.ensureInitialized();

  group('VO2 max is read from the most recent sample, however old', () {
    final profile = CardioProfile(dateOfBirth: DateTime(1999, 1, 1), sex: BiologicalSex.male);

    test('only an old sample (14 months ago): found', () async {
      final snap = await readSnapshot(FakeCardioHealthSource(profileValue: profile, vo2Samples: [_v(430, 41.2)]), _now);
      expect(snap.vo2Max, 41.2);
      expect(snap.vo2Percentile, isNotNull, reason: 'it reaches the Engine');
    });

    test('several samples, weeks apart: the newest wins', () async {
      final snap = await readSnapshot(FakeCardioHealthSource(profileValue: profile, vo2Samples: [_v(90, 38.0), _v(30, 39.5), _v(75, 38.8)]), _now);
      expect(snap.vo2Max, 39.5);
    });

    test('none: null (and no rank), not a made-up number', () async {
      final snap = await readSnapshot(FakeCardioHealthSource(profileValue: profile, vo2Samples: const []), _now);
      expect(snap.vo2Max, isNull);
      expect(snap.vo2Percentile, isNull);
    });

    test('a value without age and sex is still reported, only the percentile waits', () async {
      final snap = await readSnapshot(FakeCardioHealthSource(vo2Samples: [_v(10, 44)]), _now);
      expect(snap.vo2Max, 44);
      expect(snap.vo2Percentile, isNull);
    });

    test('the permission is asked for when Health would still show the sheet, and only then; the result is kept for the diagnostics', () async {
      final db = AppDatabase(NativeDatabase.memory());
      final ask = FakeCardioHealthSource(vo2Samples: [_v(10, 44)], askStateValue: HealthAskState.shouldAsk);
      final c = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db), cardioHealthSourceProvider.overrideWithValue(ask), clockProvider.overrideWithValue(() => _now)]);
      expect(await c.read(cardioHealthAccessProvider).ensure(), isTrue);
      expect(ask.requestCount, 1);
      final diag = await c.read(vo2DiagnosticsProvider.future);
      expect(diag.requestResult, 'sheet shown');
      expect(diag.sampleCount, 1);
      expect(diag.latest!.value, 44);
      expect(diag.summary, contains('VO2 max samples found: 1'));
      c.dispose();
      final asked = FakeCardioHealthSource(askStateValue: HealthAskState.asked);
      final c2 = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db), cardioHealthSourceProvider.overrideWithValue(asked), clockProvider.overrideWithValue(() => _now)]);
      expect(await c2.read(cardioHealthAccessProvider).ensure(), isFalse, reason: 'never nags once asked');
      expect(asked.requestCount, 0);
      c2.dispose();
      await db.close();
    });
  });

  group('Import list: any type but strength, last 30 days, once', () {
    test('every type is offered except strength; not imported, not ignored, not written by Spotter; newest first', () {
      final list = importableWorkouts(
        [
          _hw('run', start: _day(1)),
          _hw('swim', type: 'swimming', label: 'Swimming', kind: 'other', start: _day(2)),
          _hw('row', type: 'rowing', label: 'Rowing', start: _day(3)),
          _hw('hiit', type: 'hiit', label: 'HIIT', start: _day(4)),
          _hw('walk', type: 'walking', label: 'Walking', start: _day(5)),
          _hw('lift', kind: 'strength', type: 'strength', label: 'Traditional Strength Training', start: _day(1, 9)),
          _hw('done', start: _day(2, 7)),
          _hw('ignored', start: _day(3, 7)),
          _hw('own', start: _day(4, 7), source: 'com.hassan.spotter'),
          _hw('old', start: _day(31)),
          _hw('future', start: _now.add(const Duration(hours: 3))),
        ],
        now: _now,
        imported: {'done'},
        hidden: {'ignored'},
        ownSources: spotterBundleIds,
      );
      expect(list.map((w) => w.id), ['run', 'swim', 'row', 'hiit', 'walk']);
    });
  });

  group('with a database', () {
    late AppDatabase db;
    late ProviderContainer c;
    late Map<String, ExerciseInfo> catalog;
    late FakeCardioHealthSource health;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final ex = ExerciseRepository(db);
      await ex.ensureSeeded(
        jsonOverride: File('assets/exercises.json').readAsStringSync(),
        extraJsonOverride: File('assets/extra_exercises.json').readAsStringSync(),
        sourcesJsonOverride: File('assets/library_sources.json').readAsStringSync(),
      );
      catalog = await ex.watchCatalog().first;
      health = FakeCardioHealthSource(
        profileValue: CardioProfile(dateOfBirth: DateTime(1996, 1, 1), sex: BiologicalSex.male),
        healthWorkouts: [_hw('hk-run', start: _day(0, 7), min: 30), _hw('hk-lift', kind: 'strength', type: 'strength', start: _day(0, 17))],
        workoutList: [
          CardioWorkout(id: 'hk-run', type: 'running', start: _day(0, 7), end: _day(0, 7).add(const Duration(minutes: 30)), hr: [
            for (var s = 0; s < 1800; s += 5) HrSample(_day(0, 7).add(Duration(seconds: s)), 140),
          ]),
        ],
      );
      c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        catalogProvider.overrideWith((ref) => Stream.value(catalog)),
        cardioHealthSourceProvider.overrideWithValue(health),
        clockProvider.overrideWithValue(() => _now),
      ]);
      c.listen(catalogProvider, (_, _) {});
      c.listen(historyProvider, (_, _) {});
      c.listen(importedSessionsProvider, (_, _) {});
      c.listen(currentCardioSettingsProvider, (_, _) {});
    });
    tearDown(() async {
      c.dispose();
      await db.close();
    });

    BackfillDraft draft(DateTime start, {int sets = 3}) => BackfillDraft(start: start, durationMin: 50, name: 'Push A', exercises: [
          DraftExercise(exerciseId: 'Barbell_Bench_Press_-_Medium_Grip', name: 'Bench press', suggestedWeight: 60, suggestedReps: 8, sets: [
            DraftSet(warmup: true, weight: 40, reps: 10, done: true),
            for (var i = 0; i < sets; i++) DraftSet(warmup: false, weight: 60, reps: 8, effort: 2, done: true),
          ]),
        ]);

    test('a Health workout becomes one imported session with zones and XP, once (idempotent by UUID); strength is never listed', () async {
      final imp = c.read(healthImportProvider);
      expect((await imp.importable()).map((w) => w.id), ['hk-run']);
      final id = await imp.importWorkout((await imp.importable()).single);
      expect(id, isNotNull);
      final rec = (await c.read(importedSessionRepositoryProvider).byId(id!))!;
      expect(rec.row.healthWorkoutId, 'hk-run');
      expect(rec.row.avgHr, closeTo(140, 1));
      expect(rec.row.durationSec, 30 * 60);
      expect(rec.row.xpEarned, greaterThan(0));
      expect(rec.zoneSeconds.values.fold<double>(0, (a, b) => a + b), closeTo(1800, 10));
      expect(await imp.importWorkout(_hw('hk-run', start: _day(0, 7), min: 30)), isNull, reason: 'one import per workout, ever');
      expect((await db.select(db.importedSessions).get()).length, 1);
      expect((await db.select(db.xpEvents).get()).where((e) => e.reason == 'cardio').length, 1, reason: 'XP is paid once');
      expect(await imp.importable(), isEmpty);
    });

    test('Ignore hides one workout only, and Restore brings it back', () async {
      final imp = c.read(healthImportProvider);
      await imp.hide('hk-run');
      expect(await imp.importable(), isEmpty);
      expect((await imp.ignored()).map((w) => w.id), ['hk-run']);
      await imp.restore('hk-run');
      expect((await imp.importable()).map((w) => w.id), ['hk-run']);
    });

    test('a workout logged for a past date counts: dated there, XP there, marked, and nothing is written to Health', () async {
      final s = await c.read(backfillProvider).save(draft(_day(3)));
      expect(s.workingSets, 3);
      expect(s.xpSession, greaterThan(0));
      final row = (await db.select(db.sessions).get()).single;
      expect(row.source, 'logged');
      expect(row.status, 'finished');
      expect(row.startedAt, _day(3));
      expect(row.endedAt, _day(3).add(const Duration(minutes: 50)));
      final xp = (await db.select(db.xpEvents).get()).where((e) => e.reason == 'session').single;
      expect(xp.at, row.endedAt, reason: 'the XP is dated on the day it was earned');
      expect(row.healthSynced, isFalse);
      expect(s.healthSaved, isNull, reason: 'no Health write');
    });

    test('editing the existing workout of a day replaces it (and its XP) instead of adding a second one', () async {
      final svc = c.read(backfillProvider);
      await svc.save(draft(_day(2)));
      final old = (await svc.workoutsOn(_day(2))).single;
      final edit = await svc.draftFromSession(old.id);
      edit.exercises.first.sets.removeLast();
      await svc.save(edit, replace: old.id);
      final rows = await db.select(db.sessions).get();
      expect(rows.length, 1);
      expect(rows.single.id, isNot(old.id));
      expect((await db.select(db.workoutSets).get()).where((s) => !s.isWarmup).length, 2);
      expect((await db.select(db.xpEvents).get()).where((e) => e.sessionId == old.id), isEmpty);
    });
  });
}
