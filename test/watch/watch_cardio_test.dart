import 'dart:convert';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_history_providers.dart';
import 'package:spotter/features/cardio/data/cardio_lift_providers.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/intensity_options.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/schedule.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/features/cardio/domain/zones.dart';
import 'package:spotter/features/watch/data/watch_cardio_merge.dart';
import 'package:spotter/features/watch/data/watch_link.dart';
import 'package:spotter/features/watch/data/watch_providers.dart';
import 'package:spotter/features/watch/domain/watch_cardio.dart';
import 'package:spotter/features/watch/domain/watch_schema.dart';

const _eq = Equipment(outdoor: true, treadmill: true, bike: true, stairMachine: true, elliptical: true);
final _monday = DateTime(2026, 11, 9);
final _q = Questionnaire(healthGoals: const {HealthGoal.generalHealth}, runAbility: RunAbility.fiveTo15, preferredWeekdays: {1, 3, 5}, equipment: _eq);
final _plan = generatePlan(PlanInput(questionnaire: _q, level: 5, start: _monday));
final _zones = HrZones.compute(restingHr: 60, maxHr: 190);

Map<String, Object?> _payload(DateTime today, {Map<String, DateTime> done = const {}, Set<String> skipped = const {}}) {
  final sched = scheduleSessions(_plan, today: today, completed: done, skippedKeys: skipped);
  return cardioSnapshotJson(
    plan: _plan,
    scheduled: sched,
    today: today,
    goal: 'Goal: general health',
    optionsFor: (s) => buildIntensityOptions(s.session, const IntensityContext()),
    runZones: _zones,
    bikeZones: HrZones.compute(restingHr: 60, maxHr: 190, offsetBpm: 8),
    machines: [CardioModality.treadmill, CardioModality.bike],
    restingHr: 60,
    maxHr: 190,
    readinessBand: 'yellow',
    readinessScore: 58,
    readinessAt: today,
  );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the cardio part of the sync payload', () {
    test('the whole week, Monday to Sunday, with the states and the three variants of each session', () {
      final wed = DateTime(2026, 11, 11);
      final p = _payload(wed);
      final days = (p['days']! as List).cast<Map<String, Object?>>();
      expect(days.length, 7);
      expect(days.map((d) => d['weekday']), [1, 2, 3, 4, 5, 6, 7]);
      expect(days.map((d) => d['status']), ['missed', 'rest', 'planned', 'rest', 'planned', 'rest', 'rest']);
      expect(p['todayKey'], (days[2]['session']! as Map)['key']);
      final today = days[2]['session']! as Map<String, Object?>;
      final variants = (today['variants']! as List).cast<Map<String, Object?>>();
      expect(variants.map((v) => v['id']), containsAll(['planned', 'push']));
      expect((today['recommended']! as Map)['variant'], isIn(['planned', 'optimized']));
      for (final v in variants) {
        expect(v['blocks'], isNotEmpty);
        expect((v['blocks']! as List).first, containsPair('reps', 1));
      }
      final plan = p['plan']! as Map<String, Object?>;
      expect(plan['week'], 1);
      expect(plan['weeks'], _plan.weeks.length);
      expect(plan['weekPlanned'], 3);
      expect((p['zones']! as Map)['run'], hasLength(5));
      int low(String k) => (((p['zones']! as Map)[k]! as List).first as Map)['low']! as int;
      expect(low('bike'), lessThan(low('run')), reason: 'the bike sits lower');
      expect(p['machines'], ['treadmill', 'bike']);
      expect((p['readiness']! as Map)['band'], 'yellow');
      expect(() => jsonEncode(p), returnsNormally);
      expect(jsonEncode(p).length, lessThan(60000), reason: 'small and text only');
    });

    test('done, moved, skipped and missed all travel: a missed session stays available, a moved one points at its new day', () {
      final fri = DateTime(2026, 11, 13);
      final mon = _plan.weeks.first.sessions[0], wed = _plan.weeks.first.sessions[1];
      final p = _payload(fri, done: {mon.key: DateTime(2026, 11, 12)}, skipped: {wed.key});
      final days = (p['days']! as List).cast<Map<String, Object?>>();
      expect(days[0]['status'], 'moved');
      expect(days[0]['movedTo'], '2026-11-12');
      expect(days[2]['status'], 'skipped');
      expect(days[4]['status'], 'planned');
      final p2 = _payload(DateTime(2026, 11, 12));
      expect(((p2['days']! as List)[0] as Map)['status'], 'missed');
      expect(((p2['days']! as List)[0] as Map)['session'], isNotNull, reason: 'a missed session keeps its variants: it can be started on the Watch');
    });

    test('the plan header counts progress across the whole plan', () {
      final done = {for (final s in _plan.weeks.first.sessions) s.key: _monday};
      final p = _payload(DateTime(2026, 11, 11), done: done);
      final plan = p['plan']! as Map<String, Object?>;
      expect(plan['done'], 3);
      expect(plan['weekDone'], 3);
      expect(plan['minutes'], greaterThan(0));
    });
  });

  group('a cardio session done on the Watch', () {
    test('parses the result, the skip and the discard; refuses what it cannot read', () {
      final r = WatchCardioResult.parse(jsonEncode({
        'schema': kWatchSchema,
        'kind': 'cardio',
        'uuid': 'c1',
        'key': 'w1-d0',
        'modality': 'bike',
        'variant': 'push',
        'startedAt': 1000,
        'endedAt': 601000,
        'elapsed': 600,
        'rating': 'justRight',
        'hr': [
          [1000, 120],
          [6000, 140]
        ],
        'levels': [
          [30, 6]
        ],
      }))!;
      expect(r.variant, 'push');
      expect(r.rating, 'justRight');
      expect(r.hr.length, 2);
      expect(r.levelMarks.single.level, 6);
      expect(WatchCardioResult.skippedKey('{"kind":"cardioSkip","key":"w1-d2"}'), 'w1-d2');
      expect(WatchCardioResult.discardedUuid('{"kind":"cardio","uuid":"x","discarded":true}'), 'x');
      expect(WatchCardioResult.parse('{"kind":"strength"}'), isNull);
      expect(WatchCardioResult.parse('{"kind":"cardio","schema":99,"uuid":"a","key":"k","startedAt":1,"endedAt":2}'), isNull);
    });

    group('merged into the phone', () {
      late AppDatabase db;
      late ProviderContainer c;
      late FakeWatchLink link;
      final today = DateTime(2026, 11, 11, 18);

      setUp(() async {
        db = AppDatabase(NativeDatabase.memory());
        await db.putSetting(CardioPlanSpec.kQuestionnaire, _q.encode());
        await db.putSetting(CardioPlanSpec.kLevel, '5');
        await db.putSetting(CardioPlanSpec.kStart, _monday.toIso8601String());
        link = FakeWatchLink();
        c = ProviderContainer(overrides: [
          databaseProvider.overrideWithValue(db),
          watchLinkProvider.overrideWithValue(link),
          clockProvider.overrideWithValue(() => today),
          cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource(profileValue: CardioProfile(dateOfBirth: DateTime(1996, 1, 1), sex: BiologicalSex.male))),
        ]);
        c.listen(cardioPlanSpecProvider, (_, _) {});
        c.listen(cardioPlanProvider, (_, _) {});
        c.listen(scheduledSessionsProvider, (_, _) {});
        c.listen(currentCardioSettingsProvider, (_, _) {});
        c.listen(finishedCardioRecordsProvider, (_, _) {});
        await c.read(cardioPlanSpecProvider.future);
        await c.read(finishedCardioRecordsProvider.future);
      });
      tearDown(() async {
        c.dispose();
        await db.close();
      });

      String result({String uuid = 'c1', required String key, String rating = 'easy', String variant = 'push'}) {
        final start = DateTime(2026, 11, 11, 17).millisecondsSinceEpoch;
        return jsonEncode({
          'schema': kWatchSchema,
          'kind': 'cardio',
          'uuid': uuid,
          'key': key,
          'modality': 'treadmill',
          'variant': variant,
          'startedAt': start,
          'endedAt': start + 30 * 60000,
          'elapsed': 1800,
          'hkWorkoutUuid': 'HK-$uuid',
          'rating': rating,
          'hr': [for (var s = 0; s < 1800; s += 5) [start + s * 1000, 135]],
        });
      }

      test('it completes the original planned session (done on another day), with the option and the rating, once', () async {
        final monday = _plan.weeks.first.sessions.first;
        final r = WatchCardioResult.parse(result(key: monday.key))!;
        final (id, isNew) = await c.read(watchCardioMergeProvider).merge(r);
        expect(isNew, isTrue);
        final rec = (await c.read(cardioSessionRepositoryProvider).byId(id))!;
        expect(rec.finished, isTrue);
        expect(rec.row.source, 'watch');
        expect(rec.row.planKey, monday.key, reason: 'the planned session it completes');
        expect(rec.intensity, Intensity.push);
        expect(rec.rating?.name, 'easy');
        expect(rec.row.avgHr, closeTo(135, 1));
        expect(rec.row.healthWorkoutId, 'HK-c1');
        // The plan shows Monday's session as done on Wednesday; it is no longer open.
        final s = c.read(scheduledSessionsProvider).firstWhere((x) => x.session.key == monday.key);
        expect(s.done, isTrue);
        expect(s.movedAway, isTrue);
        // Delivered twice: nothing doubles.
        final again = await c.read(watchCardioMergeProvider).merge(r);
        expect(again.$2, isFalse);
        expect(again.$1, id);
        expect((await db.select(db.cardioSessions).get()).length, 1);
      });

      test('the inbox merges it, remembers the skipped session, and hands the results screen to the app', () async {
        final first = _plan.weeks.first.sessions;
        link.inbox
          ..add((id: 'c1', json: result(key: first[0].key)))
          ..add((id: 'skip1', json: jsonEncode({'schema': kWatchSchema, 'kind': 'cardioSkip', 'key': first[1].key})));
        await c.read(watchInboxProvider).drain();
        expect(link.acked, containsAll(['c1', 'skip1']));
        expect(c.read(pendingCardioAfterProvider), isNotNull);
        await Future<void>.delayed(const Duration(milliseconds: 100)); // the settings stream catches up
        final sched = c.read(scheduledSessionsProvider);
        expect(sched.firstWhere((x) => x.session.key == first[1].key).statusOn(today), PlanStatus.skipped);
        expect(sched.firstWhere((x) => x.session.key == first[0].key).done, isTrue);
      });
    });
  });
}
