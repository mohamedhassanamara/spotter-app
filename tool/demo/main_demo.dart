// The app with ten weeks of made-up training in it, to look at on a simulator. Never part of a build people get.
//   flutter build ios --simulator --debug -t tool/demo/main_demo.dart
// The data is written once, on the first start with an empty database, through the real suggestion engine and finish pipeline.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotter/app.dart';
import 'package:spotter/app_providers.dart' show healthSourceProvider;
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/diagnostics/error_log.dart';
import 'package:spotter/core/domain/dates.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/health/fake_health_data_source.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/gamification/data/gamification_repository.dart';
import 'package:spotter/features/gamification/domain/quests.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';
import 'package:spotter/features/readiness/data/readiness_repository.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_keys.dart';
import 'package:spotter/features/workout/data/finish_service.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';

/// Best single at the start, in kg.
const _start = <String, double>{
  'Barbell_Squat': 100, 'Barbell_Bench_Press_-_Medium_Grip': 78, 'Barbell_Deadlift': 125, 'Romanian_Deadlift': 100, 'Seated_Dumbbell_Press': 26, //
  'Wide-Grip_Lat_Pulldown': 72, 'Seated_Cable_Rows': 75, 'Leg_Press': 190, 'Lying_Leg_Curls': 60, 'Leg_Extensions': 75, 'Standing_Calf_Raises': 110,
  'Side_Lateral_Raise': 13, 'Dumbbell_Bicep_Curl': 19, 'Triceps_Pushdown': 42, 'Incline_Dumbbell_Press': 33, 'Face_Pull': 35, 'Cable_Crunch': 60,
};

Future<void> _fill(AppDatabase db) async {
  if ((await db.select(db.sessions).get()).isNotEmpty) return;
  const weeks = 10;
  final now = DateTime.now(), rng = math.Random(7);
  await db.putSetting(SettingsModel.kOnboarded, 'true');
  await db.putSetting(SettingsModel.kHealthRequested, 'true');
  await db.putSetting(SettingsModel.kFakeHealth, 'true');
  await db.putSetting(StoreKeys.profileName, 'Sam');
  final ready = ReadinessRepository(db), sessions = SessionRepository(db), gami = GamificationRepository(db), finish = FinishService(db);
  final fake = FakeHealthDataSource(baseBodyMass: 80);
  await ready.sync(fake, now: now, days: 90);
  for (var i = 90; i >= 0; i -= 5) {
    final d = addDays(dateOnly(now), -i);
    await db.into(db.bodyWeights).insert(BodyWeightsCompanion.insert(measuredAt: DateTime(d.year, d.month, d.day, 7), kg: fake.bodyMassOn(d), source: 'manual'));
  }
  final metrics = await ready.allDays();
  final catalog = await ExerciseRepository(db).watchCatalog().first;
  const settings = SettingsModel();
  final ids = await StarterPlanInstaller(db).install(StarterPlan.upperLower, now: addDays(now, -weeks * 7));
  final routines = {for (final r in await RoutineRepository(db).watchRoutines().first) r.routine.id: r};
  final best = {..._start};
  final monday = weekStart(addDays(dateOnly(now), -weeks * 7));
  const on = {DateTime.monday: 0, DateTime.tuesday: 1, DateTime.thursday: 2, DateTime.friday: 3};
  for (var day = monday; day.isBefore(dateOnly(now)); day = addDays(day, 1)) {
    final which = on[day.weekday];
    if (which == null) continue;
    final routine = routines[ids[which]]!;
    final start = DateTime(day.year, day.month, day.day, 18, rng.nextInt(40));
    final history = await HistoryRepository(db).load(catalog);
    await gami.ensureQuests(start, (existing, missing) => const QuestEngine().generate(QuestGenInput(weekStart: weekStart(start), exclude: existing), count: missing));
    final id = await sessions.start(
      name: routine.routine.name,
      catalog: catalog,
      routine: routine,
      coach: CoachContext(
        history: history,
        readiness: ready.computeFor(day, metrics),
        overloaded: const TrainingLoad().overloaded(day, groupSetEntries(history)),
        freezes: const {},
        increments: settings.increments,
        now: start,
        bodyweight: 80,
        bodyweightLoaded: const {},
      ),
    );
    var t = start.add(const Duration(minutes: 4));
    for (final ex in (await sessions.watchActive().first)!.exercises) {
      final info = catalog[ex.row.exerciseId];
      if (info == null) continue;
      final one = best[ex.row.exerciseId] ?? 40;
      final first = ex.suggestion?.rampUp == true;
      var tired = 0.0;
      for (final set in ex.sets) {
        t = t.add(Duration(minutes: 2, seconds: rng.nextInt(60)));
        final kg = first ? roundToIncrement(one / (1 + (ex.row.repMin + 3) / 30), settings.increments.of(info.equipmentKind)) : set.weight;
        final can = kg <= 0 ? 15.0 : 30 * (one / kg - 1) - tired;
        final reps = (can - 1.6 + rng.nextDouble()).round().clamp(ex.row.repMin - 1, ex.row.repMax + 1).toInt();
        final left = (can - reps).round().clamp(0, 4);
        tired += 0.4;
        await sessions.completeSet(set, weight: set.isWarmup ? set.weight : kg, reps: set.isWarmup ? set.reps : reps, rpe: set.isWarmup ? null : 10.0 - left, isWarmup: set.isWarmup, now: t);
      }
      best[ex.row.exerciseId] = one * (1.008 + rng.nextDouble() * 0.006);
    }
    await finish.finish(sessionId: id, now: t.add(const Duration(minutes: 2)), catalog: catalog, settings: settings);
  }
  await CreditsRepository(db).debugAdjustTo(3000, now);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ErrorLog.instance.init();
  ErrorLog.instance.installGlobalHandlers();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final db = AppDatabase.open();
  await bootstrapDatabase(db);
  final w = Stopwatch()..start();
  await _fill(db);
  debugPrint('DEMO ready in ${w.elapsed}');
  // Apple Health is never asked for or read here: both sources are made up.
  runApp(ProviderScope(overrides: [
    databaseProvider.overrideWithValue(db),
    healthSourceProvider.overrideWithValue(FakeHealthDataSource(baseBodyMass: 80)),
    cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource(vo2: 44, rhr: 57)),
  ], child: const SpotterApp()));
}
