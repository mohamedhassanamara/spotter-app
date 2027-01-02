import 'dart:async';
import 'dart:convert';

import 'core/content.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/db/database.dart';
import 'core/diagnostics/error_log.dart';
import 'core/domain/dates.dart';
import 'core/domain/history.dart';
import 'core/domain/muscles.dart';
import 'core/health/health_data_source.dart';
import 'core/health/platform_health_data_source.dart';
import 'core/live_activity/live_activity_service.dart';
import 'core/notifications/notification_service.dart';
import 'core/providers.dart';
import 'features/store/data/store_providers.dart';
import 'features/cardio/data/imported_providers.dart';
import 'features/cardio/data/cardio_rewards.dart';
import 'core/domain/gym.dart';
import 'features/library/domain/load_kinds.dart';
import 'core/domain/weight_step.dart';
import 'features/coach/data/gym_repository.dart';
import 'features/coach/domain/deload.dart';
import 'features/coach/domain/energy.dart';
import 'features/coach/domain/suggestion_engine.dart' show FormReset;
import 'features/recovery/domain/recovery.dart';
import 'features/coach/data/coach_context.dart';
import 'features/gamification/data/gamification_repository.dart';
import 'features/gamification/domain/achievements.dart';
import 'features/gamification/domain/quests.dart';
import 'features/gamification/domain/stats.dart';
import 'features/gamification/domain/streaks.dart';
import 'features/gamification/domain/xp.dart';
import 'features/library/domain/exercise_aliases.dart';
import 'features/library/domain/v2/library_meta.dart';
import 'features/library/data/exercise_repository.dart';
import 'features/library/domain/exercise_info.dart';
import 'features/program/data/program_repository.dart';
import 'features/program/domain/program.dart';
import 'features/ranks/data/ladder_migration.dart';
import 'features/ranks/data/rank_exclusions.dart';
import 'features/ranks/data/ranks_repository.dart';
import 'features/ranks/domain/body_regions.dart';
import 'features/ranks/domain/rank_history.dart';
import 'features/ranks/domain/exercise_rank_state.dart';
import 'features/ranks/domain/fallback_standards.dart';
import 'features/ranks/domain/ranks.dart';
import 'features/readiness/data/readiness_repository.dart';
import 'features/readiness/domain/readiness.dart';
import 'features/workout/data/finish_service.dart';
import 'features/workout/data/history_repository.dart';
import 'features/workout/data/routine_repository.dart';
import 'features/workout/data/session_repository.dart';

export 'core/providers.dart';

// ---------------------------------------------------------------------------
// Services & repositories
// ---------------------------------------------------------------------------

final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService());

/// The rest timer's lock-screen Live Activity (iOS).
final liveActivityProvider = Provider<LiveActivityService>((ref) => defaultLiveActivityService(ref.watch(notificationServiceProvider)));

/// Apple Health or Health Connect.
final healthSourceProvider = Provider<HealthDataSource>((ref) => PlatformHealthDataSource());

final exerciseRepositoryProvider = Provider((ref) => ExerciseRepository(ref.watch(databaseProvider)));
final routineRepositoryProvider = Provider((ref) => RoutineRepository(ref.watch(databaseProvider)));
final sessionRepositoryProvider = Provider((ref) => SessionRepository(ref.watch(databaseProvider)));
final historyRepositoryProvider = Provider((ref) => HistoryRepository(ref.watch(databaseProvider)));
final readinessRepositoryProvider = Provider((ref) => ReadinessRepository(ref.watch(databaseProvider)));
final bodyWeightRepositoryProvider = Provider((ref) => BodyWeightRepository(ref.watch(databaseProvider)));
final freezeRepositoryProvider = Provider((ref) => EgoFreezeRepository(ref.watch(databaseProvider)));
final gamificationRepositoryProvider = Provider((ref) => GamificationRepository(ref.watch(databaseProvider)));
final finishServiceProvider = Provider((ref) => FinishService(ref.watch(databaseProvider)));

// ---------------------------------------------------------------------------
// Catalogue & history
// ---------------------------------------------------------------------------

final catalogProvider = StreamProvider<Map<String, ExerciseInfo>>(
  (ref) => ref.watch(exerciseRepositoryProvider).watchCatalog(),
);

final _historyVersionProvider = StreamProvider<int>((ref) async* {
  var v = 0;
  yield v;
  await for (final _ in ref.watch(historyRepositoryProvider).watchFinishedChanges()) {
    yield ++v;
  }
});

/// All finished sessions. Rebuilt when sessions change or the catalogue loads.
final historyProvider = FutureProvider<TrainingHistory>((ref) async {
  ref.watch(_historyVersionProvider);
  final catalog = await ref.watch(catalogProvider.future);
  return ref.watch(historyRepositoryProvider).load(catalog);
});

/// Other names of each exercise, for the library search: the names in my routines and sessions, the program's names and substitutions, Liftoff names.
final exerciseAliasesProvider = FutureProvider<Map<String, Set<String>>>((ref) async {
  ref.watch(routinesProvider);
  ref.watch(activeSessionProvider);
  final db = ref.watch(databaseProvider);
  Future<Map<String, dynamic>?> asset(String path) async {
    try {
      // The programme files are only there in the owner's tests, never in a build.
      final text = path.startsWith('assets/programs/') ? await Content.ownerText(path) : await Content.text(path);
      return text == null ? null : jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  final used = [
    for (final r in await db.select(db.routineExercises).get()) (exerciseId: r.exerciseId, displayName: r.displayName),
    for (final r in await db.select(db.sessionExercises).get()) (exerciseId: r.exerciseId, displayName: r.displayName),
  ];
  final out = buildAliases(
    usedNames: used,
    myRoutines: await asset('assets/programs/my_routines.json'),
    canonicalProgram: await asset('assets/programs/min_max_canonical.json'),
    liftoffMap: await asset('assets/liftoff_name_map.json'),
  );
  // The other names our library has for it.
  for (final i in LibraryMeta.items) {
    final names = {...i.aliases}..remove(i.name);
    if (names.isNotEmpty) (out[i.id] ??= {}).addAll(names);
  }
  return out;
});

final routinesProvider = StreamProvider<List<RoutineWithExercises>>(
  (ref) => ref.watch(routineRepositoryProvider).watchRoutines(),
);

final activeSessionProvider = StreamProvider<ActiveSession?>(
  (ref) => ref.watch(sessionRepositoryProvider).watchActive(),
);

// ---------------------------------------------------------------------------
// Readiness & body
// ---------------------------------------------------------------------------

final dailyMetricsProvider = StreamProvider<List<DailyMetric>>(
  (ref) => ref.watch(readinessRepositoryProvider).watchDays(),
);

final todayReadinessProvider = Provider<ReadinessResult?>((ref) {
  final rows = ref.watch(dailyMetricsProvider).value;
  if (rows == null) return null;
  return ref.watch(readinessRepositoryProvider).computeFor(ref.watch(clockProvider)(), rows);
});

final gymRepositoryProvider = Provider((ref) => GymRepository(ref.watch(databaseProvider)));

/// Settings → My gym equipment (with per-exercise stack overrides).
final gymEquipmentProvider = StreamProvider<GymEquipment>((ref) => ref.watch(gymRepositoryProvider).watch());

/// The loads that exist for one exercise (gym equipment + weights logged on it).
final exerciseGridProvider = Provider.family<WeightGrid?, String>((ref, exerciseId) {
  final info = ref.watch(catalogProvider).value?[exerciseId];
  if (info == null) return null;
  return gridForExercise(ref.watch(gymEquipmentProvider).value ?? GymEquipment.defaults, ref.watch(historyProvider).value ?? TrainingHistory.empty, info);
});

/// The unit weights are shown in. The app stores kg; this is the one place a pounds setting would plug in.
final weightUnitProvider = Provider<WeightUnit>((ref) => WeightUnit.kg);

/// THE − / + of one exercise: its own step from settings, else the weights of your gym (without odd ones from the log, which would make the
/// buttons jump unevenly). Labels and moves both read this.
final exerciseStepsProvider = Provider.family<WeightSteps, String>((ref, exerciseId) {
  final own = ref.watch(currentSettingsProvider.select((s) => s.exerciseSteps[exerciseId]));
  final info = ref.watch(catalogProvider).value?[exerciseId];
  if (info == null) return WeightSteps(own: own);
  final grid = gridForExercise(ref.watch(gymEquipmentProvider).value ?? GymEquipment.defaults, TrainingHistory.empty, info);
  return WeightSteps(
    own: own,
    values: grid.values,
    fallback: defaultStepFor(equipment: info.equipment, name: info.name, isCustom: info.isCustom),
    maxLoad: grid.maxLoad,
    allowNegative: isAssisted(exerciseId),
  );
});

final formResetsProvider = StreamProvider<Map<String, FormReset>>((ref) => ref.watch(gymRepositoryProvider).watchResets());

/// Bodyweight trend (7-day average, 2–4 week slope) and nutrition from Apple Health.
final energyProvider = Provider<EnergyContext>((ref) {
  final weights = ref.watch(_allBodyWeightsProvider).value ?? const [];
  final days = ref.watch(dailyMetricsProvider).value ?? const [];
  return energyFrom(weights, days, ref.watch(clockProvider)());
});

final _allBodyWeightsProvider = StreamProvider<List<BodyWeight>>((ref) => ref.watch(bodyWeightRepositoryProvider).watchAll());

EnergyContext energyFrom(List<BodyWeight> weights, List<DailyMetric> days, DateTime now) => EnergyContext.compute(
      now: now,
      bodyweights: [for (final w in weights) (w.measuredAt, w.kg)],
      nutrition: [for (final d in days) DayNutrition(parseDayKey(d.date), kcal: d.dietaryKcal, proteinG: d.proteinG)],
    );

final latestBodyWeightProvider = StreamProvider<BodyWeight?>(
  (ref) => ref.watch(bodyWeightRepositoryProvider).watchLatest(),
);

final overloadedGroupsProvider = Provider<Set<Muscle>>((ref) {
  final history = ref.watch(historyProvider).value;
  if (history == null) return const {};
  return const TrainingLoad().overloaded(ref.watch(clockProvider)(), groupSetEntries(history));
});

final latestFreezesProvider = StreamProvider<Map<String, EgoFreeze>>(
  (ref) => ref.watch(freezeRepositoryProvider).watchAll().map(latestFreezes),
);

/// Freezes still running now, keyed by exercise id.
final activeFreezesProvider = Provider<Map<String, EgoFreeze>>((ref) {
  final now = ref.watch(clockProvider)();
  final all = ref.watch(latestFreezesProvider).value ?? const {};
  return {for (final e in all.entries) if (e.value.until.isAfter(now)) e.key: e.value};
});

/// Builds a fresh snapshot of everything the suggestion engine needs, as of now.
final coachContextBuilderProvider = Provider<Future<CoachContext> Function()>((ref) {
  return () async {
    final history = await ref.read(historyProvider.future);
    final now = ref.read(clockProvider)();
    final readinessRepo = ref.read(readinessRepositoryProvider);
    final readiness = readinessRepo.computeFor(now, await readinessRepo.allDays());
    final freezes = latestFreezes(await ref.read(freezeRepositoryProvider).all());
    final days = await readinessRepo.allDays();
    final band = readiness.calibrating ? null : readiness.band.name;
    return CoachContext(
      gym: await ref.read(gymRepositoryProvider).load(),
      formResets: await ref.read(gymRepositoryProvider).resets(),
      energy: energyFrom(await ref.read(bodyWeightRepositoryProvider).all(), days, now),
      recovery: computeRecovery(history, now: now, readinessBand: band),
      history: history,
      readiness: readiness,
      overloaded: const TrainingLoad().overloaded(now, groupSetEntries(history)),
      freezes: freezes,
      increments: ref.read(currentSettingsProvider).increments,
      now: now,
      bodyweight: (await ref.read(bodyWeightRepositoryProvider).latest())?.kg ?? 0,
      bodyweightLoaded: await ref.read(bodyweightLoadedIdsProvider.future),
      redStreak: _recentBands(readinessRepo, now, days).every((b) => b == ReadinessBand.red),
      deload: _deloadRunning(await ref.read(databaseProvider).getSetting(GymRepository.deloadUntilKey), now),
    );
  };
});

/// The readiness bands of the last [DeloadAdvisor.redDays] days, newest last; null for a day that says nothing.
List<ReadinessBand?> _recentBands(ReadinessRepository repo, DateTime now, List<DailyMetric> rows) => [
      for (var i = DeloadAdvisor.redDays - 1; i >= 0; i--)
        switch (repo.computeFor(addDays(now, -i), rows)) { final r when r.calibrating || r.missing.length == 3 => null, final r => r.band },
    ];

bool _deloadRunning(String? until, DateTime now) {
  final end = DateTime.tryParse(until ?? '');
  return end != null && now.isBefore(end);
}

/// The deload week state (accepted until / quiet until), live from the settings.
final deloadStateProvider = StreamProvider<({DateTime? until, DateTime? quiet})>(
  (ref) => ref.watch(databaseProvider).watchSettings().map(GymRepository.deloadFrom),
);

/// A deload week worth suggesting now (3+ exercises stalled or regressed this week, or Red three days in a row); null otherwise.
final deloadAdviceProvider = Provider<DeloadAdvice?>((ref) {
  final history = ref.watch(historyProvider).value;
  final rows = ref.watch(dailyMetricsProvider).value;
  final state = ref.watch(deloadStateProvider).value;
  if (history == null) return null;
  final now = ref.watch(clockProvider)();
  if (state?.until != null && now.isBefore(state!.until!)) return null;
  final repo = ref.watch(readinessRepositoryProvider);
  final bands = rows == null ? const <ReadinessBand?>[] : _recentBands(repo, now, rows);
  return DeloadAdvisor.advise(history: history, now: now, redStreakBands: bands, quietUntil: state?.quiet);
});

/// The coach inputs (readiness, recovery, nutrition, freezes…) a workout was planned with, kept for the
/// whole workout: a Health sync or a readiness refresh while you train never re-plans it.
class FrozenCoachNotifier extends Notifier<({int sessionId, CoachContext coach})?> {
  @override
  ({int sessionId, CoachContext coach})? build() => null;
  void freeze(int sessionId, CoachContext coach) => state = (sessionId: sessionId, coach: coach);
}

final frozenCoachProvider = NotifierProvider<FrozenCoachNotifier, ({int sessionId, CoachContext coach})?>(FrozenCoachNotifier.new);

/// The coach context for anything planned *during* workout [sessionId] (swapping an exercise, a form
/// reset, adding an exercise): the one the workout started with. After a cold restart mid-workout there is
/// none, so it is built once, then frozen.
final workoutCoachProvider = Provider<Future<CoachContext> Function(int sessionId)>((ref) {
  return (sessionId) async {
    final frozen = ref.read(frozenCoachProvider);
    if (frozen != null && frozen.sessionId == sessionId) return frozen.coach;
    final fresh = await ref.read(coachContextBuilderProvider)();
    ref.read(frozenCoachProvider.notifier).freeze(sessionId, fresh);
    return fresh;
  };
});

// ---------------------------------------------------------------------------
// Ranks
// ---------------------------------------------------------------------------

/// Every library exercise has a standard: the hand-made ones, else an estimated one (movement pattern + equipment).
/// Rebuilds when the library changes (a custom exercise is created) or a pattern is chosen.
final standardsProvider = FutureProvider<List<StrengthStandard>>((ref) async {
  final catalog = await ref.watch(catalogProvider.future);
  final patterns = ref.watch(currentSettingsProvider.select((s) => s.exercisePatterns));
  return RanksRepository.standardsFor(catalog, chosen: {
    for (final e in patterns.entries) if (MovementPattern.fromName(e.value) != null) e.key: MovementPattern.fromName(e.value)!,
  });
});

final bodyweightLoadedIdsProvider = FutureProvider<Set<String>>((ref) async {
  final standards = await ref.watch(standardsProvider.future);
  final catalog = await ref.watch(catalogProvider.future);
  return RanksRepository.bodyweightLoadedIds(standards, catalog);
});

/// Exercises hidden from ranking.
final rankExclusionsProvider = StreamProvider<Set<String>>((ref) => RankExclusions(ref.watch(databaseProvider)).watch());

/// Every weigh-in, for scoring each set at the bodyweight of its day.
final bodyweightTimelineProvider = StreamProvider<BodyweightTimeline>(
  (ref) => ref.watch(bodyWeightRepositoryProvider).watchAll().map(RanksRepository.timeline),
);

final ranksProvider = FutureProvider<RankSummary>((ref) async {
  final history = await ref.watch(historyProvider.future);
  final standards = await ref.watch(standardsProvider.future);
  final catalog = await ref.watch(catalogProvider.future);
  final routines = await ref.watch(routinesProvider.future);
  return RanksRepository.compute(
    history: history,
    standards: standards,
    catalog: catalog,
    bodyweights: await ref.watch(bodyweightTimelineProvider.future),
    now: ref.watch(clockProvider)(),
    excluded: await ref.watch(rankExclusionsProvider.future),
    myExerciseIds: {for (final r in routines) for (final e in r.exercises) e.exerciseId},
    displayNames: RanksRepository.displayNamesFor(catalog, [for (final r in routines) for (final e in r.exercises) (exerciseId: e.exerciseId, displayName: e.displayName)]),
  );
});

/// THE rank of one exercise, derived from the database by exercise id: finished history + the running workout's completed
/// sets + the standard + bodyweight + the on/off switch. Recomputes when a set is checked, unchecked, edited or deleted,
/// an exercise is added, swapped or removed, the bodyweight changes. No per-workout cache, no manual "add to ranking".
final exerciseRankStateProvider = Provider.family<ExerciseRankState, String>((ref, exerciseId) {
  final hidden = (ref.watch(rankExclusionsProvider).value ?? const <String>{}).contains(exerciseId);
  final standard = (ref.watch(standardsProvider).value ?? const <StrengthStandard>[]).where((s) => s.exerciseIds.contains(exerciseId)).firstOrNull;
  final baseline = ref.watch(ranksProvider).value?.exercises.where((r) => r.exerciseId == exerciseId).firstOrNull;
  final bodyweight = ref.watch(latestBodyWeightProvider).value?.kg ?? 0;
  final sets = [
    for (final e in ref.watch(activeSessionProvider).value?.exercises ?? const <ActiveExercise>[])
      if (e.row.exerciseId == exerciseId) ...e.sets,
  ];
  return ExerciseRankState(
    exerciseId: exerciseId,
    hidden: hidden,
    standard: standard,
    baseline: baseline,
    score: liveScore(baseline: baseline?.score, standard: standard, bodyweight: bodyweight, sets: sets),
    bodyweight: bodyweight,
  );
});

/// Today's bodyweight for projections: the mean of the last 7 days of weigh-ins (the latest one when there are none), 0 when unknown.
final currentBodyweightProvider = Provider<double>((ref) {
  final timeline = ref.watch(bodyweightTimelineProvider).value;
  return timeline == null ? 0 : timeline.recentAverage(ref.watch(clockProvider)());
});

/// What the rank-up target shows: the lift that reaches the next rank, or the bodyweight at which the current best set would.
enum RankTargetMode { lift, bodyweight }

class RankTargetModeNotifier extends Notifier<RankTargetMode> {
  @override
  RankTargetMode build() => RankTargetMode.lift;

  void set(RankTargetMode mode) => state = mode;
}

final rankTargetModeProvider = NotifierProvider<RankTargetModeNotifier, RankTargetMode>(RankTargetModeNotifier.new);

/// Overall, region and muscle rank over time (weekly), rebuilt from the whole history, Liftoff import included.
final rankEvolutionProvider = FutureProvider<List<RankPoint>>((ref) async {
  final history = await ref.watch(historyProvider.future);
  final routines = await ref.watch(routinesProvider.future);
  final catalog = await ref.watch(catalogProvider.future);
  return rankEvolution(
    history: history,
    standards: await ref.watch(standardsProvider.future),
    catalog: catalog,
    bodyweights: await ref.watch(bodyweightTimelineProvider.future),
    excluded: await ref.watch(rankExclusionsProvider.future),
    now: ref.watch(clockProvider)(),
    displayNames: RanksRepository.displayNamesFor(catalog, [for (final r in routines) for (final e in r.exercises) (exerciseId: e.exerciseId, displayName: e.displayName)]),
  );
});

// ---------------------------------------------------------------------------
// XP, streaks, quests, achievements
// ---------------------------------------------------------------------------

final totalXpProvider = StreamProvider<int>((ref) => ref.watch(gamificationRepositoryProvider).watchTotalXp());

final levelProvider = Provider<LevelInfo>((ref) => levelFor(ref.watch(totalXpProvider).value ?? 0));

/// Streak carried over from Liftoff (setting `streak_offset`), if any.
final streakOffsetProvider = StreamProvider<StreakOffset?>(
  (ref) => ref.watch(databaseProvider).watchSettings().map((m) => StreakOffset.decode(m[StreakOffset.settingKey])),
);

/// Bumps at every local midnight and when the app comes back to the foreground, so anything computed
/// from "today" (the streak counts a rest day at midnight) refreshes without a restart.
class DayTickNotifier extends Notifier<int> {
  Timer? _timer;

  @override
  int build() {
    ref.onDispose(() => _timer?.cancel());
    _arm();
    return 0;
  }

  void _arm() {
    _timer?.cancel();
    final now = ref.read(clockProvider)();
    final next = DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(next.difference(now) + const Duration(seconds: 1), () {
      bump();
    });
  }

  void bump() {
    state++;
    _arm();
  }
}

final dayTickProvider = NotifierProvider<DayTickNotifier, int>(DayTickNotifier.new);

/// Liftoff-style day streak: today counts once a workout is finished, a rest day counts at midnight,
/// and it is lost when a 3rd day in a row ends without a workout.
final dayStreakProvider = Provider<DayStreak?>((ref) {
  ref.watch(dayTickProvider);
  final history = ref.watch(historyProvider).value;
  if (history == null) return null;
  return const DayStreakCalculator().compute(
    workoutStarts: [...streakWorkoutStarts(history), ...importedStarts(ref)],
    now: ref.watch(clockProvider)(),
    offset: ref.watch(streakOffsetProvider).value,
    shieldDays: ref.watch(shieldDaysProvider),
  );
});

/// Calendar marks: workout days (dumbbell) and the rest days that kept the streak alive (moon).
final streakMarksProvider = Provider<Map<DateTime, StreakDayMark>>((ref) {
  ref.watch(dayTickProvider);
  final history = ref.watch(historyProvider).value;
  if (history == null) return const {};
  return streakDayMarks(
    workoutStarts: [...streakWorkoutStarts(history), ...importedStarts(ref)],
    now: ref.watch(clockProvider)(),
    offset: ref.watch(streakOffsetProvider).value,
    shieldDays: ref.watch(shieldDaysProvider),
  );
});

/// When to remind about the streak (18:00 on the last-chance day), or null.
final streakReminderProvider = Provider<({DateTime at, String body})?>((ref) {
  final s = ref.watch(dayStreakProvider);
  if (s == null) return null;
  return streakReminderPlan(s, ref.watch(clockProvider)(), enabled: ref.watch(currentSettingsProvider).streakReminder);
});

final disciplineProvider = Provider<double?>((ref) {
  final history = ref.watch(historyProvider).value;
  if (history == null) return null;
  return disciplineLast30(history, ref.watch(clockProvider)());
});

class QuestProgress {
  const QuestProgress(this.quest, this.progress);
  final StoredQuest quest;
  final int progress;
  bool get done => quest.row.completedAt != null || progress >= quest.def.target;
}

/// Nights of 7+ hours of sleep, by day (yyyy-MM-dd), from the Health data synced so far.
Map<String, double> sleepByDay(Iterable<DailyMetric> days) => sleepByDayRows(days);

/// Generates this week's challenges on first access, then streams them with live progress.
final questsProvider = StreamProvider<List<QuestProgress>>((ref) async* {
  final now = ref.watch(clockProvider)();
  final repo = ref.watch(gamificationRepositoryProvider);
  final bodyweight = ref.watch(latestBodyWeightProvider).value?.kg ?? 0;
  final bwIdsFuture = ref.watch(bodyweightLoadedIdsProvider.future);
  final historyFuture = ref.watch(historyProvider.future);
  final days = ref.watch(dailyMetricsProvider).value ?? const <DailyMetric>[];
  final history = await historyFuture;
  if (!ref.mounted) return; // rebuilt while waiting: the new build takes over
  final recent = await repo.previousQuestIds(now);
  if (!ref.mounted) return;
  await repo.ensureQuests(
    now,
    (existing, missing) => const QuestEngine().generate(
      QuestGenInput(
        weekStart: weekStart(now),
        recentIds: recent,
        exclude: existing,
        hasSleepData: days.any((d) => d.sleepMinutes != null),
        hasReadinessData: days.any((d) => d.readinessScore != null) || history.sessions.any((s) => s.readinessBand != null),
      ),
      count: missing,
    ),
  );
  final sleep = sleepByDay(days);
  final monday = weekStart(now);
  var nights = 0;
  for (var i = 0; i < 7; i++) {
    final m = sleep[dayKey(addDays(monday, i))];
    if (m != null && m >= 420) nights++;
  }
  final bwIds = await bwIdsFuture;
  if (!ref.mounted) return; // rebuilt while waiting
  final prs = findPrs(history, bodyweightLoaded: bwIds, bodyweight: bodyweight);
  final week = weekActivity(history, now, prs: prs, sleepNights: nights);
  yield* repo.watchQuests(now).map((qs) => [
        for (final q in qs) QuestProgress(q, const QuestEngine().progress(q.def, week)),
      ]);
});

class AchievementState {
  const AchievementState(this.def, this.unlockedAt, this.progress);
  final AchievementDef def;
  final DateTime? unlockedAt;
  final double progress;
}

final achievementStatsProvider = FutureProvider<AchievementStats>((ref) async {
  final history = await ref.watch(historyProvider.future);
  final ranks = await ref.watch(ranksProvider.future);
  final bwIds = await ref.watch(bodyweightLoadedIdsProvider.future);
  final bw = ref.watch(latestBodyWeightProvider).value?.kg ?? 0;
  final routines = await ref.watch(routinesProvider.future);
  final cardio = await ref.watch(cardioAchievementStatsProvider.future);
  return buildAchievementStats(
    history: history,
    longestStreakDays: ref.watch(dayStreakProvider)?.longestDays ?? 0,
    totalXp: ref.watch(totalXpProvider).value ?? 0,
    prCount: findPrs(history, bodyweightLoaded: bwIds, bodyweight: bw).length,
    ranks: ranks,
    sleepMinutesByDay: sleepByDay(ref.watch(dailyMetricsProvider).value ?? const <DailyMetric>[]),
    routineIds: {for (final r in routines) r.routine.id},
  ).withCardio(
    zone2: cardio.zone2Hours,
    vo2: cardio.vo2Gain,
    imported: cardio.importedSessions,
    planSessions: cardio.planSessions,
    planWeeks: cardio.planWeeks,
    plansDone: cardio.plansDone,
    hybrid: ref.watch(hybridAthleteProvider),
  );
});

final _unlockedProvider = StreamProvider<Map<String, DateTime>>(
  (ref) => ref.watch(gamificationRepositoryProvider).watchUnlocked(),
);

final achievementsProvider = FutureProvider<List<AchievementState>>((ref) async {
  final defs = await GamificationRepository.loadAchievementDefs();
  final unlocked = ref.watch(_unlockedProvider).value ?? const {};
  final stats = await ref.watch(achievementStatsProvider.future);
  const eval = AchievementEvaluator();
  return [
    for (final d in defs) AchievementState(d, unlocked[d.key], unlocked.containsKey(d.key) ? 1 : eval.progress(d, stats)),
  ];
});

/// What praise a workout has had already (session id → exercises praised and how many in all): the moderate-rate rule needs it
/// to survive the workout screen being closed and reopened.
class PraiseState {
  const PraiseState({this.exercises = const {}, this.count = 0});
  final Set<int> exercises;
  final int count;
}

class PraiseNotifier extends Notifier<Map<int, PraiseState>> {
  @override
  Map<int, PraiseState> build() => const {};

  void record(int sessionId, int exerciseKey) {
    final cur = state[sessionId] ?? const PraiseState();
    state = {...state, sessionId: PraiseState(exercises: {...cur.exercises, exerciseKey}, count: cur.count + 1)};
  }
}

final praiseProvider = NotifierProvider<PraiseNotifier, Map<int, PraiseState>>(PraiseNotifier.new);

/// Result of the last finished session, shown on the summary screen.
final lastSummaryProvider = NotifierProvider<LastSummaryNotifier, SessionSummary?>(LastSummaryNotifier.new);

class LastSummaryNotifier extends Notifier<SessionSummary?> {
  @override
  SessionSummary? build() => null;

  void set(SessionSummary? s) => state = s;
}

// ---------------------------------------------------------------------------
// Health sync
// ---------------------------------------------------------------------------

class HealthSyncState {
  const HealthSyncState({this.syncing = false, this.lastSync, this.lastResult, this.error});
  final bool syncing;
  final DateTime? lastSync;
  final SyncResult? lastResult;
  final String? error;
}

final healthSyncProvider = NotifierProvider<HealthSyncNotifier, HealthSyncState>(HealthSyncNotifier.new);

class HealthSyncNotifier extends Notifier<HealthSyncState> {
  @override
  HealthSyncState build() => const HealthSyncState();

  Future<void> sync({int days = 45}) async {
    if (state.syncing) return;
    state = HealthSyncState(syncing: true, lastSync: state.lastSync, lastResult: state.lastResult);
    try {
      final now = ref.read(clockProvider)();
      final result = await ref.read(readinessRepositoryProvider).sync(ref.read(healthSourceProvider), now: now, days: days);
      state = HealthSyncState(lastSync: now, lastResult: result);
    } catch (e, st) {
      ErrorLog.instance.recordCaught(e, st);
      state = HealthSyncState(lastSync: state.lastSync, lastResult: state.lastResult, error: '$e');
    }
  }
}

/// Runs once at startup: moves rank-dependent state onto the current ladder.
final rankLadderMigrationProvider = FutureProvider<LadderMigration>((ref) async {
  final stats = await ref.read(achievementStatsProvider.future);
  final bodyweights = await ref.read(bodyweightTimelineProvider.future);
  return migrateRankLadder(
    db: ref.read(databaseProvider),
    stats: stats,
    defs: await GamificationRepository.loadAchievementDefs(),
    now: ref.read(clockProvider)(),
    ranksKnown: !bodyweights.isEmpty,
  );
});

/// Working sets per group: last 7 days vs. weekly average of the 4 weeks before (body-graph heatmap).
final groupVolumeProvider = Provider<Map<Muscle, GroupVolume>>((ref) {
  final history = ref.watch(historyProvider).value;
  if (history == null) return const {};
  final now = ref.watch(clockProvider)();
  final direct = const TrainingLoad().counts(now, groupSetEntries(history)), helping = const TrainingLoad().counts(now, helpingSetEntries(history));
  return {for (final m in Muscle.values) m: GroupVolume(recentSets: direct[m]!.$1, weeklyAverage: direct[m]!.$2, helpingSets: helping[m]!.$1, helpingAverage: helping[m]!.$2)};
});

/// Muscle recovery now (display only; suggestions never read it). Today's readiness band scales the
/// recovery speed; while readiness is calibrating it counts as Green.
final recoveryProvider = Provider<RecoveryState?>((ref) {
  final history = ref.watch(historyProvider).value;
  if (history == null) return null;
  final r = ref.watch(todayReadinessProvider);
  return computeRecovery(history, now: ref.watch(clockProvider)(), readinessBand: r == null || r.calibrating ? null : r.band.name, cardio: ref.watch(cardioFatigueProvider));
});

// ---------------------------------------------------------------------------
// Program (Min-Max Phase 2)
// ---------------------------------------------------------------------------

final programRepositoryProvider = Provider((ref) => ProgramRepository(ref.watch(databaseProvider)));

final programProvider = FutureProvider<Program>((ref) => ProgramRepository(ref.watch(databaseProvider)).current());


