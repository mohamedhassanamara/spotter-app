import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_history_providers.dart';
import 'package:spotter/features/cardio/data/cardio_lift_providers.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_snapshot.dart';
import 'package:spotter/features/cardio/data/health_access.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart' show HrSample;
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/schedule.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/features/gamification/domain/streaks.dart';
import 'package:spotter/features/health_import/data/health_import_service.dart';
import 'package:spotter/features/health_import/domain/health_import.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart' show TimedValue;
import 'package:spotter/features/watch/domain/watch_state.dart';
import 'package:spotter/features/workout/data/backfill_service.dart';
import 'package:spotter/features/workout/domain/backfill_draft.dart';

final _now = DateTime(2026, 11, 9, 20);
DateTime _day(int ago, [int hour = 18]) => DateTime(2026, 11, 9 - ago, hour);

HealthWorkout _hw(String id, {String kind = 'strength', String type = 'strength', DateTime? start, int min = 50, String source = 'com.apple.health.watch'}) =>
    HealthWorkout(id: id, type: type, label: kind == 'strength' ? 'Traditional Strength Training' : 'Running', kind: kind, start: start ?? _day(0, 17), end: (start ?? _day(0, 17)).add(Duration(minutes: min)), avgHr: 121, kcal: 300, source: source);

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

  group('no permission or sync state is a dead end', () {
    test('Watch states each offer a way forward, and phone-only is always there', () {
      WatchStateInfo s({bool supported = true, bool paired = true, bool app = true, bool reach = true, bool synced = true}) =>
          describeWatchState(supported: supported, paired: paired, appInstalled: app, reachable: reach, everSynced: synced);
      expect(s(supported: false).fixes, contains(WatchFix.phoneOnly));
      expect(s(paired: false).fixes, contains(WatchFix.phoneOnly));
      expect(s(app: false).fixes, containsAll([WatchFix.install, WatchFix.phoneOnly]));
      expect(s(synced: false).fixes, containsAll([WatchFix.sync, WatchFix.phoneOnly]));
      expect(s(reach: false).fixes, containsAll([WatchFix.sync, WatchFix.phoneOnly]));
      expect(s().fixes, contains(WatchFix.sync));
      for (final st in [s(supported: false), s(paired: false), s(app: false), s(synced: false), s(reach: false), s()]) {
        expect(st.fixes, isNotEmpty, reason: st.text);
        expect(st.text, isNotEmpty);
      }
    });

    test('a failed sync offers retry, install (when needed) and phone-only; a session can start whatever the Watch says', () {
      expect(fixesAfterFailedSync(appInstalled: true), [WatchFix.sync, WatchFix.phoneOnly]);
      expect(fixesAfterFailedSync(appInstalled: false), [WatchFix.sync, WatchFix.install, WatchFix.phoneOnly]);
      expect(watchReadyForSession(appInstalled: false, everSynced: false), isFalse);
      expect(watchReadyForSession(appInstalled: true, everSynced: true), isTrue);
    });
  });

  group('Health workouts: linking, idempotency, import', () {
    test('only unlinked workouts of the last 14 days, not ones Spotter wrote, not hidden', () {
      final links = HealthLinks()..link('linked', const HealthLink(kind: 'strength', id: 1));
      final list = unlinkedWorkouts(
        [
          _hw('new'),
          _hw('linked'),
          _hw('mine', source: 'com.hassan.spotter'),
          _hw('old', start: _day(20)),
          _hw('hidden'),
          _hw('older', start: _day(5)),
        ],
        links,
        now: _now,
        ownSources: spotterBundleIds,
        hidden: {'hidden'},
      );
      expect(list.map((w) => w.id), ['new', 'older'], reason: 'newest first');
    });

    test('a Health workout links once', () {
      final l = HealthLinks();
      expect(l.link('a', const HealthLink(kind: 'cardio', id: 3)), isTrue);
      expect(l.link('a', const HealthLink(kind: 'cardio', id: 4)), isFalse);
      expect(l.of('a')!.id, 3);
      expect(HealthLinks.decode(l.encode()).of('a')!.id, 3);
      expect(HealthLinks.decode('garbage').uuids, isEmpty);
    });

    test('a Health cardio workout matches the planned session of its day when the machine fits', () {
      PlannedSession p(CardioModality m) => PlannedSession(week: 2, dayOffset: 1, weekday: 1, type: SessionType.easy, modality: m, why: 'x', blocks: const [
            StepBlock([SessionStep(StepKind.steady, 1800, 2, 'steady')]),
          ]);
      final today = DateTime(2026, 11, 9);
      final schedule = [
        ScheduledSession(session: p(CardioModality.bike), date: today, nominal: today),
        ScheduledSession(session: p(CardioModality.outdoorRun), date: today.add(const Duration(days: 1)), nominal: today),
      ];
      final run = _hw('r', kind: 'cardio', type: 'running');
      expect(matchPlanned(run, schedule), isNull, reason: 'today is a bike session');
      final bike = _hw('b', kind: 'cardio', type: 'cycling');
      expect(matchPlanned(bike, schedule)?.session.modality, CardioModality.bike);
      expect(matchPlanned(_hw('s'), schedule), isNull, reason: 'strength is not cardio');
      final done = [ScheduledSession(session: p(CardioModality.bike), date: today, nominal: today, done: true)];
      expect(matchPlanned(bike, done), isNull, reason: 'a session already done is not matched twice');
      expect(matchPlanned(_hw('o', kind: 'cardio', type: 'other'), schedule)?.session.modality, CardioModality.bike);
    });

    group('with a database', () {
      late AppDatabase db;
      late ProviderContainer c;
      late Map<String, ExerciseInfo> catalog;
      late FakeCardioHealthSource health;
      late List<HealthWorkout> healthList;

      setUp(() async {
        db = AppDatabase(NativeDatabase.memory());
        final ex = ExerciseRepository(db);
        await ex.ensureSeeded(
          jsonOverride: File('assets/exercises.json').readAsStringSync(),
          extraJsonOverride: File('assets/extra_exercises.json').readAsStringSync(),
          sourcesJsonOverride: File('assets/library_sources.json').readAsStringSync(),
        );
        catalog = await ex.watchCatalog().first;
        healthList = [_hw('hk-run', kind: 'cardio', type: 'running', start: _day(0, 7), min: 30)];
        health = FakeCardioHealthSource(
          profileValue: CardioProfile(dateOfBirth: DateTime(1996, 1, 1), sex: BiologicalSex.male),
          healthWorkouts: healthList,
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
        c.listen(scheduledSessionsProvider, (_, _) {});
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

      test('the streak is recomputed from the dates: a past workout bridges a broken run, a second one the same day changes nothing', () async {
        final svc = c.read(backfillProvider);
        await svc.save(draft(_day(5)));
        final todays = await svc.save(draft(_day(0, 8)));
        expect(todays.streakAfter, 1);
        final bridged = await svc.save(draft(_day(3)));
        expect(bridged.streakBefore, 1);
        expect(bridged.streakAfter, 6, reason: 'workouts on days 5, 3 and 0 with at most two rest days between them are one 6-day run now');
        final again = await svc.save(draft(_day(3, 9)));
        expect(again.streakAfter, 6);
        const calc = DayStreakCalculator();
        final starts = [for (final s in await db.select(db.sessions).get()) s.startedAt];
        expect(calc.compute(workoutStarts: starts, now: _now).days, 6);
        expect(calc.compute(workoutStarts: [...starts, _day(4)], now: _now).days, 6, reason: 'filling a rest day changes nothing');
        expect(calc.compute(workoutStarts: [for (final s in starts) if (s.day != _day(5).day) s], now: _now).days, 4, reason: 'without the earliest day the run starts at day 3');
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

      test('a Health strength workout links to a Spotter workout once, takes its time, and is no longer offered', () async {
        final svc = c.read(backfillProvider);
        await svc.save(draft(_day(0, 9)));
        final session = (await db.select(db.sessions).get()).single;
        final hk = _hw('hk-strength', start: _day(0, 17), min: 52);
        healthList.add(hk);
        final imp = c.read(healthImportProvider);
        expect((await imp.unlinked()).map((w) => w.id), contains('hk-strength'));
        expect(await imp.linkStrength(hk, session.id), isTrue);
        expect(await imp.linkStrength(hk, session.id), isFalse, reason: 'linked once, never duplicated');
        final after = (await db.select(db.sessions).get()).single;
        expect(after.startedAt, hk.start);
        expect(after.endedAt, hk.end);
        expect((await imp.unlinked()).map((w) => w.id), isNot(contains('hk-strength')));
        expect(await db.getSetting('session_health:${session.id}'), contains('"avgHr":121'));
      });

      test('a Health cardio workout becomes a finished session with results, once', () async {
        final imp = c.read(healthImportProvider);
        final hk = (await imp.unlinked()).single;
        final id = await imp.importCardio(hk);
        expect(id, isNotNull);
        final rec = (await c.read(cardioSessionRepositoryProvider).byId(id!))!;
        expect(rec.finished, isTrue);
        expect(rec.row.source, 'health');
        expect(rec.row.healthWorkoutId, 'hk-run');
        expect(rec.row.avgHr, closeTo(140, 1), reason: 'the results pipeline ran on the workout\'s heart rate');
        expect(rec.row.completionPct, 100);
        expect(await imp.importCardio(hk), isNull, reason: 'idempotent');
        expect((await db.select(db.cardioSessions).get()).length, 1);
        expect((await imp.unlinked()), isEmpty);
      });
    });
  });
}
