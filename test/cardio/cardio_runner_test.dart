import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/dates.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_live.dart';
import 'package:spotter/features/cardio/data/cardio_plan.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_rewards.dart';
import 'package:spotter/features/cardio/data/engine_moment.dart';
import 'package:spotter/features/cardio/data/imported_providers.dart';
import 'package:spotter/features/cardio/data/imported_session_repository.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/cardio_run.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/schedule.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart' show TimedValue;
import 'package:spotter/features/watch/domain/watch_protocol.dart' show watchLastKey;

import '../support/fake_cardio.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  // A Monday.
  final monday = DateTime(2026, 11, 30, 18);
  late DateTime now;
  late AppDatabase db;
  late ProviderContainer c;
  late FakeCardioHealthSource health;
  final vo2 = <TimedValue>[];
  List<HrSample> Function(DateTime, DateTime)? heart;

  const q = Questionnaire(healthGoals: {HealthGoal.generalHealth}, runAbility: RunAbility.fiveTo15, preferredWeekdays: {1, 3, 5}, equipment: Equipment(treadmill: true, bike: true));

  setUp(() async {
    now = monday;
    heart = null;
    db = AppDatabase(NativeDatabase.memory());
    vo2
      ..clear()
      ..add(TimedValue(monday.subtract(const Duration(days: 9)), monday.subtract(const Duration(days: 9)), 38));
    health = FakeCardioHealthSource(
      vo2Samples: vo2,
      profileValue: CardioProfile(dateOfBirth: DateTime(1996), sex: BiologicalSex.male),
      hrSource: (a, b) => heart?.call(a, b) ?? const [],
    );
    c = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db), cardioHealthSourceProvider.overrideWithValue(health), clockProvider.overrideWithValue(() => now)]);
    for (final ProviderListenable<Object?> p in [importedSessionsProvider, cardioPlanSpecProvider, cardioSettingsProvider, cardioLiveProvider, cardioSnapshotProvider, settingsProvider, historyProvider]) {
      c.listen(p, (_, _) {});
    }
    for (final ProviderListenable<Object?> p in [scheduledSessionsProvider, cardioTodayProvider]) {
      c.listen(p, (_, _) {});
    }
    await c.read(settingsProvider.future);
    await c.read(cardioSnapshotProvider.future);
    await pumpEventQueue();
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  CardioRunner runner() => c.read(cardioRunnerProvider);
  Future<List<ImportedRecord>> rows() => c.read(importedSessionRepositoryProvider).all();
  Future<void> plan([Questionnaire? other]) async {
    await c.read(cardioPlanControllerProvider).create(other ?? q, level: 3, now: now);
    await pumpEventQueue();
  }

  ScheduledSession today() => c.read(cardioTodayProvider).session!;

  /// Does today's session, [share] of it.
  Future<(int, CardioSummary)> doToday({double share = 1}) async {
    final s = today();
    final run = await runner().start(s.session, key: s.session.key);
    now = now.add(Duration(seconds: (run.totalSeconds * share).ceil()));
    final id = (await runner().finish(run.id))!, summary = (await runner().summaryOf(id))!;
    await pumpEventQueue();
    return (id, summary);
  }

  test('today’s session, start to end: stored in the plan, measured from Health, saved there with its type, and rewarded once', () async {
    await plan();
    final s = today();
    heart = (a, b) => [for (var t = a; t.isBefore(b); t = t.add(const Duration(seconds: 5))) HrSample(t, 145)];
    final (id, sum) = await doToday();
    final r = (await rows()).single;
    expect((r.row.planKey, r.row.planWeek, r.row.completionPct, r.row.origin, r.isOwn), (s.session.key, 1, 100, 'phone', true));
    expect(r.row.avgHr, closeTo(145, 1));
    expect(r.zoneSeconds.values.fold<double>(0, (a, b) => a + b), closeTo(r.row.durationSec, 10));
    expect(r.heart, isNotEmpty);
    expect(r.planned!.structure, s.session.structure);
    expect(sum.xp, greaterThan(0));
    expect((sum.streakBefore, sum.streakAfter), (0, 1));
    expect((sum.plan!.weekDone, sum.plan!.weekPlanned, sum.plan!.week), (1, 3, 1));
    expect(sum.achievements.map((a) => a.key), contains('first_import'));
    final w = health.saved.single;
    expect((w['activity'], w['indoor']), (activityOf(s.session.modality), s.session.modality != CardioModality.outdoorRun));
    expect((await rows()).single.row.healthSynced, isTrue);
    expect(c.read(cardioLiveProvider).value, isNull);
    expect((c.read(cardioTodayProvider).session, c.read(cardioTodayProvider).doneToday), (null, true));
    expect(await runner().finish((await rows()).single.row.healthWorkoutId), id, reason: 'a second finish is the same session');
    await runner().settle();
    expect(health.saved, hasLength(1));
    expect(await db.select(db.xpEvents).get(), hasLength(1));
  });

  test('under a minute is thrown away, and half a session keeps the day open', () async {
    await plan();
    final run = await runner().start(today().session, key: today().session.key);
    now = now.add(const Duration(seconds: 40));
    expect(await runner().finish(run.id), isNull);
    expect(await rows(), isEmpty);
    await pumpEventQueue();
    final (_, sum) = await doToday(share: 0.3);
    expect(sum.plan!.weekDone, 0);
    expect(c.read(cardioTodayProvider).session, isNotNull);
    expect(sum.xp, greaterThan(0), reason: 'the minutes still count');
  });

  test('paused at the end: it ended when the pause began', () async {
    final run = await runner().start(easySession(20, CardioModality.bike));
    now = now.add(const Duration(minutes: 10));
    await runner().pause(run.id);
    now = now.add(const Duration(minutes: 50));
    await runner().finish(run.id);
    final r = (await rows()).single;
    expect((r.row.durationSec, r.end.difference(r.start).inMinutes, r.row.planId), (600, 10, null));
  });

  test('a session on the watch: its numbers arrive afterwards, it is saved there and not again here', () async {
    await plan();
    final s = today(), run = buildRun(s.session, c.read(bodyZonesProvider).of(s.session.modality), id: newRunId(), at: now, key: s.session.key);
    now = now.add(const Duration(minutes: 5));
    await runner().startedOnWatch(run);
    await runner().startedOnWatch(run);
    expect((await runner().current())!.byWatch, isTrue);
    now = run.startedAt.add(Duration(seconds: run.totalSeconds));
    final id = (await runner().finish(run.id, at: now, byWatch: true))!;
    expect((await rows()).single.row.avgHr, isNull);
    final summary = runner().summaryOf(id);
    expect(await runner().watchReported(run.id, saved: true, stats: RunStats.fromJson({'avg': 151, 'max': 171, 'kcal': 240, 'metres': 4200, 'zones': [100, 900, 200, 0, 0], 'tgt': 1000, 'in': 800, 'abv': 100, 'hr': [120, 150, 155]})), isTrue);
    final sum = (await summary)!;
    final r = (await rows()).single.row;
    expect((r.avgHr, r.maxHr, r.kcal, r.distanceM, r.inZonePct, r.aboveZonePct, r.origin, r.healthSynced), (151, 171, 240, 4200, 80, 10, 'watch', true));
    expect(health.saved, isEmpty);
    expect(sum.xp, r.xpEarned);
    final last = jsonDecode((await db.getSetting(watchLastKey))!) as Map<String, Object?>;
    expect((last['sid'], last['outcome'], last['rec'], last['xp']), (run.id, 'finished', true, sum.xp));
    expect(await runner().watchReported('c-nobody', saved: true, stats: const RunStats()), isFalse);
  });

  test('a second start ends the first and keeps what was done of it', () async {
    final a = await runner().start(easySession(30, CardioModality.bike));
    now = now.add(const Duration(minutes: 12));
    final b = await runner().start(easySession(20, CardioModality.treadmill));
    expect((await rows()).single.row.healthWorkoutId, a.id);
    expect((await runner().current())!.run.id, b.id);
  });

  test('the whole first week: the week is named complete once, and the week after is fitted to it', () async {
    await plan();
    CardioSummary? last;
    for (final day in [0, 2, 4]) {
      now = monday.add(Duration(days: day));
      c.read(dayTickProvider.notifier).bump();
      await pumpEventQueue();
      final (id, sum) = await doToday();
      await c.read(importedSessionRepositoryProvider).setRating(id, (await rows()).last.rating ?? SessionRating.justRight);
      last = sum;
      expect(sum.plan!.weekComplete, day == 4);
    }
    expect(last!.achievements.map((a) => a.key), contains('plan_week_1'));
    expect(await c.read(cardioReplannerProvider).run(), isFalse, reason: 'the week is not over');
    now = monday.add(const Duration(days: 7));
    c.read(dayTickProvider.notifier).bump();
    await pumpEventQueue();
    expect(await c.read(cardioReplannerProvider).run(), isTrue);
    await pumpEventQueue();
    expect(c.read(cardioPlanSpecProvider).value!.events.single.fromWeek, 2);
    expect(await c.read(cardioReplannerProvider).run(), isFalse, reason: 'once a week');
    expect(c.read(scheduledSessionsProvider).where((s) => s.done), hasLength(3), reason: 'what was done stays done');
  });

  test('other days: the plan goes on where it is, with what was done', () async {
    await plan();
    await doToday();
    final spec = c.read(cardioPlanSpecProvider).value!;
    await c.read(cardioPlanControllerProvider).adjust(spec, q.copyWith(preferredWeekdays: {2, 4, 6}));
    await pumpEventQueue();
    final all = c.read(scheduledSessionsProvider);
    expect(all.where((s) => s.done), hasLength(1));
    expect(all.where((s) => s.session.week == 2).map((s) => s.date.weekday), [2, 4, 6]);
    expect(c.read(cardioPlanSpecProvider).value!.id, spec.id);
  });

  test('a missed day stays open until Sunday, can be skipped, and is gone the week after', () async {
    await plan();
    final key = today().session.key;
    now = monday.add(const Duration(days: 1));
    c.read(dayTickProvider.notifier).bump();
    await pumpEventQueue();
    expect(c.read(cardioTodayProvider).open.map((s) => s.session.key), [key]);
    await c.read(cardioSettingsControllerProvider).skipSession(key);
    await pumpEventQueue();
    expect(c.read(cardioTodayProvider).open, isEmpty);
    now = addDays(monday, 7);
    c.read(dayTickProvider.notifier).bump();
    await pumpEventQueue();
    expect(c.read(cardioTodayProvider).open, isEmpty);
    expect(c.read(cardioTodayProvider).session!.session.week, 2);
  });

  test('ending the plan keeps the sessions; a new plan does not count the old one’s', () async {
    await plan();
    await doToday();
    await c.read(cardioPlanControllerProvider).end();
    await pumpEventQueue();
    expect(c.read(cardioPlanProvider), isNull);
    expect(await rows(), hasLength(1));
    now = now.add(const Duration(minutes: 1));
    await plan();
    expect(c.read(scheduledSessionsProvider).where((s) => s.done), isEmpty);
  });

  test('the app was closed right after the end: the reward and the place in Health are caught up with', () async {
    health.canSave = false;
    final run = await runner().start(easySession(20, CardioModality.elliptical));
    now = now.add(const Duration(minutes: 20));
    final id = (await runner().finish(run.id))!;
    await runner().summaryOf(id);
    await pumpEventQueue();
    expect((await rows()).single.row.healthSynced, isFalse);
    health.canSave = true;
    final again = CardioRunner(_refOf(c));
    await again.settle();
    expect((health.saved.single['activity'], (await rows()).single.row.healthSynced), ('elliptical', true));
  });

  test('the effort goes to Health with the session', () async {
    heart = (a, b) => [for (var t = a; t.isBefore(b); t = t.add(const Duration(seconds: 5))) HrSample(t, 185)];
    var run = await runner().start(easySession(30, CardioModality.bike));
    now = now.add(const Duration(minutes: 30));
    await runner().summaryOf((await runner().finish(run.id))!);
    await pumpEventQueue();
    heart = null;
    run = await runner().start(easySession(30, CardioModality.bike));
    now = now.add(const Duration(minutes: 30));
    await runner().summaryOf((await runner().finish(run.id))!);
    await pumpEventQueue();
    expect(health.saved.map((w) => w['effort']), [greaterThanOrEqualTo(8), inInclusiveRange(3, 4)]);
  });

  test('a VO2 max that came during the session: its rank-up is found at the end, and stays until it was shown', () async {
    final moment = c.read(engineMomentProvider);
    expect((await moment.check()).up, isNull, reason: 'the first rank is only noted');
    final run = await runner().start(easySession(20, CardioModality.outdoorRun));
    now = now.add(const Duration(minutes: 20));
    vo2.add(TimedValue(now, now, 50));
    final sum = (await runner().summaryOf((await runner().finish(run.id))!))!;
    final (from, to) = sum.rankUp!;
    expect(to.ordinal, greaterThan(from.ordinal));
    expect((await moment.check()).up, isNotNull, reason: 'nobody has seen it');
    await moment.shown(to);
    expect((await moment.check()).up, isNull);
  });

  test('a VO2 max that came after the session is found the next time somebody looks', () async {
    final moment = c.read(engineMomentProvider);
    await moment.check();
    final run = await runner().start(easySession(20, CardioModality.outdoorRun));
    now = now.add(const Duration(minutes: 20));
    expect((await runner().summaryOf((await runner().finish(run.id))!))!.rankUp, isNull);
    vo2.add(TimedValue(now, now, 50));
    expect((await moment.check()).up, isNotNull);
  });

  test('the kinds of session', () => expect(easySession(20, CardioModality.bike).type, SessionType.steadyMachine));
}

final _refProvider = Provider<Ref>((ref) => ref);
Ref _refOf(ProviderContainer c) => c.read(_refProvider);
