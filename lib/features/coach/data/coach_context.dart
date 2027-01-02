import '../../../core/db/database.dart';
import '../../../core/domain/equipment.dart';
import '../../../core/domain/gym.dart';
import '../../../core/domain/load_types.dart';
import '../../../core/domain/history.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/domain/plates.dart';
import '../../../core/domain/training.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/domain/load_kinds.dart';
import '../../library/domain/v2/library_meta.dart';
import '../../readiness/domain/readiness.dart';
import '../../recovery/domain/recovery.dart';
import '../domain/energy.dart';
import '../domain/suggestion_engine.dart';
import '../../workout/domain/drop_suggestions.dart' show failureAllowed;

class EgoFreezeRepository {
  EgoFreezeRepository(this._db);
  final AppDatabase _db;

  Stream<List<EgoFreeze>> watchAll() => _db.select(_db.egoFreezes).watch();

  Future<List<EgoFreeze>> all() => _db.select(_db.egoFreezes).get();

  Future<void> add({required String exerciseId, required DateTime start, required DateTime until, required double baseWeight, required String reason}) =>
      _db.into(_db.egoFreezes).insert(EgoFreezesCompanion.insert(
            exerciseId: exerciseId,
            startedAt: start,
            until: until,
            baseWeight: baseWeight,
            reason: reason,
          ));

  Future<void> deleteAll() => _db.delete(_db.egoFreezes).go();
}

/// Most recent freeze per exercise.
Map<String, EgoFreeze> latestFreezes(Iterable<EgoFreeze> rows) {
  final out = <String, EgoFreeze>{};
  for (final f in rows) {
    final cur = out[f.exerciseId];
    if (cur == null || f.startedAt.isAfter(cur.startedAt)) out[f.exerciseId] = f;
  }
  return out;
}

/// Turns today's readiness + training load into the per-exercise readiness the engine uses.
ExerciseReadiness exerciseReadiness(ReadinessResult? today, Set<Muscle> overloaded, MuscleTargets targets) {
  final score = today?.coachScore ?? ReadinessCalculator.neutralScore;
  final groups = [
    for (final g in targets.primary)
      if (overloaded.contains(g)) g.label,
  ];
  return ExerciseReadiness(score: score, calibrating: today?.calibrating ?? false, loadPenaltyGroups: groups);
}

/// Everything the suggestion engine needs at a point in time.
class CoachContext {
  CoachContext({
    required this.history,
    required this.readiness,
    required this.overloaded,
    required this.freezes,
    required this.increments,
    required this.now,
    this.bodyweight = 0,
    this.bodyweightLoaded = const {},
    this.gym = GymEquipment.defaults,
    this.energy = EnergyContext.none,
    this.recovery,
    this.formResets = const {},
    this.deload = false,
    this.redStreak = false,
  });

  final TrainingHistory history;
  final ReadinessResult? readiness;
  final Set<Muscle> overloaded;
  final Map<String, EgoFreeze> freezes;
  final Increments increments;
  final DateTime now;

  /// Latest bodyweight and the exercises whose load is relative to it (pull-ups, dips, assisted).
  final double bodyweight;
  final Set<String> bodyweightLoaded;

  /// Settings → My gym equipment: suggestions only land on weights that exist.
  final GymEquipment gym;

  /// Bodyweight trend and nutrition (Apple Health).
  final EnergyContext energy;

  /// Muscle recovery now; Fatigued prime movers may soften a suggestion by one step.
  final RecoveryState? recovery;
  final Map<String, FormReset> formResets;

  /// A deload week you accepted is running: weights about 87.5 %, 3 reps before failure, not a base for progression.
  final bool deload;

  /// Readiness has been Red for [DeloadAdvisor.redDays] days in a row.
  final bool redStreak;

  /// The same context with other gym equipment (a Weight steps change during a workout: the one exception to the frozen plan).
  CoachContext withGym(GymEquipment g) => CoachContext(
        history: history,
        readiness: readiness,
        overloaded: overloaded,
        freezes: freezes,
        increments: increments,
        now: now,
        bodyweight: bodyweight,
        bodyweightLoaded: bodyweightLoaded,
        gym: g,
        energy: energy,
        recovery: recovery,
        formResets: formResets,
        deload: deload,
        redStreak: redStreak,
      );

  /// The loads that exist for [info]: the gym's grid plus every weight logged on it.
  WeightGrid gridFor(ExerciseInfo info) => gridForExercise(gym, history, info);

  /// How the weight changes between sets of [info] (plates to move, or a pin / another dumbbell).
  LoadModel modelFor(ExerciseInfo info) => gym.modelFor(info.id, gym.resolveType(info.id, kind: info.equipmentKind, type: loadTypeOf(info), assisted: isAssisted(info.id)));

  static const _engine = SuggestionEngine();

  FreezeState? freezeFor(String exerciseId) {
    final f = freezes[exerciseId];
    if (f == null) return null;
    final s = FreezeState(until: f.until, baseWeight: f.baseWeight);
    return s.isActive(now) ? s : null;
  }

  Suggestion suggest(
    ExerciseInfo info,
    RepRange range,
    int targetSets,
    int targetRir, {
    List<int>? efforts,
    int earlierToday = 0,
    Iterable<RepRange> slots = const [],
    bool slotAllowsFailure = true,
  }) =>
      _engine.suggest(SuggestionInput(
        failureAllowed: failureAllowed(exerciseName: info.name, slotAllowsFailure: slotAllowsFailure),
        range: range,
        targetSets: targetSets,
        targetRir: targetRir,
        efforts: efforts,
        earlierToday: earlierToday,
        deload: deload,
        redStreak: redStreak,
        model: modelFor(info),
        increment: increments.of(info.equipmentKind),
        equipment: info.equipmentKind,
        history: history.logsForRange(info.id, range, slots: slots),
        readiness: exerciseReadiness(readiness, overloaded, info.targets),
        now: now,
        freeze: freezeFor(info.id),
        bodyweight: bodyweightLoaded.contains(info.id) ? bodyweight : 0,
        assisted: isAssisted(info.id),
        rangeMatched: history.logsFor(info.id).isEmpty || history.hasLogsAtRange(info.id, range, slots: slots),
        grid: gridFor(info),
        compound: info.isCompound,
        fatigued: [
          if (recovery != null)
            for (final m in fatiguedMuscles(recovery!, info.targets)) m.label,
        ],
        energy: energy,
        formReset: formResets[info.id],
      ));
}

/// How [info] is loaded (before any override from the exercise menu).
/// The library's load type (v2 entries carry their own; my exercises keep the type they had), else classified from name and equipment.
LoadType loadTypeOf(ExerciseInfo info) =>
    LibraryMeta.of(info.id)?.load ?? classifyLoad(name: info.name, equipment: info.equipment, assisted: isAssisted(info.id));

/// The loads that exist for [info]: the gym's grid plus every working weight you've logged on it.
WeightGrid gridForExercise(GymEquipment gym, TrainingHistory history, ExerciseInfo info) => gym.gridFor(
      exerciseId: info.id,
      kind: info.equipmentKind,
      type: loadTypeOf(info),
      assisted: isAssisted(info.id),
      logged: [for (final l in history.logsFor(info.id)) for (final s in l.sets) if (!s.isWarmup) snapNoise(s.weight)],
    );

/// Working sets per session exercise, attributed to its primary groups (training-load modifier).
List<GroupSetEntry> groupSetEntries(TrainingHistory history) => [
      for (final s in history.sessions)
        for (final e in s.exercises)
          if (e.workingSets.isNotEmpty)
            GroupSetEntry(date: s.startedAt, groups: e.targets.primary, sets: e.workingSets.length),
    ];

/// The same for the muscles each exercise only helps with (contribution under a half). Shown in Volume; the coach never reads it.
List<GroupSetEntry> helpingSetEntries(TrainingHistory history) => [
      for (final s in history.sessions)
        for (final e in s.exercises)
          if (e.workingSets.isNotEmpty) GroupSetEntry(date: s.startedAt, groups: e.targets.secondary, sets: e.workingSets.length),
    ];
