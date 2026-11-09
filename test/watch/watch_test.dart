import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/watch/data/watch_link.dart';
import 'package:spotter/features/watch/data/watch_merge.dart';
import 'package:spotter/features/watch/data/watch_providers.dart';
import 'package:spotter/features/watch/domain/watch_mirror.dart';
import 'package:spotter/features/watch/domain/watch_schema.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';

final _t0 = DateTime(2026, 11, 9, 7).millisecondsSinceEpoch;

String _result({String uuid = 'u-1', bool discarded = false, List<Map<String, Object?>>? exercises, int schema = kWatchSchema}) => jsonEncode({
      'schema': schema,
      'kind': 'strength',
      'uuid': uuid,
      if (discarded) 'discarded': true,
      'routineId': 1,
      'routineName': 'Push A',
      'startedAt': _t0,
      'endedAt': _t0 + 45 * 60000,
      'hkWorkoutUuid': 'HK-1',
      'avgHr': 118,
      'exercises': exercises ??
          [
            {
              'routineExerciseId': 11,
              'exerciseId': 'Barbell_Bench_Press_-_Medium_Grip',
              'name': 'Bench press',
              'sw': 60,
              'sr': 8,
              'repMin': 6,
              'repMax': 10,
              'rest': 120,
              'rir': 2,
              'sets': [
                {'warmup': true, 'w': 40, 'r': 10, 'drop': false, 'at': _t0 + 60000},
                {'warmup': false, 'w': 60, 'r': 8, 'effort': 2, 'drop': false, 'at': _t0 + 5 * 60000},
                {'warmup': false, 'w': 62.5, 'r': 8, 'effort': 1, 'drop': false, 'at': _t0 + 9 * 60000},
                {'warmup': false, 'w': 50, 'r': 10, 'effort': 0, 'drop': true, 'at': _t0 + 10 * 60000},
              ],
            },
          ],
    });

MirrorState _live(String uuid, int seq, {String phase = 'running', DateTime? at}) =>
    MirrorState.parse({'schema': 1, 'kind': 'strength', 'uuid': uuid, 'seq': seq, 'phase': phase, 'title': 'Push A', 'startedAt': _t0, 'elapsed': seq}, at ?? DateTime(2026, 11, 9, 7))!;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  TestWidgetsFlutterBinding.ensureInitialized();

  group('results from the Watch', () {
    test('a finished strength workout parses, with effort mapped to RPE', () {
      final r = WatchStrengthResult.parse(_result())!;
      expect(r.uuid, 'u-1');
      expect(r.hkWorkoutUuid, 'HK-1');
      expect(r.exercises.single.sets.length, 4);
      expect(r.completedSets, 3, reason: 'warm-ups are not working sets');
      final sets = r.exercises.single.sets;
      expect(sets[1].rpe, 8);
      expect(sets[2].rpe, 9);
      expect(sets[3].rpe, 10);
      expect(sets[3].drop, isTrue);
      expect(sets[0].rpe, isNull);
    });

    test('garbage, other kinds and newer schemas are refused (never half-merged)', () {
      expect(WatchStrengthResult.parse('nope'), isNull);
      expect(WatchStrengthResult.parse('{"kind":"cardio"}'), isNull);
      expect(WatchStrengthResult.parse(_result(schema: kWatchSchema + 1)), isNull);
      expect(WatchStrengthResult.parse('{"kind":"strength","schema":1}'), isNull);
    });

    test('a discard is recognised', () {
      expect(WatchStrengthResult.discardedUuid(_result(discarded: true, uuid: 'x')), 'x');
      expect(WatchStrengthResult.discardedUuid(_result()), isNull);
    });
  });

  group('the mirrored view', () {
    test('newer states replace older ones; late or duplicate ones are ignored', () {
      var v = reduceMirror(const MirrorView(), state: _live('a', 5), connected: true);
      v = reduceMirror(v, state: _live('a', 4));
      expect(v.state!.seq, 5);
      v = reduceMirror(v, state: _live('a', 6));
      expect(v.state!.seq, 6);
    });

    test('a new workout replaces the old one; losing the link keeps a live workout (the Watch is still recording)', () {
      var v = reduceMirror(const MirrorView(), state: _live('a', 9), connected: true);
      v = reduceMirror(v, state: _live('b', 1));
      expect(v.state!.uuid, 'b');
      v = reduceMirror(v, connected: false);
      expect(v.active, isTrue);
      expect(v.connected, isFalse);
    });

    test('stale after 20 s without news; over states are not "active"; clearing keeps the link flag', () {
      final at = DateTime(2026, 11, 9, 7);
      var v = reduceMirror(const MirrorView(), state: _live('a', 1, at: at), connected: true);
      expect(v.staleAt(at.add(const Duration(seconds: 10))), isFalse);
      expect(v.staleAt(at.add(const Duration(seconds: 25))), isTrue);
      v = reduceMirror(v, state: _live('a', 2, phase: 'saved', at: at));
      expect(v.active, isFalse);
      expect(v.state!.over, isTrue);
      expect(reduceMirror(v, clear: true).state, isNull);
    });

    test('a full state carries the exercise, rest and logged sets', () {
      final s = MirrorState.parse({
        'schema': 1,
        'uuid': 'a',
        'seq': 3,
        'phase': 'running',
        'title': 'Push A',
        'startedAt': _t0,
        'elapsed': 600,
        'hr': 131,
        'exercise': {'index': 1, 'count': 4, 'name': 'Row', 'set': 2, 'of': 3},
        'rest': {'endsAt': _t0 + 90000, 'total': 90},
        'sets': [
          {'ex': 0, 'warmup': false, 'w': 60, 'r': 8, 'effort': 2}
        ],
      }, DateTime(2026, 11, 9, 7))!;
      expect(s.exerciseName, 'Row');
      expect(s.setNumber, 2);
      expect(s.rest!.total, 90);
      expect(s.sets.single.weight, 60);
      expect(s.hr, 131);
    });
  });

  group('merging a Watch workout into the phone', () {
    late AppDatabase db;
    late ProviderContainer c;
    late FakeWatchLink link;
    late Map<String, ExerciseInfo> catalog;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final ex = ExerciseRepository(db);
      await ex.ensureSeeded(
        jsonOverride: File('assets/exercises.json').readAsStringSync(),
        extraJsonOverride: File('assets/extra_exercises.json').readAsStringSync(),
        sourcesJsonOverride: File('assets/library_sources.json').readAsStringSync(),
      );
      catalog = await ex.watchCatalog().first;
      link = FakeWatchLink();
      c = ProviderContainer(overrides: [
        databaseProvider.overrideWithValue(db),
        catalogProvider.overrideWith((ref) => Stream.value(catalog)),
        watchLinkProvider.overrideWithValue(link),
        clockProvider.overrideWithValue(() => DateTime.fromMillisecondsSinceEpoch(_t0 + 50 * 60000)),
      ]);
      // Providers only run while somebody listens (as the app does).
      c.listen(catalogProvider, (_, _) {});
      c.listen(routinesProvider, (_, _) {});
      c.listen(historyProvider, (_, _) {});
      c.listen(programProvider, (_, _) {});
    });
    tearDown(() async {
      c.dispose();
      await db.close();
    });

    test('creates a normal finished workout marked as from the Watch, runs the pipeline, writes nothing to Health', () async {
      final r = WatchStrengthResult.parse(_result())!;
      final out = await c.read(watchMergeProvider).mergeStrength(r);
      expect(out.duplicate, isFalse);
      expect(out.summary, isNotNull, reason: 'XP, PRs, ranks and the streak ran');
      expect(out.summary!.xpSession, greaterThan(0));
      final s = (await db.select(db.sessions).get()).single;
      expect(s.source, 'watch');
      expect(s.externalId, 'watch:u-1');
      expect(s.status, 'finished');
      expect(s.healthSynced, isFalse, reason: 'the Watch saved the Health workout; the phone never writes a second one');
      final sets = await db.select(db.workoutSets).get();
      expect(sets.length, 4);
      expect(sets.where((x) => x.isWarmup).length, 1);
      expect(sets.where((x) => x.setType == 'drop').length, 1);
      expect(sets.firstWhere((x) => !x.isWarmup && x.setType == null).rpe, 8);
      expect(await db.getSetting('watch_link:u-1'), contains('HK-1'));
    });

    test('delivering the same workout twice changes nothing (idempotent)', () async {
      final r = WatchStrengthResult.parse(_result())!;
      final first = await c.read(watchMergeProvider).mergeStrength(r);
      final xp = await db.select(db.xpEvents).get();
      final again = await c.read(watchMergeProvider).mergeStrength(r);
      expect(again.duplicate, isTrue);
      expect(again.sessionId, first.sessionId);
      expect(again.summary, isNull);
      expect((await db.select(db.sessions).get()).length, 1);
      expect((await db.select(db.workoutSets).get()).length, 4);
      expect((await db.select(db.xpEvents).get()).length, xp.length, reason: 'no XP twice');
    });

    test('a workout without completed sets leaves no record', () async {
      final r = WatchStrengthResult.parse(_result(exercises: [
        {'exerciseId': 'Barbell_Curl', 'name': 'Curl', 'sets': [{'warmup': true, 'w': 10, 'r': 10, 'at': _t0}]},
      ]))!;
      final out = await c.read(watchMergeProvider).mergeStrength(r);
      expect(out.sessionId, isNull);
      expect(await db.select(db.sessions).get(), isEmpty);
    });

    test('the inbox merges what arrived while the app was closed, acknowledges it, and survives a bad item', () async {
      link.inbox
        ..add((id: 'u-1', json: _result()))
        ..add((id: 'bad', json: 'not json'))
        ..add((id: 'u-1b', json: _result()));
      final outcomes = await c.read(watchInboxProvider).drain();
      expect(outcomes.where((o) => !o.duplicate).length, 1);
      expect(link.acked, containsAll(['u-1', 'bad', 'u-1b']));
      expect(link.inbox, isEmpty);
      expect(c.read(pendingAfterWorkoutProvider), isNotNull, reason: 'the after-workout flow is offered');
      expect((await db.select(db.sessions).get()).length, 1);
    });

    test('a discard from the Watch removes any record of it', () async {
      await c.read(watchMergeProvider).mergeStrength(WatchStrengthResult.parse(_result())!);
      link.inbox.add((id: 'd1', json: _result(discarded: true)));
      await c.read(watchInboxProvider).drain();
      expect(await db.select(db.sessions).get(), isEmpty);
    });

    test('the snapshot has the routines with the phone\'s own plan, PREV, the gym\'s weights and the next-up pointer', () async {
      final routines = RoutineRepository(db);
      final a = await routines.create('Push A', now: DateTime(2026, 11, 1));
      final b = await routines.create('Pull A', now: DateTime(2026, 11, 1));
      await routines.addExercise(a, catalog['Barbell_Bench_Press_-_Medium_Grip']!, const SettingsModel());
      await routines.addExercise(b, catalog['Barbell_Curl']!, const SettingsModel());
      // Push A was done most recently: Pull A is next up.
      await c.read(watchMergeProvider).mergeStrength(WatchStrengthResult.parse(_result())!);
      await db.customStatement('UPDATE sessions SET routine_id = $a');
      c.invalidate(historyProvider);
      final snap = (await c.read(watchSyncProvider.notifier).syncNow());
      expect(snap, 'context');
      final json = jsonDecode(link.pushed.single.json) as Map<String, Object?>;
      expect(json['schema'], kWatchSchema);
      expect(json['seq'], 1);
      final strength = json['strength']! as Map<String, Object?>;
      expect(strength['nextRoutineId'], b);
      final routinesJson = (strength['routines']! as List).cast<Map<String, Object?>>();
      expect(routinesJson.map((r) => r['name']), ['Push A', 'Pull A']);
      final bench = (routinesJson.first['exercises']! as List).cast<Map<String, Object?>>().single;
      expect((bench['sets']! as List), isNotEmpty);
      expect(((bench['grid']! as Map)['values']! as List), isNotEmpty);
      expect((bench['prev']! as List), isNotEmpty, reason: 'PREV from the workout the Watch just logged');
      expect(bench['rest'], isA<int>());
      // Text only, and small.
      expect(link.pushed.single.json.length, lessThan(100000));
    });
  });
}
