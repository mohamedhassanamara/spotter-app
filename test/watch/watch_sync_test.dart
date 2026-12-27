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
import 'package:spotter/features/health_import/data/health_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/watch/data/watch_channel.dart';
import 'package:spotter/features/watch/data/watch_records.dart';
import 'package:spotter/features/watch/data/watch_sync.dart';
import 'package:spotter/features/watch/domain/watch_protocol.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/data/workout_finisher.dart';
import 'package:spotter/features/workout/presentation/workout_actions.dart';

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
  Future<bool> launch() async {
    launches++;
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
  late WatchSync sync;
  late int routine;

  setUp(() async {
    now = DateTime(2026, 12, 1, 18);
    db = AppDatabase(NativeDatabase.memory());
    watch = _Watch();
    health = _Health();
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

  test('a deleted workout takes its heart rate with it, and our Watch app is not taken for another app', () async {
    final s = await startHere(), set = s.exercises.first.sets.firstWhere((x) => !x.isWarmup), id = s.session.id;
    await does('log', {'sid': '$id', 'set': '${set.id}', 'w': 25.0, 'r': 12, 'e': 2});
    await c.read(workoutFinisherProvider).finish((await active())!);
    await db.putSetting(HeartRecord.key(id), const HeartRecord(average: 1, max: 2, kcal: 3, points: [1], zoneSeconds: []).encode());
    await c.read(historyRepositoryProvider).deleteSession(id);
    expect(await db.getSetting(HeartRecord.key(id)), isNull);
    expect(spotterBundleIds, contains('com.hassan.spotter.watchkitapp'));
  });
}
