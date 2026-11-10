import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_history_providers.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/cardio_send.dart';
import 'package:spotter/features/cardio/data/cardio_settings.dart';
import 'package:spotter/features/cardio/data/workoutkit_manager.dart';
import 'package:spotter/features/cardio/data/workoutkit_service.dart';
import 'package:spotter/features/cardio/domain/custom_workout.dart';
import 'package:spotter/features/cardio/domain/intensity_options.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/session_recipe.dart';
import 'package:spotter/features/cardio/domain/workout_match.dart';
import 'package:spotter/features/cardio/domain/zones.dart';
import 'package:spotter/features/health_import/data/health_import_service.dart';

PlannedSession _runWalk([CardioModality m = CardioModality.outdoorRun]) => PlannedSession(week: 1, dayOffset: 2, weekday: 3, type: SessionType.runWalk, modality: m, why: 'x', blocks: const [
      StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
      StepBlock([SessionStep(StepKind.work, 60, 2, 'run'), SessionStep(StepKind.recovery, 120, 1, 'walk')], reps: 8),
      StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
    ]);

IntensityOption _opt(PlannedSession s, Intensity k) => buildIntensityOptions(s, const IntensityContext()).of(k);

HealthWorkout _hw(String id, String type, DateTime start, {int min = 30}) => HealthWorkout(id: id, type: type, label: 'W', kind: 'cardio', start: start, end: start.add(Duration(minutes: min)), avgHr: 146);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 11, 11, 10);
  final zones = HrZones.compute(restingHr: 60, maxHr: 190);

  late AppDatabase db;
  late FakeWorkoutKitService kit;
  late ProviderContainer c;
  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    kit = FakeWorkoutKitService();
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      workoutKitServiceProvider.overrideWithValue(kit),
      cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource()),
      clockProvider.overrideWithValue(() => now),
    ]);
    c.listen(cardioSettingsProvider, (_, _) {});
    await c.read(cardioSettingsProvider.future);
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  group('scheduling rules', () {
    test('the same session, machine and option twice schedules once; another option or machine replaces it', () async {
      final m = c.read(workoutKitManagerProvider);
      final s = _runWalk();
      final a = await m.schedule(s, _opt(s, Intensity.planned), zones, now);
      final b = await m.schedule(s, _opt(s, Intensity.planned), zones, now);
      expect(b.id, a.id);
      expect(kit.scheduled, [a.id]);
      final push = await m.schedule(s, _opt(s, Intensity.push), zones, now);
      expect(kit.scheduled, [push.id], reason: 'the earlier one was replaced');
      final bike = _runWalk(CardioModality.bike);
      final other = await m.schedule(bike, _opt(bike, Intensity.planned), zones, now);
      expect(other.ok, isTrue);
      expect((await m.sentFor(s.key))?.planId, other.id, reason: 'one scheduled workout per session key');
      expect(kit.scheduled.length, 1);
    });

    test('authorization states other than authorized fail with the state, schedule nothing, and give a message', () async {
      final m = c.read(workoutKitManagerProvider);
      final s = _runWalk();
      for (final st in ['denied', 'restricted', 'unsupported', 'notDetermined']) {
        kit.auth = st;
        final r = await m.schedule(s, _opt(s, Intensity.planned), zones, now);
        expect(r.ok, isFalse);
        expect(r.status, st);
        expect(sendFailureMessage(r), isNotEmpty);
      }
      kit.auth = 'authorized';
      kit.status = 'error';
      expect(sendFailureMessage(await m.schedule(s, _opt(s, Intensity.planned), zones, now)), contains('did not take'));
      expect(kit.scheduled, isEmpty);
    });

    test('nothing is removed after linking unless the setting is on; an already deleted workout is no error', () async {
      final m = c.read(workoutKitManagerProvider);
      final s = _runWalk();
      await m.schedule(s, _opt(s, Intensity.planned), zones, now);
      await m.afterLinked(s.key);
      expect(kit.scheduled.length, 1, reason: 'off by default');
      await db.putSetting(CardioSettings.kRemoveAfterLinking, 'true');
      c.invalidate(cardioSettingsProvider);
      await c.read(cardioSettingsProvider.future);
      kit.scheduled.clear(); // the person deleted it on the Watch already
      await m.afterLinked(s.key);
      await m.afterLinked(s.key);
      expect(await m.sentFor(s.key), isNull);
    });
  });

  group('workout and recipe', () {
    test('activity type per machine, steps, repeats and heart-rate ranges', () {
      final s = _runWalk();
      final w = buildCustomWorkout(s, zones);
      expect(w.name, 'Spotter · ${w.name.substring(10)}');
      expect(w.activity, workoutActivityFor(CardioModality.outdoorRun));
      expect(w.blocks.single.reps, 8);
      expect(w.blocks.single.steps.first.seconds, 60);
      expect(w.blocks.single.steps.first.hrLow, zones.zone(2).low);
      expect(workoutActivityFor(CardioModality.bike), 'cycling');
      expect(appleWorkoutType(CardioModality.treadmill), 'Indoor Run');
    });

    test('recipe: steps numbered without the repeat line, the repeat counted as "× 8", zone names and bpm ranges', () {
      final w = buildCustomWorkout(_runWalk(), zones);
      final lines = recipeLines(w);
      expect(lines, contains('× 8'));
      expect(lines.first, startsWith('Warm-up 5:00'));
      expect(lines[1], matches(r'^Work 1:00 · Run · Easy \d+–\d+ bpm$'));
      expect(lines[2], matches(r'^Recovery 2:00 · Walk · below \d+ bpm$'));
      final text = recipeText(w, CardioModality.outdoorRun);
      expect(text, contains('Workout type: Outdoor Run'));
      expect(text, contains('1. Warm-up'));
      expect(text, contains('   × 8'));
      expect(text, isNot(contains('4. × 8')));
    });
  });

  group('finding the workout in Health', () {
    final start = DateTime(2026, 11, 11, 10, 5);
    List<HealthWorkout> match(List<HealthWorkout> all, {Set<String> linked = const {}, DateTime? from, CardioModality m = CardioModality.outdoorRun}) =>
        matchHealthWorkouts(candidates: all, linked: linked, modality: m, windowStart: from ?? DateTime(2026, 11, 11), windowEnd: DateTime(2026, 11, 12), plannedSeconds: 34 * 60);

    test('single, several (exact type first), none, already linked, wrong type, too short', () {
      final run = acceptedWorkoutTypes(CardioModality.outdoorRun).first;
      final bike = acceptedWorkoutTypes(CardioModality.bike).first;
      expect(match([_hw('a', run, start)]).map((w) => w.id), ['a']);
      expect(match([_hw('o', 'other', start), _hw('a', run, start.add(const Duration(hours: 3)))]).map((w) => w.id), ['a', 'o'], reason: 'exact type ranks above "other"');
      expect(match(const []), isEmpty);
      expect(match([_hw('a', run, start)], linked: {'a'}), isEmpty);
      expect(match([_hw('b', bike, start)]), isEmpty);
      expect(match([_hw('s', run, start, min: 5)]), isEmpty);
    });

    test('a workout that overlaps the window is found however late it syncs; one from before the window is not', () {
      final run = acceptedWorkoutTypes(CardioModality.outdoorRun).first;
      expect(match([_hw('a', run, DateTime(2026, 11, 11, 9, 30))], from: DateTime(2026, 11, 11, 10)), isNotEmpty, reason: 'ended just after the window began');
      expect(match([_hw('a', run, DateTime(2026, 11, 10, 9))], from: DateTime(2026, 11, 11, 10)), isEmpty);
    });
  });

  group('linking', () {
    test('a Health workout finishes the session in progress once; linking it again does nothing', () async {
      final s = _runWalk();
      final repo = c.read(cardioSessionRepositoryProvider);
      final id = await repo.start(planned: s, at: now, source: 'watch', intensity: Intensity.planned);
      final hk = _hw('hk-1', acceptedWorkoutTypes(CardioModality.outdoorRun).first, now.add(const Duration(minutes: 5)));
      final svc = c.read(healthImportProvider);
      expect(await svc.linkToRecord(id, hk), id);
      expect(await svc.linkToRecord(id, hk), isNull);
      final rec = (await repo.byId(id))!;
      expect(rec.finished, isTrue);
      expect(rec.row.healthWorkoutId, 'hk-1');
      expect(rec.intensity, Intensity.planned, reason: 'the chosen intensity stays recorded');
      expect(await repo.linkedHealthIds(), contains('hk-1'));
      // Another session cannot take the same workout.
      final id2 = await repo.start(planned: _runWalk(CardioModality.bike), at: now, source: 'watch');
      expect(await svc.linkToRecord(id2, hk), isNull);
    });
  });
}
