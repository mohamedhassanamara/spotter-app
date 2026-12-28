import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../../../core/content.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/training.dart';
import '../../../core/settings/app_settings.dart';
import '../../library/data/exercise_repository.dart';
import '../../library/domain/exercise_info.dart';
import '../domain/program.dart';

/// Legacy: the Monday of program week 1. Week tracking is gone; [ProgramRepository.ensureCanonicalWeek] deletes it.
const String programStartKey = 'program_start_monday';
const String routinesInstalledKey = 'program_routines_installed';

class ProgramRepository {
  ProgramRepository(this._db);
  final AppDatabase _db;

  static Program? _cache;

  @visibleForTesting
  static void forget() => _cache = null;

  static Future<Program> load() async =>
      _cache ??= switch (await Content.ownerText('assets/programs/min_max_canonical.json')) {
        final String text => Program.fromJson(jsonDecode(text) as Map<String, dynamic>),
        null => Program.none,
      };

  static const keptKey = 'kept_prescriptions';

  /// The program behind the routines of [_db]: the bundled one where there is one, else what [keepPrescriptions] read back.
  Future<Program> current() async {
    final own = await load();
    if (own.days.isNotEmpty) return own;
    final kept = await _db.getSetting(keptKey);
    if (kept == null) return Program.none;
    final doc = jsonDecode(kept) as Map<String, dynamic>;
    return Program.kept(
      [for (final j in (doc['slots'] as List<dynamic>).cast<Map<String, dynamic>>()) _keptSlot(j)],
      {
        for (final e in (doc['warmups'] as Map<String, dynamic>).entries)
          int.parse(e.key): [for (final s in (e.value as List<dynamic>).cast<List<dynamic>>()) WarmupStep(s[0] as int, IntRange(s[1] as int, s[2] as int))],
      },
    );
  }

  static ProgramSlot _keptSlot(Map<String, dynamic> j) {
    final range = RepRange(j['min'] as int, j['max'] as int), warm = j['warm'] as int, rest = j['rest'] as int;
    return ProgramSlot(
      id: j['id'] as String,
      day: 'kept',
      exercise: j['name'] as String,
      superset: null,
      warmupSets: IntRange(warm, warm),
      workingSets: j['sets'] as int,
      repRange: range,
      perSide: false,
      repText: '$range',
      rest: rest == 0 ? null : RestPrescription(minSeconds: rest, maxSeconds: rest, text: rest % 60 == 0 ? '${rest ~/ 60} min' : '$rest s'),
      substitutions: const [],
      notes: j['notes'] as String? ?? '',
      rir0AttemptFailure: j['fail'] as bool? ?? true,
      rir: (j['rir'] as List<dynamic>).cast<int?>(),
    );
  }

  /// Startup step, once, in a build that carries no program: routines installed by an earlier version take their sets from program
  /// slots, and those are gone with the program. What each slot prescribes (sets, rep range, effort, warm-ups, rest) is still on the
  /// phone, in the routine and in the workouts done with it: read it back and keep it, so the routines go on exactly as they were.
  static Future<bool> keepPrescriptions(AppDatabase db) async {
    if (await db.getSetting(keptKey) != null) return false;
    final rows = await (db.select(db.routineExercises)
          ..where((t) => t.programSlots.isNotNull())
          ..orderBy([(t) => OrderingTerm.asc(t.position), (t) => OrderingTerm.asc(t.id)]))
        .get();
    // Nothing to keep (yet): a phone that starts with this version.
    if (rows.isEmpty) return false;
    final compound = {for (final e in await db.select(db.exercises).get()) e.id: ExerciseRepository.toInfo(e).isCompound};
    final kept = <String, Map<String, Object?>>{};
    for (final row in rows) {
      final slots = decodeSlots(row.programSlots);
      if (slots.isEmpty || slots.every(kept.containsKey)) continue;
      final done = await (db.select(db.sessionExercises).join([innerJoin(db.sessions, db.sessions.id.equalsExp(db.sessionExercises.sessionId))])
            ..where(db.sessionExercises.programSlots.equals(row.programSlots!))
            ..orderBy([OrderingTerm.desc(db.sessions.startedAt)])
            ..limit(8))
          .map((r) => r.readTable(db.sessionExercises))
          .get();
      List<List<WorkoutSet>>? groups;
      int? warm;
      for (final e in done) {
        final sets = await (db.select(db.workoutSets)
              ..where((t) => t.sessionExerciseId.equals(e.id) & t.setType.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
        // The first workout of an exercise (finding the weight) had no warm-ups by rule: it says nothing about them.
        final w = sets.where((s) => s.isWarmup).length;
        if (e.suggestionKind != 'calibration' && (warm == null || w > warm)) warm = w;
        if (groups != null) continue;
        final by = <List<WorkoutSet>>[];
        for (final s in sets.where((s) => !s.isWarmup && s.targetRepMin != null && s.targetRepMax != null)) {
          final last = by.lastOrNull?.last;
          if (last == null || last.targetRepMin != s.targetRepMin || last.targetRepMax != s.targetRepMax) by.add([]);
          by.last.add(s);
        }
        // One group of sets per slot; a workout with other rep ranges typed in says nothing about the slots.
        if (by.length == slots.length) groups = by;
      }
      final overridden = row.overrideRepMin != null;
      for (var i = 0; i < slots.length; i++) {
        final g = groups?[i];
        // Without a workout to read from: every set as the routine row says.
        if (g == null && i > 0) break;
        final fromRow = g == null || (i == 0 && !overridden);
        kept.putIfAbsent(
          slots[i],
          () => {
            'id': slots[i],
            'name': row.programExercise ?? row.displayName ?? '',
            'sets': g?.length ?? row.targetSets,
            'min': fromRow ? row.repMin : g.first.targetRepMin,
            'max': fromRow ? row.repMax : g.first.targetRepMax,
            'rir': g == null ? List.filled(row.targetSets, row.targetRir) : [for (final s in g) s.targetRir],
            'warm': warm ?? (row.position == 0 || (compound[row.exerciseId] ?? false) ? 2 : 1),
            'rest': row.restSeconds,
          },
        );
      }
    }
    await db.putSetting(keptKey, jsonEncode({'slots': kept.values.toList(), 'warmups': await _keptWarmups(db)}));
    return true;
  }

  /// The warm-up steps used so far, by how many there were: the share of the first working set's weight (the middle one of all, to the
  /// nearest 5 %: each was rounded to weights that exist) and the reps.
  static Future<Map<String, List<List<int>>>> _keptWarmups(AppDatabase db) async {
    final rows = await db.customSelect(
      'SELECT w.session_exercise_id AS ex, w.is_warmup AS warm, COALESCE(w.suggested_weight, w.weight) AS kg, w.target_rep_min AS lo, w.target_rep_max AS hi '
      'FROM workout_sets w JOIN session_exercises e ON e.id = w.session_exercise_id '
      'WHERE e.program_slots IS NOT NULL AND w.set_type IS NULL ORDER BY w.session_exercise_id, w.position',
    ).get();
    final by = <int, List<QueryRow>>{};
    for (final r in rows) {
      (by[r.read<int>('ex')] ??= []).add(r);
    }
    final steps = <int, List<List<(double, int, int)>>>{};
    for (final sets in by.values) {
      final warm = sets.takeWhile((s) => s.read<bool>('warm')).toList();
      final work = sets.length > warm.length ? sets[warm.length].read<double>('kg') : 0;
      // Light lifts say little: a step of the weights is a big share of them.
      if (warm.isEmpty || work < 20 || warm.any((s) => s.read<double>('kg') <= 0 || s.readNullable<int>('lo') == null)) continue;
      final at = steps[warm.length] ??= [for (final _ in warm) []];
      for (var i = 0; i < warm.length; i++) {
        at[i].add((warm[i].read<double>('kg') / work, warm[i].read<int>('lo'), warm[i].read<int>('hi')));
      }
    }
    return {
      for (final e in steps.entries)
        '${e.key}': [
          for (final step in e.value)
            () {
              final middle = ([...step]..sort((a, b) => a.$1.compareTo(b.$1)))[step.length ~/ 2];
              return [((middle.$1 * 20).round() * 5).clamp(5, 95), step.last.$2, step.last.$3];
            }(),
        ],
    };
  }

  static Future<Map<String, dynamic>> loadMyRoutines() async =>
      jsonDecode(await Content.ownerText('assets/programs/my_routines.json') ?? '{"routines":[]}') as Map<String, dynamic>;

  /// Settings key recording that the canonical-week conversion ran (value: the canonical week).
  static const canonicalWeekKey = 'program_canonical_week';

  /// Startup step: converts state from the 12-week era to the one fixed week, once.
  /// - the program-start setting (week tracking) is deleted;
  /// - routine rows that follow the program take the canonical RIR of their first slot;
  /// - in a workout in progress, sets the program created automatically are cleaned up: pending drop,
  ///   myo and hold sets that carry a program technique are deleted, and pending working sets lose
  ///   their technique tag. Completed sets and everything in history are untouched.
  static Future<bool> ensureCanonicalWeek(AppDatabase db, {Program? program}) async {
    final p = program ?? await load();
    final week = '${p.canonicalWeek}';
    if (await db.getSetting(canonicalWeekKey) == week) return false;
    await db.transaction(() async {
      await db.deleteSetting(programStartKey);
      for (final r in await (db.select(db.routineExercises)..where((t) => t.programSlots.isNotNull())).get()) {
        final slot = p.slot(decodeSlots(r.programSlots).firstOrNull ?? '');
        final rir = slot?.rir.firstOrNull;
        if (rir != null && rir != r.targetRir) {
          await (db.update(db.routineExercises)..where((t) => t.id.equals(r.id))).write(RoutineExercisesCompanion(targetRir: Value(rir)));
        }
      }
      final active = await (db.select(db.sessions)..where((t) => t.status.equals('active'))).get();
      for (final session in active) {
        final exIds = [
          for (final e in await (db.select(db.sessionExercises)..where((t) => t.sessionId.equals(session.id))).get()) e.id,
        ];
        if (exIds.isEmpty) continue;
        await (db.delete(db.workoutSets)
              ..where((t) =>
                  t.sessionExerciseId.isIn(exIds) & t.completed.equals(false) & t.technique.isNotNull() & t.setType.isIn(['drop', 'myo', 'hold'])))
            .go();
        await (db.update(db.workoutSets)
              ..where((t) => t.sessionExerciseId.isIn(exIds) & t.completed.equals(false) & t.technique.isNotNull() & t.setType.isNull()))
            .write(const WorkoutSetsCompanion(technique: Value(null)));
        await (db.update(db.sessionExercises)..where((t) => t.id.isIn(exIds))).write(const SessionExercisesCompanion(programWeek: Value(null)));
      }
      await db.putSetting(canonicalWeekKey, week);
    });
    return true;
  }

  static const setCountsKey = 'routine_set_counts_restored';

  /// What [ensureRoutineSetCounts] restored, e.g. ["Upper · Dumbbell Incline Y Raise: 2 → 3"].
  static Future<List<String>> restoredSetCounts(AppDatabase db) async {
    final raw = await db.getSetting(setCountsKey);
    if (raw == null || raw.isEmpty || raw == '[]') return const [];
    return (jsonDecode(raw) as List<dynamic>).cast<String>();
  }

  /// Startup step, once: an earlier Red day removed a working set, and "Update routine" could save
  /// that lower count into the routine. Restores a program row to its count in `my_routines.json`
  /// when the evidence says so: the row has fewer sets than defined, and a finished session linked
  /// to it was a Red-day session (technique day) with exactly that many working sets. Your own set
  /// changes (no Red-day trace) are left alone.
  static Future<List<String>> ensureRoutineSetCounts(AppDatabase db, {Map<String, dynamic>? definition}) async {
    if (await db.getSetting(setCountsKey) != null) return const [];
    final def = definition ?? await loadMyRoutines();
    final fixed = <String>[];
    await db.transaction(() async {
      for (final routine in await db.select(db.routines).get()) {
        final defRoutine = (def['routines'] as List<dynamic>).cast<Map<String, dynamic>>().where((r) => r['name'] == routine.name).firstOrNull;
        if (defRoutine == null) continue;
        final rows = await (db.select(db.routineExercises)..where((t) => t.routineId.equals(routine.id))).get();
        for (final row in rows) {
          final slots = decodeSlots(row.programSlots);
          if (slots.isEmpty) continue;
          final defRow = (defRoutine['exercises'] as List<dynamic>)
              .cast<Map<String, dynamic>>()
              .where((e) => (e['program_slots'] as List<dynamic>).cast<String>().join(',') == slots.join(','))
              .firstOrNull;
          final want = (defRow?['sets'] as num?)?.toInt();
          if (want == null || row.targetSets >= want) continue;
          final linked = await (db.select(db.sessionExercises).join([
            innerJoin(db.sessions, db.sessions.id.equalsExp(db.sessionExercises.sessionId)),
          ])
                ..where(db.sessionExercises.routineExerciseId.equals(row.id) & db.sessions.status.equals('finished')))
              .get();
          var redDay = false;
          for (final l in linked) {
            final e = l.readTable(db.sessionExercises);
            final technique = e.suggestionJson != null && (jsonDecode(e.suggestionJson!) as Map<String, dynamic>)['technique'] == true;
            if (!technique) continue;
            final working = await (db.select(db.workoutSets)
                  ..where((t) => t.sessionExerciseId.equals(e.id) & t.isWarmup.equals(false) & t.setType.isNull()))
                .get();
            if (working.length == row.targetSets) redDay = true;
          }
          if (!redDay) continue;
          await (db.update(db.routineExercises)..where((t) => t.id.equals(row.id))).write(RoutineExercisesCompanion(targetSets: Value(want)));
          fixed.add('${routine.name} · ${row.displayName ?? row.exerciseId}: ${row.targetSets} → $want');
        }
      }
      await db.putSetting(setCountsKey, jsonEncode(fixed));
    });
    return fixed;
  }

  static const singleArmReverseFlyKey = 'pull_single_arm_reverse_fly';
  static const singleArmReverseFlyId = 'liftoff_one_arm_machine_reverse_fly';

  /// Startup step, once: the Pull routine's Machine Reverse Fly becomes Machine Single-Arm Reverse Fly
  /// (the program's 1-Arm Reverse Pec Deck), same position, same program slots (1×20 + 1×10). Your own
  /// edits to the row (set count, rest, target reps) are left alone; only the exercise changes.
  static Future<bool> ensureSingleArmReverseFly(AppDatabase db) async {
    if (await db.getSetting(singleArmReverseFlyKey) != null) return false;
    if (await (db.select(db.exercises)..where((t) => t.id.equals(singleArmReverseFlyId))).getSingleOrNull() == null) return false;
    await db.transaction(() async {
      final rows = await (db.select(db.routineExercises)..where((t) => t.exerciseId.equals('Reverse_Machine_Flyes'))).get();
      for (final r in rows) {
        await (db.update(db.routineExercises)..where((t) => t.id.equals(r.id))).write(const RoutineExercisesCompanion(
          exerciseId: Value(singleArmReverseFlyId),
          displayName: Value('Machine Single-Arm Reverse Fly'),
        ));
      }
      await db.putSetting(singleArmReverseFlyKey, DateTime.now().toIso8601String());
    });
    return true;
  }

  static const supersetsKey = 'program_supersets_applied';

  /// Startup step, once: builds the program's supersets (S1/S2/S3 on Arms) into existing routines
  /// without reinstalling them. Rows are grouped by their first slot's label, in routine order, and
  /// take the program's rest rule (no rest on the first of a pair, the listed rest after the second).
  /// Other fields (your set counts, swaps, overrides) are left alone.
  static Future<bool> ensureProgramSupersets(AppDatabase db, {Program? program}) async {
    if (await db.getSetting(supersetsKey) == '1') return false;
    final p = program ?? await load();
    await db.transaction(() async {
      for (final routine in await db.select(db.routines).get()) {
        final rows = await (db.select(db.routineExercises)
              ..where((t) => t.routineId.equals(routine.id))
              ..orderBy([(t) => OrderingTerm.asc(t.position)]))
            .get();
        final groups = <String, int>{};
        for (final r in rows) {
          final slot = p.slot(decodeSlots(r.programSlots).firstOrNull ?? '');
          final label = slot?.superset;
          if (slot == null || label == null) continue;
          await (db.update(db.routineExercises)..where((t) => t.id.equals(r.id))).write(RoutineExercisesCompanion(
            supersetGroup: Value(groups[label] ??= r.id),
            restSeconds: Value(slot.rest?.maxSeconds ?? 0),
          ));
        }
      }
      await db.putSetting(supersetsKey, '1');
    });
    return true;
  }

  /// Startup step (before the UI exists, so Train never shows stale routines): installs a programme's
  /// routines on first launch, and reinstalls them when `my_routines.json` gets a newer version.
  static Future<bool> ensureMyRoutinesInstalled(AppDatabase db, {DateTime? now, Map<String, dynamic>? definition, Program? program}) async {
    final def = definition ?? await loadMyRoutines();
    // Nothing to install (every build people get): their own routines are never touched.
    if ((def['routines'] as List<dynamic>).isEmpty) return false;
    final version = (def['schema_version'] as num?)?.toInt() ?? 1;
    final installed = int.tryParse(await db.getSetting(routinesInstalledKey) ?? '');
    if (installed != null && installed >= version) return false;
    final rows = await db.select(db.exercises).get();
    final catalog = {for (final r in rows) r.id: ExerciseRepository.toInfo(r)};
    final settings = SettingsModel.fromMap(await db.watchSettings().first);
    await ProgramRepository(db).installMyRoutines(
      program: program ?? await load(),
      definition: def,
      catalog: catalog,
      settings: settings,
      now: now ?? DateTime.now(),
    );
    return true;
  }

  /// Replaces all routines with the owner's program routines (sessions are kept; they don't
  /// reference routine rows). Rows missing from the catalogue are skipped and returned.
  Future<List<String>> installMyRoutines({
    required Program program,
    required Map<String, dynamic> definition,
    required Map<String, ExerciseInfo> catalog,
    required SettingsModel settings,
    required DateTime now,
  }) async {
    final skipped = <String>[];
    await _db.transaction(() async {
      await _db.delete(_db.routineExercises).go();
      await _db.delete(_db.routines).go();
      var rPos = 0;
      for (final r in (definition['routines'] as List<dynamic>).cast<Map<String, dynamic>>()) {
        final routineId = await _db.into(_db.routines).insert(RoutinesCompanion.insert(
              name: r['name'] as String,
              position: Value(rPos++),
              createdAt: now,
              programDay: Value(r['day'] as String),
            ));
        var pos = 0;
        final supersets = <String, int>{};
        for (final e in (r['exercises'] as List<dynamic>).cast<Map<String, dynamic>>()) {
          final id = e['exercise_id'] as String;
          final slots = (e['program_slots'] as List<dynamic>).cast<String>();
          final first = program.slot(slots.first);
          if (catalog[id] == null || first == null) {
            skipped.add(e['name'] as String);
            continue;
          }
          final rowId = await _db.into(_db.routineExercises).insert(RoutineExercisesCompanion.insert(
                routineId: routineId,
                exerciseId: id,
                position: pos++,
                repMin: first.repRange.min,
                repMax: first.repRange.max,
                targetSets: (e['sets'] as num).toInt(),
                restSeconds: first.rest?.maxSeconds ?? 0,
                targetRir: Value(first.rir.firstOrNull ?? settings.defaultRir),
                programSlots: Value(jsonEncode(slots)),
                programRelation: Value(e['relation'] as String?),
                programExercise: Value(e['program_exercise'] as String?),
                displayName: Value(e['name'] as String?),
              ));
          // The program's S1/S2/S3 labels: rows sharing a label in a day are one superset.
          final label = first.superset;
          if (label != null) {
            await (_db.update(_db.routineExercises)..where((t) => t.id.equals(rowId)))
                .write(RoutineExercisesCompanion(supersetGroup: Value(supersets[label] ??= rowId)));
          }
        }
      }
      await _db.putSetting(routinesInstalledKey, '${definition['schema_version'] ?? 1}');
    });
    return skipped;
  }
}

/// Program slots stored on a routine or session row.
List<String> decodeSlots(String? raw) => raw == null ? const [] : (jsonDecode(raw) as List<dynamic>).cast<String>();

RepRange? rangeOf(int? min, int? max) => (min == null || max == null) ? null : RepRange(min, max);
