import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_history_providers.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/data/watch_session_actions.dart';
import 'package:spotter/features/cardio/data/workoutkit_service.dart';
import 'package:spotter/features/cardio/domain/intensity_options.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

PlannedSession _s(int week, int day) => PlannedSession(week: week, dayOffset: day, weekday: 1, type: SessionType.steadyMachine, modality: CardioModality.bike, why: 'x', blocks: const [
      StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
      StepBlock([SessionStep(StepKind.steady, 1200, 2, 'steady')]),
      StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
    ]);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late FakeWorkoutKitService kit;
  late ProviderContainer c;
  var now = DateTime(2026, 11, 9, 7);
  final zones = HrZones.compute(restingHr: 60, maxHr: 190);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    kit = FakeWorkoutKitService();
    now = DateTime(2026, 11, 9, 7);
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      workoutKitServiceProvider.overrideWithValue(kit),
      clockProvider.overrideWithValue(() => now),
      cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource()),
    ]);
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  IntensityOption opt(PlannedSession s, Intensity k) => buildIntensityOptions(s, const IntensityContext()).of(k);

  test('sending stores the session with its option; sending again (another option) replaces it: one workout, one record', () async {
    final a = c.read(watchSessionActionsProvider);
    final s = _s(5, 2);
    final first = await a.send(s, opt(s, Intensity.planned), zones);
    expect(first.result.ok, isTrue);
    expect(kit.scheduled, ['plan-0']);
    final second = await a.send(s, opt(s, Intensity.push), zones);
    expect(kit.scheduled, ['plan-1'], reason: 'the first one was replaced');
    final repo = c.read(cardioSessionRepositoryProvider);
    expect((await repo.activeForKey(s.key)).length, 1);
    final rec = (await repo.byId(second.recordId!))!;
    expect(rec.intensity, Intensity.push);
    expect(rec.rangeBias, PushConfig.zoneBias);
    expect(await repo.byId(first.recordId!), isNull);
  });

  test('denied: nothing is scheduled and nothing is stored', () async {
    kit.status = 'denied';
    final s = _s(5, 2);
    final out = await c.read(watchSessionActionsProvider).send(s, opt(s, Intensity.planned), zones);
    expect(out.result.status, 'denied');
    expect(out.recordId, isNull);
    expect(await c.read(cardioSessionRepositoryProvider).activeForKey(s.key), isEmpty);
  });

  test('discarding the session removes its workout from the Watch', () async {
    final a = c.read(watchSessionActionsProvider);
    final s = _s(5, 2);
    final out = await a.send(s, opt(s, Intensity.planned), zones);
    await a.discard((await c.read(cardioSessionRepositoryProvider).byId(out.recordId!))!);
    expect(kit.scheduled, isEmpty);
  });

  test('finishing from the Watch workout in Health stores the result and removes the scheduled workout', () async {
    final s = _s(5, 2);
    final src = FakeCardioHealthSource(workoutList: [
      CardioWorkout(id: 'hk1', type: 'cycling', start: now.add(const Duration(minutes: 10)), end: now.add(const Duration(minutes: 40))),
    ]);
    c.dispose();
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      workoutKitServiceProvider.overrideWithValue(kit),
      clockProvider.overrideWithValue(() => now),
      cardioHealthSourceProvider.overrideWithValue(src),
    ]);
    final a = c.read(watchSessionActionsProvider);
    final out = await a.send(s, opt(s, Intensity.planned), zones);
    final rec = (await c.read(cardioSessionRepositoryProvider).byId(out.recordId!))!;
    expect(await a.findWorkout(rec), isNull, reason: 'not recorded yet');
    now = now.add(const Duration(minutes: 45));
    final w = await a.findWorkout(rec);
    expect(w?.id, 'hk1');
    final id = await a.finishWith(rec, w!, zones);
    final done = (await c.read(cardioSessionRepositoryProvider).byId(id))!;
    expect(done.finished, isTrue);
    expect(done.row.healthWorkoutId, 'hk1');
    expect(done.intensity, Intensity.planned);
    expect(kit.scheduled, isEmpty);
  });

  test('the Apple Workout appears without the app finishing the session: the next sweep removes the scheduled workout', () async {
    final s = _s(5, 2);
    final src = FakeCardioHealthSource(workoutList: [CardioWorkout(id: 'hk1', type: 'cycling', start: now.add(const Duration(minutes: 10)), end: now.add(const Duration(minutes: 40)))]);
    c.dispose();
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      workoutKitServiceProvider.overrideWithValue(kit),
      clockProvider.overrideWithValue(() => now),
      cardioHealthSourceProvider.overrideWithValue(src),
    ]);
    await c.read(watchSessionActionsProvider).send(s, opt(s, Intensity.planned), zones);
    now = now.add(const Duration(minutes: 50));
    await c.read(watchSessionActionsProvider).launchCleanup();
    expect(kit.scheduled, isEmpty);
  });

  test('launch: yesterday\'s session and workout are dropped, leftovers and duplicates too, a hand-deleted one without error', () async {
    final a = c.read(watchSessionActionsProvider);
    final yesterday = _s(5, 1);
    await a.send(yesterday, opt(yesterday, Intensity.planned), zones);
    final today = _s(5, 2);
    // A workout the ledger never heard of (older version, crash) and one the person deleted by hand.
    kit.scheduled.add('stray');
    final other = _s(5, 3);
    await a.send(other, opt(other, Intensity.planned), zones);
    kit.scheduled.remove('plan-1'); // deleted by hand in the Workout app
    now = DateTime(2026, 11, 10, 8);
    await a.launchCleanup();
    expect(kit.scheduled, isEmpty, reason: 'yesterday\'s and the stray are gone; the deleted one caused no error');
    expect(await c.read(cardioSessionRepositoryProvider).activeForKey(yesterday.key), isEmpty);
    expect(await c.read(cardioSessionRepositoryProvider).activeForKey(today.key), isEmpty);
    expect(await db.getSetting('workoutkit_ledger'), '[]');
  });

  test('today\'s open session is left alone by the launch cleanup', () async {
    final a = c.read(watchSessionActionsProvider);
    final s = _s(5, 2);
    final out = await a.send(s, opt(s, Intensity.planned), zones);
    now = DateTime(2026, 11, 9, 18);
    await a.launchCleanup();
    expect(kit.scheduled, ['plan-0']);
    expect(await c.read(cardioSessionRepositoryProvider).byId(out.recordId!), isNotNull);
  });
}
