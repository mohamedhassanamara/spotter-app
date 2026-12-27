// The iPhone's side of the Watch link, against a Watch that is a list of messages: what is sent, what a command does to the workout, what
// happens when messages come twice, late or while another workout runs, and who saves to Apple Health.
import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/notifications/notification_service.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_live.dart';
import 'package:spotter/features/cardio/data/cardio_plan.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/cardio_run.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/watch/data/watch_channel.dart';
import 'package:spotter/features/watch/data/watch_records.dart';
import 'package:spotter/features/watch/data/watch_sync.dart';
import 'package:spotter/features/watch/domain/watch_protocol.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/data/workout_finisher.dart';
import 'package:spotter/features/workout/presentation/workout_actions.dart';

import '../support/fake_cardio.dart';
import '../support/fake_health.dart';
import '../support/library_ids.dart';

class _Quiet extends NotificationService {
  @override
  Future<void> init() async {}
  @override
  Future<void> scheduleRestDone(DateTime at, {String body = ''}) async {}
  @override
  Future<void> cancelRest() async {}
  @override
  Future<void> scheduleStreakReminder(DateTime at, {required String body}) async {}
  @override
  Future<void> cancelStreakReminder() async {}
}

class _Watch implements WatchChannel {
  final _events = StreamController<Map<String, Object?>>.broadcast();
  final box = <String>[];
  final sent = <Map<String, Object?>>[];
  Map<String, Object?>? plan;
  String? launchedFor;
  int launches = 0, _seq = 0;

  @override
  Stream<Map<String, Object?>> get events => _events.stream;
  @override
  Future<WatchStatus> status() async => const WatchStatus(supported: true, paired: true, installed: true, reachable: true);
  @override
  Future<void> push(String live, String? plan) async {
    sent.add((jsonDecode(live) as Map).cast<String, Object?>());
    if (plan != null) this.plan = (jsonDecode(plan) as Map).cast<String, Object?>();
  }

  @override
  Future<List<String>> inbox() async => [...box];
  @override
  Future<void> ack(List<String> ids) async => box.removeWhere((j) => ids.any((id) => j.contains('"id":"$id"')));
  @override
  Future<bool> launch({String? activity, bool indoor = true}) async {
    launches++;
    launchedFor = activity;
    return true;
  }

  final saved = <Map<String, Object?>>[];
  bool canSave = true;
  @override
  Future<bool> save(Map<String, Object?> workout) async {
    if (canSave) saved.add(workout);
    return canSave;
  }

  Map<String, Object?> command(String op, DateTime at, Map<String, Object?> data) => {'id': 'c${++_seq}', 'seq': _seq, 'op': op, 'at': at.millisecondsSinceEpoch, ...data};
  void put(Map<String, Object?> c) => box.add(jsonEncode(c));
}

class _Health extends FakeHealthDataSource {
  final written = <String?>[];
  @override
  Future<bool> writeStrengthWorkout({required DateTime start, required DateTime end, String? title}) async {
    written.add(title);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  var now = DateTime(2026, 12, 1, 18);
  late AppDatabase db;
  late ProviderContainer c;
  late _Watch watch;
  late _Health health;
  late FakeCardioHealthSource cardioHealth;
  late WatchSync sync;
  late int routine;

  setUp(() async {
    now = DateTime(2026, 12, 1, 18);
    db = AppDatabase(NativeDatabase.memory());
    watch = _Watch();
    health = _Health();
    cardioHealth = FakeCardioHealthSource(profileValue: CardioProfile(dateOfBirth: DateTime(1996), sex: BiologicalSex.male));
    final exercises = ExerciseRepository(db);
    await exercises.ensureSeeded();
    final catalog = await exercises.watchCatalog().first;
    final routines = RoutineRepository(db);
    routine = await routines.create('Arms');
    await routines.addExercise(routine, catalog[v2('Barbell_Curl')]!, const SettingsModel());
    await routines.addExercise(routine, catalog[v2('Triceps_Pushdown')]!, const SettingsModel());
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      watchChannelProvider.overrideWithValue(watch),
      healthSourceProvider.overrideWithValue(health),
      cardioHealthSourceProvider.overrideWithValue(cardioHealth),
      notificationServiceProvider.overrideWithValue(_Quiet()),
      clockProvider.overrideWithValue(() => now),
    ]);
    sync = c.read(watchSyncProvider)..start();
    await c.read(settingsProvider.future);
    await c.read(routinesProvider.future);
    await c.read(catalogProvider.future);
    await c.read(historyProvider.future);
    await c.read(gymEquipmentProvider.future);
    await pumpEventQueue();
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  Future<ActiveSession?> active() => c.read(sessionRepositoryProvider).loadActive();
  Future<List<WorkoutSet>> sets() => (db.select(db.workoutSets)..orderBy([(t) => OrderingTerm.asc(t.sessionExerciseId), (t) => OrderingTerm.asc(t.position)])).get();
  Future<void> does(String op, [Map<String, Object?> data = const {}]) async {
    watch.put(watch.command(op, now, data));
    await sync.drain();
    await pumpEventQueue();
  }

  Future<ActiveSession> startHere() async {
    final r = (await c.read(routinesProvider.future)).single;
    await prepareWorkout(c.read, routine: r);
    await pumpEventQueue();
    return (await active())!;
  }

  List<Map<String, Object?>> exercisesOf(Map<String, Object?> session) => (session['exercises']! as List).map((e) => (e as Map).cast<String, Object?>()).toList();
  List<Map<String, Object?>> setsOf(Map<String, Object?> exercise) => (exercise['sets']! as List).map((e) => (e as Map).cast<String, Object?>()).toList();

  test('a routine planned for the Watch is the workout Start would make, and planning leaves nothing behind', () async {
    final plan = await sync.buildPlan();
    expect(await db.select(db.sessions).get(), isEmpty);
    expect(await db.select(db.workoutSets).get(), isEmpty);
    final r = ((plan['routines']! as List).single as Map).cast<String, Object?>();
    expect(plan['next'], routine);
    final s = await startHere(), live = (await sync.buildLive())['active']! as Map<String, Object?>;
    for (var i = 0; i < s.exercises.length; i++) {
      final planned = setsOf(exercisesOf(r)[i]), real = setsOf(exercisesOf(live)[i]);
      expect(planned.length, real.length);
      for (var j = 0; j < real.length; j++) {
        expect(planned[j]..remove('k'), real[j]..remove('k'), reason: 'set $j of exercise $i, apart from its id');
      }
    }
    final names = {for (final e in exercisesOf(r)) for (final x in setsOf(e)) x['a']};
    expect(names.length, s.exercises.expand((e) => e.sets).length, reason: 'every set has a name of its own');
  });

  test('a workout done entirely on the Watch arrives whole: start time, sets, effort, rest, end', () async {
    final start = now;
    watch.put(watch.command('start', start, {'client': 'w1', 'routine': routine, 'name': 'Arms'}));
    watch.put(watch.command('log', start.add(const Duration(minutes: 2)), {'sid': 'w1', 'set': 'r1:s1', 'ex': 'r1', 'w': 30.0, 'r': 11, 'e': 1}));
    watch.put(watch.command('log', start.add(const Duration(minutes: 5)), {'sid': 'w1', 'set': 'r1:s2', 'ex': 'r1', 'w': 30.0, 'r': 10, 'e': 0}));
    watch.put(watch.command('finish', start.add(const Duration(minutes: 40)), {'sid': 'w1', 'rec': true}));
    now = now.add(const Duration(hours: 2)); // The iPhone hears of it much later.
    var summaries = 0;
    sync.onFinishedOnWatch = () => summaries++;
    await sync.drain();
    final s = (await db.select(db.sessions).get()).single;
    expect(s.status, 'finished');
    expect(s.startedAt, start);
    expect(s.endedAt, start.add(const Duration(minutes: 40)));
    final done = (await sets()).where((x) => x.completed).toList();
    expect([for (final x in done) (x.weight, x.reps, x.rpe)], [(30.0, 11, 9.0), (30.0, 10, 10.0)]);
    expect(done.first.completedAt, start.add(const Duration(minutes: 2)));
    expect(c.read(settingsProvider).value!.restEndsAt, isNull, reason: 'no rest from two hours ago starts now');
    expect(summaries, 1);
    expect(health.written, isEmpty, reason: 'the Watch saves this one');
    expect(watch.box, isEmpty);
  });

  test('the same message twice counts once', () async {
    final s = await startHere(), id = s.exercises.first.sets.firstWhere((x) => !x.isWarmup).id;
    final add = watch.command('addSet', now, {'sid': '${s.session.id}', 'ex': '${s.exercises.first.row.id}'});
    watch.put(add);
    await sync.drain();
    final n = (await sets()).length;
    watch.put(add);
    await sync.drain();
    expect((await sets()).length, n);
    expect(watch.sent.last['acked'], contains(add['id']));
    expect(id, isNotNull);
  });

  test('a set logged on the Watch starts the rest, and correcting, undoing, longer and skip all reach the iPhone', () async {
    final s = await startHere(), sid = '${s.session.id}', set = s.exercises.first.sets.firstWhere((x) => !x.isWarmup);
    await does('log', {'sid': sid, 'set': '${set.id}', 'w': 25.0, 'r': 12, 'e': 2});
    final end = c.read(settingsProvider).value!.restEndsAt!;
    expect(end.isAfter(now), isTrue);
    final live = (await sync.buildLive())['active']! as Map<String, Object?>;
    expect(live['restEnd'], end.millisecondsSinceEpoch);
    await does('rest', {'sid': sid, 'by': 15});
    expect(c.read(settingsProvider).value!.restEndsAt, end.add(const Duration(seconds: 15)));
    await does('edit', {'sid': sid, 'set': '${set.id}', 'w': 25.0, 'r': 11, 'e': 0});
    final edited = (await sets()).firstWhere((x) => x.id == set.id);
    expect((edited.reps, edited.rpe, edited.completed), (11, 10.0, true));
    await does('skipRest', {'sid': sid});
    expect(c.read(settingsProvider).value!.restEndsAt, isNull);
    await does('unlog', {'sid': sid, 'set': '${set.id}'});
    expect((await sets()).firstWhere((x) => x.id == set.id).completed, isFalse);
  });

  test('a workout on the iPhone with sets in it is never pushed aside; the one from the Watch waits for it', () async {
    final s = await startHere(), set = s.exercises.first.sets.firstWhere((x) => !x.isWarmup);
    await does('log', {'sid': '${s.session.id}', 'set': '${set.id}', 'w': 25.0, 'r': 12, 'e': 2});
    await does('start', {'client': 'w2', 'routine': routine, 'name': 'Arms'});
    await does('log', {'sid': 'w2', 'set': 'r1:s1', 'ex': 'r1', 'w': 20.0, 'r': 12, 'e': 2});
    expect((await active())!.session.id, s.session.id);
    expect(watch.box, hasLength(2), reason: 'kept until its turn');
    await c.read(workoutFinisherProvider).finish((await active())!);
    await pumpEventQueue();
    await sync.drain();
    final next = (await active())!;
    expect(next.session.id, isNot(s.session.id));
    expect(next.exercises.expand((e) => e.sets).where((x) => x.completed), hasLength(1));
  });

  test('an untouched workout on the iPhone gives way to the one started on the Watch', () async {
    final s = await startHere();
    await does('start', {'client': 'w3', 'routine': routine, 'name': 'Arms'});
    expect((await active())!.session.id, isNot(s.session.id));
    expect(await db.select(db.sessions).get(), hasLength(1));
  });

  test('a set of an exercise that left the routine in the meantime is kept', () async {
    await does('start', {'client': 'w4', 'routine': routine, 'name': 'Arms'});
    await does('log', {'sid': 'w4', 'set': 'r99:s1', 'ex': 'r99', 'x': v2('Leg_Press'), 'w': 100.0, 'r': 10, 'e': 2});
    final s = (await active())!, added = s.exercises.last;
    expect(added.row.exerciseId, v2('Leg_Press'));
    expect((added.sets.single.weight, added.sets.single.reps, added.sets.single.completed), (100.0, 10, true));
  });

  test('exactly one of the two saves to Apple Health', () async {
    Future<void> workout({required bool recording}) async {
      final s = await startHere(), set = s.exercises.first.sets.firstWhere((x) => !x.isWarmup), sid = '${s.session.id}';
      if (recording) await does('recording', {'sid': sid});
      await does('log', {'sid': sid, 'set': '${set.id}', 'w': 25.0, 'r': 12, 'e': 2});
      await c.read(workoutFinisherProvider).finish((await active())!);
      await pumpEventQueue();
    }

    Future<Map<String, Object?>> last() async => (await sync.buildLive())['last']! as Map<String, Object?>;

    await workout(recording: false);
    expect(health.written, hasLength(1));
    expect((await last())['rec'], isFalse);

    now = now.add(const Duration(days: 1));
    await workout(recording: true);
    expect(health.written, hasLength(1), reason: 'left to the Watch');
    expect((await last())['rec'], isTrue);
    final id = (await db.select(db.sessions).get()).last.id;
    await does('record', {'sid': '$id', 'saved': true, 'avg': 120, 'max': 155, 'kcal': 240, 'secs': 1800, 'hr': [100, 0, 155], 'zones': [60, 600, 300, 0, 0]});
    expect(health.written, hasLength(1));
    expect((await db.select(db.sessions).get()).last.healthSynced, isTrue);
    final r = HeartRecord.decode(await db.getSetting(HeartRecord.key(id)))!;
    expect([r.average, r.max, r.kcal, r.points, r.zoneSeconds], [120, 155, 240, [100, 0, 155], [60, 600, 300, 0, 0]]);

    now = now.add(const Duration(days: 1));
    await workout(recording: true);
    await does('record', {'sid': '${id + 1}', 'saved': false, 'avg': 0, 'kcal': 0});
    expect(health.written, hasLength(2), reason: 'the Watch could not, so the iPhone does');

    now = now.add(const Duration(days: 1));
    await workout(recording: true);
    await c.read(watchRecordsProvider).settle(now.add(const Duration(hours: 1)));
    expect(health.written, hasLength(2));
    await c.read(watchRecordsProvider).settle(now.add(const Duration(hours: 13)));
    expect(health.written, hasLength(3), reason: 'never heard of again: the iPhone does');
  });

  test('what a Wear OS watch recorded goes to Health Connect from here, once; without that, a plain workout', () async {
    Future<int> workout() async {
      final s = await startHere(), sid = '${s.session.id}';
      await does('recording', {'sid': sid});
      await does('log', {'sid': sid, 'set': '${s.exercises.first.sets.firstWhere((x) => !x.isWarmup).id}', 'w': 25.0, 'r': 12, 'e': 2});
      await c.read(workoutFinisherProvider).finish((await active())!);
      await pumpEventQueue();
      return s.session.id;
    }

    final at = now.millisecondsSinceEpoch;
    Map<String, Object?> record(int id) => {
          'sid': '$id', 'saved': false, 'avg': 110, 'max': 130, 'kcal': 90, 'secs': 60, 'hr': [100, 130], 'zones': [60, 0, 0, 0, 0],
          'beatsFrom': at, 'beats': [0, 100, 5, 110, 6, 130], 'parts': [{'from': at, 'to': at + 1000, 'reps': 12}], //
        };
    final first = await workout();
    await does('record', record(first));
    expect(health.written, isEmpty);
    expect(watch.saved.single['beats'], [[at, 100], [at + 5000, 110], [at + 11000, 130]]);
    expect(watch.saved.single['kcal'], 90);
    expect(watch.saved.single['title'], 'Arms');
    expect((await db.select(db.sessions).get()).last.healthSynced, isTrue);
    await does('record', record(first));
    expect(watch.saved, hasLength(1), reason: 'the same recording twice is one workout');

    now = now.add(const Duration(days: 1));
    watch.canSave = false;
    final second = await workout();
    await does('record', record(second));
    expect(health.written, ['Arms']);
    expect(HeartRecord.decode(await db.getSetting(HeartRecord.key(second)))!.average, 110, reason: 'the graph is kept all the same');
  });

  test('woken without a screen, the zones are the ones the phone knew last', () async {
    await db.putSetting('watch_zones', '98,117,137,156,176');
    sync.background = true;
    expect((await sync.buildLive())['zones'], [98, 117, 137, 156, 176]);
  });

  test('the Watch opens for a workout started here, not for its own, and not when that is off', () async {
    await startHere();
    expect(watch.launches, 1);
    await does('discard', {'sid': '${(await active())!.session.id}'});
    expect(await active(), isNull);
    expect(((await sync.buildLive())['last']! as Map)['outcome'], 'discarded');
    await does('start', {'client': 'w5', 'routine': routine, 'name': 'Arms'});
    expect(watch.launches, 1);
    await does('discard', {'sid': 'w5'});
    await db.putSetting(WatchSettings.kFollow, 'false');
    await pumpEventQueue();
    await startHere();
    expect(watch.launches, 1);
  });

  test('finishing without a single set throws the workout away, as on the iPhone', () async {
    await does('start', {'client': 'w6', 'routine': routine, 'name': 'Arms'});
    await does('finish', {'sid': 'w6', 'rec': false});
    expect(await db.select(db.sessions).get(), isEmpty);
  });

  test('states are numbered so a late one is recognised, and the battery saver set on the Watch is remembered', () async {
    final a = await sync.buildLive(), b = await sync.buildLive();
    expect(b['rev']! as int, greaterThan(a['rev']! as int));
    await does('setting', {'saver': true});
    expect((await sync.buildLive())['saver'], isTrue);
  });

  test('the state that confirms a change made on the Watch already carries it', () async {
    for (final on in [true, false, true]) {
      watch.sent.clear();
      watch.put(watch.command('setting', now, {'saver': on}));
      await sync.drain();
      await Future<void>.delayed(WatchSync.liveDelay * 3);
      expect(watch.sent, isNotEmpty);
      expect([for (final s in watch.sent) s['saver']], everyElement(on));
    }
  });

  test('broken messages are skipped, not stuck', () async {
    watch.box.add('not json');
    await startHere();
    await does('addSet', {'sid': 'nobody', 'ex': '1'});
    expect(watch.box, ['not json']);
  });

  test('a deleted workout takes its heart rate with it', () async {
    final s = await startHere(), set = s.exercises.first.sets.firstWhere((x) => !x.isWarmup), id = s.session.id;
    await does('log', {'sid': '$id', 'set': '${set.id}', 'w': 25.0, 'r': 12, 'e': 2});
    await c.read(workoutFinisherProvider).finish((await active())!);
    await db.putSetting(HeartRecord.key(id), const HeartRecord(average: 1, max: 2, kcal: 3, points: [1], zoneSeconds: []).encode());
    await c.read(historyRepositoryProvider).deleteSession(id);
    expect(await db.getSetting(HeartRecord.key(id)), isNull);
  });

  group('cardio', () {
    Map<String, Object?> cardioOf(Map<String, Object?> plan) => (plan['cardio']! as Map).cast<String, Object?>();
    Map<String, Object?> run({String id = 'c-1', String activity = 'elliptical', String? key}) => {
          'id': id, 'key': ?key, 'title': 'Easy cardio', 'activity': activity, 'indoor': activity != 'running', 'machine': 'elliptical',
          'steps': [{'k': 'warmup', 's': 60, 'z': 1, 'n': 'Warm up', 'lo': 110, 'hi': 125}, {'k': 'steady', 's': 1140, 'z': 2, 'n': 'Easy', 'lo': 125, 'hi': 140}], //
          'startedAt': now.millisecondsSinceEpoch, 'pausedMs': 0, 'skipped': 0, 'zones': [110, 125, 140, 155, 170],
        };
    Future<List<ImportedSession>> rows() => db.select(db.importedSessions).get();

    test('the plan on the Watch: today with its ways to do it, easy ones, every machine; and nothing sensitive', () async {
      expect(cardioOf(await sync.buildPlan())['sessions'], isEmpty);
      expect(cardioOf(await sync.buildPlan())['easy'], hasLength(4));
      // A Tuesday.
      const q = Questionnaire(healthGoals: {HealthGoal.generalHealth}, runAbility: RunAbility.fiveTo15, preferredWeekdays: {2, 5}, equipment: Equipment(treadmill: true, bike: true));
      await c.read(cardioPlanControllerProvider).create(q, level: 3, now: now);
      await c.read(cardioSnapshotProvider.future);
      await pumpEventQueue();
      final p = cardioOf(await sync.buildPlan()), today = ((p['sessions']! as List).first as Map).cast<String, Object?>();
      expect((today['date'], today['day']), ('2026-12-01', 'Tuesday'));
      final options = (today['options']! as List).cast<Map<Object?, Object?>>();
      expect(options.map((o) => o['id']), contains('planned'));
      expect((options.first['steps']! as List).first, containsPair('k', 'warmup'));
      expect((p['machines']! as List).cast<Map<Object?, Object?>>().where((m) => m['plan'] == true).map((m) => m['id']), containsAll(['treadmill', 'bike']));
      expect(p['zones'], hasLength(5));
      // The week to look at, and every session of it to start.
      expect((p['days']! as List).map((d) => (d as Map)['day']), ['Tuesday', 'Friday']);
      expect((p['sessions']! as List).map((s) => (s as Map)['key']), containsAll((p['days']! as List).map((d) => (d as Map)['key'])));
      expect((p['sessions']! as List).where((s) => (s as Map)['early'] == true), isEmpty, reason: 'today has its own');
    });

    test('a day without cardio still has the week and the next session to start on the Watch', () async {
      const q = Questionnaire(healthGoals: {HealthGoal.generalHealth}, runAbility: RunAbility.fiveTo15, preferredWeekdays: {3, 5, 6, 7}, equipment: Equipment(treadmill: true));
      await c.read(cardioPlanControllerProvider).create(q, level: 3, now: now);
      await pumpEventQueue();
      final p = cardioOf(await sync.buildPlan()), sessions = (p['sessions']! as List).cast<Map<String, Object?>>();
      expect((sessions.first['day'], sessions.first['early']), ('Wednesday', true));
      expect((p['days']! as List).length, 4);
      expect(sessions.map((s) => s['key']).toSet().length, 4);
      expect((sessions.last['options']! as List).length, 1, reason: 'further ahead only as planned');
      expect(jsonEncode(p).length, lessThan(40000));
      // The last of the week, done today from the week's list: it counts as that one.
      final id = '${sessions.last['key']}';
      await does('cardioStart', {'sid': 'c-9', 'client': 'c-9', 'run': run(id: 'c-9', key: id)});
      await does('recording', {'sid': 'c-9'});
      now = now.add(const Duration(minutes: 21));
      watch.put(watch.command('cardioFinish', now, {'sid': 'c-9', 'rec': true}));
      await sync.drain();
      await pumpEventQueue();
      final after = cardioOf(await sync.buildPlan());
      expect((after['days']! as List).where((d) => (d as Map)['done'] == true).map((d) => (d as Map)['key']), [id]);
      expect(after['doneToday'], isTrue);
      expect((after['sessions']! as List).where((s) => (s as Map)['early'] == true), isEmpty, reason: 'one a day is enough');
    });

    test('done entirely on the Watch: pause, skip, end; saved by it with its type, so not again from here', () async {
      await does('cardioStart', {'sid': 'c-1', 'client': 'c-1', 'run': run()});
      expect((await sync.buildLive())['cardio'], containsPair('id', 'c-1'));
      expect(watch.launches, 0, reason: 'it is already open there');
      await does('recording', {'sid': 'c-1'});
      now = now.add(const Duration(minutes: 2));
      await does('cardioPause', {'sid': 'c-1'});
      now = now.add(const Duration(minutes: 5));
      await does('cardioResume', {'sid': 'c-1'});
      now = now.add(const Duration(minutes: 9));
      await does('cardioSkip', {'sid': 'c-1', 'by': 120});
      expect((await c.read(cardioRunnerProvider).current())!.run.at(now).secondsIn, 2 * 60 + 9 * 60 + 120 - 60);
      int? shown;
      sync.onCardioFinishedOnWatch = (id) => shown = id;
      watch.put(watch.command('cardioFinish', now, {'sid': 'c-1', 'rec': true}));
      watch.put(watch.command('record', now, {'sid': 'c-1', 'saved': true, 'avg': 131, 'max': 148, 'kcal': 140, 'secs': 660, 'hr': [120, 131, 140], 'zones': [60, 500, 100, 0, 0], 'metres': 1500, 'tgt': 600, 'in': 480, 'abv': 60}));
      await sync.drain();
      await c.read(cardioRunnerProvider).settle();
      await pumpEventQueue();
      final row = (await rows()).single;
      expect((row.id, row.activityType, row.durationSec, row.avgHr, row.distanceM, row.inZonePct, row.healthSynced), (shown, 'elliptical', 660, 131, 1500, 80, true));
      expect(cardioHealth.saved, isEmpty, reason: 'one workout in Health, not two');
      expect(watch.saved, isEmpty);
      final last = ((await sync.buildLive())['last']! as Map).cast<String, Object?>();
      expect((last['sid'], last['outcome']), ('c-1', 'finished'));
      expect(last['xp'], greaterThan(0));
      expect((await sync.buildLive())['cardio'], isNull);
    });

    test('what a Wear OS watch measured is saved from here with its type', () async {
      final at = now.millisecondsSinceEpoch;
      await does('cardioStart', {'sid': 'c-2', 'client': 'c-2', 'run': run(id: 'c-2', activity: 'cycling')});
      await does('recording', {'sid': 'c-2'});
      now = now.add(const Duration(minutes: 12));
      watch.put(watch.command('cardioFinish', now, {'sid': 'c-2', 'rec': true}));
      watch.put(watch.command('record', now, {'sid': 'c-2', 'saved': false, 'avg': 130, 'max': 140, 'kcal': 100, 'secs': 720, 'hr': [130, 131], 'zones': [0, 720, 0, 0, 0], 'beatsFrom': at, 'beats': [0, 120, 5, 130]}));
      await sync.drain();
      await c.read(cardioRunnerProvider).settle();
      await pumpEventQueue();
      final w = watch.saved.single;
      expect((w['activity'], w['title'], w['kcal']), ('cycling', 'Easy cardio', 100));
      expect(w['beats'], [[at, 120], [at + 5000, 130]]);
      expect((await rows()).single.healthSynced, isTrue);
    });

    test('a session started here opens the Watch with its type, and is stopped from there', () async {
      final r = await c.read(cardioRunnerProvider).start(easySession(20, CardioModality.outdoorRun));
      await pumpEventQueue();
      expect((watch.launches, watch.launchedFor), (1, 'running'));
      now = now.add(const Duration(seconds: 90));
      await does('cardioDiscard', {'sid': r.id});
      expect(await rows(), isEmpty);
      expect(await c.read(cardioRunnerProvider).current(), isNull);
    });

    test('a workout with sets in it is not pushed aside by cardio on the Watch', () async {
      final s = await startHere();
      await does('log', {'sid': '${s.session.id}', 'set': '${s.exercises.first.sets.first.id}', 'w': 20.0, 'r': 10, 'e': 2});
      await does('cardioStart', {'sid': 'c-3', 'client': 'c-3', 'run': run(id: 'c-3')});
      expect(await active(), isNotNull);
      expect(await c.read(cardioRunnerProvider).current(), isNull);
      expect(watch.box, hasLength(1), reason: 'it waits');
      await c.read(workoutFinisherProvider).finish((await active())!);
      await sync.drain();
      expect((await c.read(cardioRunnerProvider).current())?.run.id, 'c-3');
    });
  });
}
