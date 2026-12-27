// Suggestion-engine backtest: replays the real history in order and, for every exercise slot of every session, asks an engine what
// it would have suggested from the history *before* that session, then compares it with what was actually done.
//
// It needs the app's database layer, so it runs under the Flutter test runner (the wrapper is test/tool/engine_backtest_test.dart):
//
//   LIFTOFF_CSV=~/Desktop/DOCS/liftoff_workout_data.csv LIFTOFF_BW=108@2026-04-19,106@2026-10-11 \
//     flutter test test/tool/engine_backtest_test.dart
//
// The tool is engine-agnostic: an engine is an adapter from [BtInput] to [BtOut] (the wrapper has one for the frozen round-3 engine,
// "before", and one for the live engine, "after").
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/core/domain/plates.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/coach/domain/suggestion_engine.dart' show formatKg;
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/library/domain/load_kinds.dart';
import 'package:spotter/features/recovery/domain/recovery.dart';

/// What an engine is asked for one slot.
class BtInput {
  BtInput({
    required this.info,
    required this.range,
    required this.targetSets,
    required this.targetRir,
    required this.history,
    required this.fullHistory,
    required this.rangeMatched,
    required this.bodyweight,
    required this.assisted,
    required this.grid,
    required this.fatigued,
    required this.readinessScore,
    required this.now,
    required this.efforts,
    required this.dayExercisesBefore,
    required this.model,
  });

  /// How weight changes between sets of this exercise (plates to move, or a pin / pair of dumbbells).
  final LoadModel model;

  final ExerciseInfo info;
  final RepRange range;
  final int targetSets;
  final int targetRir;

  /// Prescribed RIR per working set of the slot (the stored value of the set that was actually done, else [targetRir]).
  final List<int> efforts;

  /// Logs of this exercise at [range] (the engine's own input, from `logsForRange`).
  final List<ExerciseSessionLog> history;

  /// Everything done before this session (all exercises): for engines that look wider than one exercise.
  final TrainingHistory fullHistory;
  final bool rangeMatched;
  final double bodyweight;
  final bool assisted;
  final WeightGrid grid;
  final List<String> fatigued;
  final int readinessScore;
  final DateTime now;

  /// How many times this exercise already appeared earlier in the same workout (for the re-anchoring correction).
  final int dayExercisesBefore;
}

/// What an engine answered, in the terms the backtest counts.
class BtOut {
  BtOut({
    required this.rule,
    required this.sets,
    this.repeat,
    this.reanchor = false,
    this.why = const [],
    this.down = false,
    this.lighter = false,
    this.fastTrack = false,
  });

  /// Base rule: Calibration, Failed, Increase, Extend, Within range, Top (no heavier / max), Ego freeze, Re-anchor, Other.
  final String rule;

  /// Per working set (weight, reps); for an engine without per-set targets, every set is the same.
  final List<(double, int)> sets;

  /// 'readiness' | 'recovery' when the day was turned into a Repeat.
  final String? repeat;
  final bool reanchor;
  final List<String> why;

  /// The suggested weight is below the last session's top weight.
  final bool down;
  final bool lighter;
  final bool fastTrack;
}

typedef BtEngine = BtOut Function(BtInput input);

/// Which logged sessions of an exercise belong to a slot, and whether any set was ever done at that slot.
typedef BtAssign = ({List<ExerciseSessionLog> logs, bool matched}) Function(TrainingHistory before, ExerciseInfo info, RepRange range);

/// The slot assignment before the fix: a set belongs to the slot whose range equals its own stored range, or its row's range when it
/// has none (for an import without a note scheme that is just the range observed that day).
({List<ExerciseSessionLog> logs, bool matched}) legacyAssign(TrainingHistory before, ExerciseInfo info, RepRange range) =>
    (logs: _legacyLogs(before, info.id, range), matched: before.logsFor(info.id).isEmpty || _legacyHas(before, info.id, range));

List<ExerciseSessionLog> _legacyLogs(TrainingHistory h, String id, RepRange range) {
  final out = <ExerciseSessionLog>[];
  for (final s in h.sessions) {
    for (final e in s.exercises) {
      if (e.exerciseId != id) continue;
      final sets = [for (final x in e.sets) if ((x.targetRange ?? e.range) == range) x.set];
      if (!sets.any((x) => x.isWorking)) continue;
      out.add(ExerciseSessionLog(sessionId: s.id, date: s.startedAt, sets: sets, suggestionKind: e.suggestionKind, techniqueDay: e.techniqueDay));
    }
  }
  return out.isEmpty ? h.logsFor(id) : out;
}

bool _legacyHas(TrainingHistory h, String id, RepRange range) =>
    h.sessions.any((s) => s.exercises.any((e) => e.exerciseId == id && e.sets.any((x) => x.set.isWorking && (x.targetRange ?? e.range) == range)));

/// One replayed slot: engine output vs what was done.
class BtRow {
  BtRow({
    required this.session,
    required this.date,
    required this.exerciseId,
    required this.exercise,
    required this.range,
    required this.out,
    required this.noRecovery,
    required this.actual,
    required this.fatigued,
    required this.lastSets,
    required this.rir,
    this.feedReps,
  });

  /// For a re-anchor: the reps of the set whose e1RM seeded the target (null when not re-anchored).
  final int? feedReps;

  final String session;
  final DateTime date;
  final String exerciseId;
  final String exercise;
  final RepRange range;
  final BtOut out;

  /// The same suggestion with recovery switched off (counterfactual).
  final BtOut noRecovery;
  final List<LoggedSet> actual;
  final List<String> fatigued;

  /// The base session's working sets (the last normal session at this range), for the Repeat comparison.
  final List<LoggedSet> lastSets;
  final int rir;

  bool get recoveryForced =>
      out.repeat != null && !_same(out.sets, noRecovery.sets) && fatigued.isNotEmpty;

  static bool _same(List<(double, int)> a, List<(double, int)> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if ((a[i].$1 - b[i].$1).abs() > 0.01 || a[i].$2 != b[i].$2) return false;
    }
    return true;
  }
}

class BtSlotFinding {
  BtSlotFinding(this.exercise, this.date, this.set, this.assigned, this.better, this.imported);
  final String exercise;
  final DateTime date;
  final int set;
  final RepRange assigned;
  final RepRange better;
  final bool imported;
  int reps = 0;
}

class SlotCheck {
  int exercisesWithSeveralRanges = 0;
  int sessionsChecked = 0;
  int setsChecked = 0;
  int setsAssignedByPosition = 0;
  int setsWithoutOwnRange = 0;
  int importedNoteless = 0;
  int sessionsPositionDisagreesWithReps = 0;
  int missedNotMisassigned = 0;
  final List<BtSlotFinding> misassigned = [];
  final Map<String, int> misassignedByExercise = {};
  final List<String> notes = [];
}

class BtResult {
  BtResult(this.name, this.rows, this.slot, this.calibration);
  final String name;
  final List<BtRow> rows;
  final SlotCheck slot;
  final int calibration;
}

double _bwAt(List<(double, DateTime)> weighIns, DateTime d) {
  var bw = weighIns.isEmpty ? 0.0 : weighIns.first.$1;
  for (final (kg, at) in weighIns) {
    if (!at.isAfter(d)) bw = kg;
  }
  return bw;
}

/// Groups the working sets of an exercise into slots: consecutive sets with the same prescribed range.
List<({RepRange range, List<HistSet> sets})> slotGroups(HistExercise e) {
  final out = <({RepRange range, List<HistSet> sets})>[];
  for (final h in e.sets) {
    if (h.set.isWarmup || !h.set.completed || h.set.isFollowUp) continue;
    final r = h.targetRange ?? e.range;
    if (out.isEmpty || out.last.range != r) {
      out.add((range: r, sets: <HistSet>[]));
    }
    out.last.sets.add(h);
  }
  return out;
}

/// Replays every session in [history] with [engine].
BtResult replay({
  required String name,
  required TrainingHistory history,
  required Map<String, ExerciseInfo> catalog,
  required Set<String> bodyweightLoaded,
  required List<(double, DateTime)> weighIns,
  required GymEquipment gym,
  required BtEngine engine,
  required BtAssign assign,
  List<Muscle> Function(RecoveryState, ExerciseInfo)? fatiguedOf,
}) {
  final rows = <BtRow>[];
  var calibration = 0;
  for (final s in history.sessions) {
    final before = history.before(s.startedAt);
    final recovery = computeRecovery(before, now: s.startedAt);
    final seen = <String, int>{};
    for (final e in s.exercises) {
      final info = catalog[e.exerciseId];
      if (info == null) continue;
      final groups = slotGroups(e);
      for (final g in groups) {
        final range = g.range;
        final prior = before.logsFor(info.id);
        final bw = bodyweightLoaded.contains(info.id) ? _bwAt(weighIns, s.startedAt) : 0.0;
        if (prior.every((l) => !l.hasWorkingSets)) {
          calibration++;
          seen[info.id] = (seen[info.id] ?? 0) + 1;
          continue;
        }
        final assigned = assign(before, info, range);
        final logs = assigned.logs;
        final efforts = [for (final h in g.sets) h.set.targetRir ?? 0];
        BtInput input(List<String> fatigued) => BtInput(
              info: info,
              range: range,
              targetSets: g.sets.length,
              targetRir: efforts.first,
              efforts: efforts,
              history: logs,
              fullHistory: before,
              rangeMatched: assigned.matched,
              bodyweight: bw,
              assisted: isAssisted(info.id),
              grid: gridForExercise(gym, before, info),
              fatigued: fatigued,
              readinessScore: s.readinessScore ?? 60,
              now: s.startedAt,
              dayExercisesBefore: seen[info.id] ?? 0,
              model: gym.modelFor(info.id, gym.resolveType(info.id, kind: info.equipmentKind, type: loadTypeOf(info), assisted: isAssisted(info.id))),
            );
        final fatigued = [for (final m in (fatiguedOf != null ? fatiguedOf(recovery, info) : fatiguedPrimaries(recovery, [info.targets]))) m.label];
        final out = engine(input(fatigued));
        final plain = fatigued.isEmpty ? out : engine(input(const []));
        final normal = logs.where((l) => l.hasWorkingSets && !l.techniqueDay).toList();
        final base = (normal.isEmpty ? logs.where((l) => l.hasWorkingSets).toList() : normal);
        int? feed;
        if (out.reanchor) {
          final recent = base.length > 3 ? base.sublist(base.length - 3) : base;
          LoggedSet? best;
          for (final l in recent) {
            for (final x in l.workingSets) {
              if (best == null || x.e1rm(bodyweight: bw) > best.e1rm(bodyweight: bw)) best = x;
            }
          }
          feed = best?.reps;
        }
        rows.add(BtRow(
          feedReps: feed,
          session: s.name,
          date: s.startedAt,
          exerciseId: info.id,
          exercise: e.name,
          range: range,
          out: out,
          noRecovery: plain,
          actual: [for (final h in g.sets) h.set],
          fatigued: fatigued,
          lastSets: base.isEmpty ? const [] : base.last.workingSets,
          rir: efforts.first,
        ));
        seen[info.id] = (seen[info.id] ?? 0) + 1;
      }
    }
  }
  return BtResult(name, rows, checkSlotAssignment(history, catalog), calibration);
}

// ---------------------------------------------------------------------------------------------------------------------------
// Slot assignment check

double repsDistance(int reps, RepRange r) => r.distanceTo(reps);

SlotCheck checkSlotAssignment(TrainingHistory history, Map<String, ExerciseInfo> catalog) {
  final c = SlotCheck();
  // Every range an exercise was ever prescribed.
  final rangesOf = <String, Set<RepRange>>{};
  for (final s in history.sessions) {
    for (final e in s.exercises) {
      for (final g in slotGroups(e)) {
        (rangesOf[e.exerciseId] ??= {}).add(g.range);
      }
    }
  }
  c.exercisesWithSeveralRanges = rangesOf.values.where((r) => r.length > 1).length;
  for (final s in history.sessions) {
    for (final e in s.exercises) {
      final all = rangesOf[e.exerciseId] ?? const <RepRange>{};
      final groups = slotGroups(e);
      final working = [for (final g in groups) ...g.sets];
      if (working.isEmpty) continue;
      c.sessionsChecked++;
      var disagree = false;
      for (var i = 0; i < working.length; i++) {
        final h = working[i];
        c.setsChecked++;
        if (h.targetRange == null) {
          c.setsWithoutOwnRange++;
        } else {
          c.setsAssignedByPosition++;
        }
        final assigned = h.targetRange ?? e.range;
        if (all.length < 2) continue;
        // The closest range by reps, among those this exercise has.
        final best = all.reduce((a, b) => repsDistance(h.set.reps, a) <= repsDistance(h.set.reps, b) ? a : b);
        final dA = repsDistance(h.set.reps, assigned), dB = repsDistance(h.set.reps, best);
        final above = h.set.reps > assigned.max;
        if (best != assigned && dA > 0.34 && dB + 0.15 < dA && !above) {
          // Far below the assigned range: a missed set (it failed early), not a wrong slot.
          c.missedNotMisassigned++;
        } else if (best != assigned && dA > 0.34 && dB + 0.15 < dA) {
          disagree = true;
          final f = BtSlotFinding(e.name, s.startedAt, i + 1, assigned, best, s.imported)..reps = h.set.reps;
          c.misassigned.add(f);
          c.misassignedByExercise[e.name] = (c.misassignedByExercise[e.name] ?? 0) + 1;
        }
      }
      if (disagree) c.sessionsPositionDisagreesWithReps++;
      // A noteless import: the range is just what was observed, so no slot of a routine ever matches it.
      if (s.imported && e.sets.every((h) => h.targetRange == null)) c.importedNoteless++;
    }
  }
  return c;
}

// ---------------------------------------------------------------------------------------------------------------------------
// Metrics

class Metrics {
  Metrics(this.rows, this.calibration);
  final List<BtRow> rows;
  final int calibration;

  int get total => rows.length;

  Map<String, int> get ruleCounts {
    final m = <String, int>{};
    for (final r in rows) {
      m[r.out.rule] = (m[r.out.rule] ?? 0) + 1;
    }
    return m;
  }

  int get repeats => rows.where((r) => r.out.repeat != null).length;
  int get repeatReadiness => rows.where((r) => r.out.repeat == 'readiness').length;
  int get repeatRecovery => rows.where((r) => r.out.repeat == 'recovery').length;
  int get reanchors => rows.where((r) => r.out.reanchor).length;

  /// Re-anchors seeded by a set whose reps are far from the slot (more than 50 % outside its range): e.g. a 20-rep set seeding a 4–6 slot.
  int get reanchorMismatch => rows.where((r) => r.out.reanchor && r.feedReps != null && repsDistance(r.feedReps!, r.range) > 0.5).length;
  int get egoFreezes => rows.where((r) => r.out.rule == 'Ego freeze').length;
  int get decreases => rows.where((r) => r.out.down).length;
  int get lighterOffers => rows.where((r) => r.out.lighter).length;
  int get fastTracks => rows.where((r) => r.out.fastTrack).length;

  /// Failed where the last session's set 1 reached the top of the range and only set 2+ missed the bottom.
  int get failedTotal => rows.where((r) => r.out.rule == 'Failed').length;
  int get failedBySet2Only => rows.where((r) => r.out.rule == 'Failed' && _set2Only(r)).length;

  static bool _set2Only(BtRow r) {
    if (r.lastSets.length < 2) return false;
    final first = r.lastSets.first;
    final rest = r.lastSets.skip(1);
    return first.reps >= r.range.max && rest.any((s) => s.reps < r.range.min);
  }

  bool _single(BtRow r) => r.range.min == r.range.max;

  /// Single-number slots (1×10, 1×20, 1×30, 10 per leg): counts of Failed and Increase, and flips between consecutive replays.
  int get singleSlots => rows.where(_single).length;
  int get singleFailed => rows.where((r) => _single(r) && r.out.rule == 'Failed').length;
  int get singleIncrease => rows.where((r) => _single(r) && r.out.rule == 'Increase').length;
  int get singleFlips {
    final last = <String, String>{};
    var n = 0;
    for (final r in rows) {
      if (!_single(r)) continue;
      final key = '${r.exerciseId}|${r.range}';
      final cur = r.out.rule;
      final prev = last[key];
      if (prev != null && ((prev == 'Failed' && cur == 'Increase') || (prev == 'Increase' && cur == 'Failed'))) n++;
      if (cur == 'Failed' || cur == 'Increase') last[key] = cur;
    }
    return n;
  }

  /// Per routine day (session name): suggestions, and how many Repeats the recovery model alone forced.
  Map<String, ({int n, int forced, int repeats})> get byDay {
    final m = <String, ({int n, int forced, int repeats})>{};
    for (final r in rows) {
      final c = m[r.session] ?? (n: 0, forced: 0, repeats: 0);
      m[r.session] = (n: c.n + 1, forced: c.forced + (r.recoveryForced ? 1 : 0), repeats: c.repeats + (r.out.repeat != null ? 1 : 0));
    }
    return m;
  }

  Map<String, int> get forcedByMuscle {
    final m = <String, int>{};
    for (final r in rows.where((r) => r.recoveryForced)) {
      for (final f in r.fatigued) {
        m[f] = (m[f] ?? 0) + 1;
      }
    }
    return m;
  }

  int get recoveryForced => rows.where((r) => r.recoveryForced).length;

  /// Repeat suggestions where some set's target was harder (more reps at the same weight) than what was done on that set last time.
  ({int repeats, int harder, int harderSets, int sets}) get repeatHarder {
    var repeats = 0, harder = 0, hs = 0, sets = 0;
    for (final r in rows.where((r) => r.out.repeat != null && r.lastSets.isNotEmpty)) {
      repeats++;
      final top = r.lastSets.map((s) => s.weight).reduce(math.max);
      final last = [for (final s in r.lastSets) if ((s.weight - top).abs() < 0.01) s];
      var any = false;
      for (var i = 0; i < r.out.sets.length; i++) {
        final prev = last[math.min(i, last.length - 1)];
        sets++;
        if (r.out.sets[i].$2 > prev.reps && (r.out.sets[i].$1 - top).abs() < 0.01) {
          hs++;
          any = true;
        }
      }
      if (any) harder++;
    }
    return (repeats: repeats, harder: harder, harderSets: hs, sets: sets);
  }

  /// Mean |suggested − actual| of set 1: weight in % and reps.
  ({double weightPct, double reps, double within}) get gap {
    var w = 0.0, rp = 0.0, n = 0, within = 0;
    for (final r in rows) {
      if (r.actual.isEmpty || r.out.sets.isEmpty) continue;
      final a = r.actual.first, s = r.out.sets.first;
      n++;
      w += (a.weight - s.$1).abs() / math.max(1.0, a.weight.abs());
      rp += (a.reps - s.$2).abs();
      if ((a.weight - s.$1).abs() < 0.01 && a.reps >= r.range.min) within++;
    }
    return (weightPct: n == 0 ? 0 : 100 * w / n, reps: n == 0 ? 0 : rp / n, within: n == 0 ? 0 : 100.0 * within / n);
  }

  /// Per exercise and slot: sessions, weight increases (actual top weight went up), weeks between them, mean set-1 gaps.
  List<List<String>> perExercise() {
    final groups = <String, List<BtRow>>{};
    for (final r in rows) {
      (groups['${r.exercise}|${r.range}'] ??= []).add(r);
    }
    final out = <List<String>>[];
    final keys = groups.keys.toList()..sort();
    for (final k in keys) {
      final g = groups[k]!;
      if (g.length < 3) continue;
      g.sort((a, b) => a.date.compareTo(b.date));
      final tops = [for (final r in g) r.actual.map((s) => s.weight).reduce(math.max)];
      final upDates = <DateTime>[];
      for (var i = 1; i < tops.length; i++) {
        if (tops[i] > tops[i - 1] + 0.01) upDates.add(g[i].date);
      }
      String weeks;
      if (upDates.length >= 2) {
        weeks = ((upDates.last.difference(upDates.first).inDays / 7) / (upDates.length - 1)).toStringAsFixed(1);
      } else if (upDates.length == 1) {
        weeks = '–';
      } else {
        weeks = 'none';
      }
      var wgap = 0.0, rgap = 0.0, n = 0;
      for (final r in g) {
        if (r.actual.isEmpty || r.out.sets.isEmpty) continue;
        n++;
        wgap += (r.actual.first.weight - r.out.sets.first.$1);
        rgap += (r.actual.first.reps - r.out.sets.first.$2);
      }
      final parts = k.split('|');
      out.add([
        parts[0],
        parts[1],
        '${g.length}',
        '${upDates.length}',
        weeks,
        n == 0 ? '' : '${wgap / n >= 0 ? '+' : ''}${(wgap / n).toStringAsFixed(1)} kg',
        n == 0 ? '' : '${rgap / n >= 0 ? '+' : ''}${(rgap / n).toStringAsFixed(1)}',
      ]);
    }
    return out;
  }
}

// ---------------------------------------------------------------------------------------------------------------------------
// Effort logging

/// Counts working sets in the Liftoff CSV without an RPE (the import writes 10, failure, for those), and app-logged sets without one.
({int csvSets, int csvNoRpe}) csvEffortStats(String csv) {
  final lines = csv.split('\n').skip(1).where((l) => l.trim().isNotEmpty);
  var n = 0, none = 0;
  for (final l in lines) {
    final f = _splitCsvLine(l);
    if (f.length < 10) continue;
    n++;
    if (f[9].trim().isEmpty) none++;
  }
  return (csvSets: n, csvNoRpe: none);
}

List<String> _splitCsvLine(String l) {
  final out = <String>[];
  final b = StringBuffer();
  var q = false;
  for (var i = 0; i < l.length; i++) {
    final c = l[i];
    if (c == '"') {
      q = !q;
    } else if (c == ',' && !q) {
      out.add(b.toString());
      b.clear();
    } else {
      b.write(c);
    }
  }
  out.add(b.toString());
  return out;
}

({int app, int appNoRpe, int imported}) appEffortStats(TrainingHistory h) {
  var app = 0, none = 0, imp = 0;
  for (final s in h.sessions) {
    for (final e in s.exercises) {
      for (final x in e.workingSets) {
        if (s.imported) {
          imp++;
        } else {
          app++;
          if (x.rpe == null) none++;
        }
      }
    }
  }
  return (app: app, appNoRpe: none, imported: imp);
}

// ---------------------------------------------------------------------------------------------------------------------------
// Reports

String pct(int a, int b) => b == 0 ? '–' : '${(100 * a / b).toStringAsFixed(1)} %';

String describeSlotCheck(SlotCheck c) {
  final b = StringBuffer()
    ..writeln('How a historical set reaches a slot (`TrainingHistory.logsForRange`): each set carries its own prescribed range '
        '(`targetRepMin/Max`) and is matched to a slot by **that range**, never by its reps. The range is written **by position** '
        'when the set is created: in the app from the program\'s per-set prescription (`prescribeSets`), in the Liftoff import from the '
        'note scheme ("2*6-8/20": the set at index *j* gets the *j*-th range). A set with no range of its own falls back to the '
        'exercise row\'s range (`repMin–repMax`).')
    ..writeln()
    ..writeln('| Check | Count |')
    ..writeln('|---|---|')
    ..writeln('| Exercises with more than one range in my history | ${c.exercisesWithSeveralRanges} |')
    ..writeln('| Exercise-sessions checked | ${c.sessionsChecked} |')
    ..writeln('| Working sets checked | ${c.setsChecked} |')
    ..writeln('| … assigned **by position** (own stored range) | ${c.setsAssignedByPosition} (${pct(c.setsAssignedByPosition, c.setsChecked)}) |')
    ..writeln('| … with no range of their own (fall back to the row range) | ${c.setsWithoutOwnRange} (${pct(c.setsWithoutOwnRange, c.setsChecked)}) |')
    ..writeln('| Imported exercise-sessions without a note scheme (their "range" is just what was observed that day) | ${c.importedNoteless} |')
    ..writeln('| Sets far **above** the assigned range and clearly inside another range of the same exercise (wrong slot) | ${c.misassigned.length} |')
    ..writeln('| Sets far **below** their assigned range that would fit another one (a missed set of the right slot, not a wrong slot) | ${c.missedNotMisassigned} |')
    ..writeln('| Exercise-sessions with at least one such set | ${c.sessionsPositionDisagreesWithReps} |')
    ..writeln();
  if (c.misassigned.isNotEmpty) {
    b
      ..writeln('Wrongly assigned sets, by exercise:')
      ..writeln()
      ..writeln('| Exercise | Sets |')
      ..writeln('|---|---|');
    final e = c.misassignedByExercise.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    for (final x in e) {
      b.writeln('| ${x.key} | ${x.value} |');
    }
    b
      ..writeln()
      ..writeln('First cases (date, exercise, set number, reps, assigned range → range its reps fit):')
      ..writeln();
    for (final f in c.misassigned.take(40)) {
      b.writeln('- ${_d(f.date)} ${f.exercise}, set ${f.set}: ${f.reps} reps assigned to ${f.assigned}, fits ${f.better}${f.imported ? ' (imported)' : ''}');
    }
    b.writeln();
  }
  for (final n in c.notes) {
    b.writeln('- $n');
  }
  return b.toString();
}

String _d(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _table(List<String> head, List<List<String>> rows) {
  final b = StringBuffer()
    ..writeln('| ${head.join(' | ')} |')
    ..writeln('|${head.map((_) => '---').join('|')}|');
  for (final r in rows) {
    b.writeln('| ${r.join(' | ')} |');
  }
  return b.toString();
}

/// The metric table for one or two results (side by side when [other] is given).
String metricsTable(Metrics a, {Metrics? b, String nameA = 'Before', String nameB = 'After'}) {
  List<String> line(String label, String Function(Metrics) f) => [label, f(a), if (b != null) f(b)];
  String n(int x, Metrics m) => '$x (${pct(x, m.total)})';
  final rules = {...a.ruleCounts.keys, ...?b?.ruleCounts.keys}.toList()..sort();
  final rows = <List<String>>[
    line('Suggestions replayed (slots with history)', (m) => '${m.total}'),
    line('First-time slots (calibration, not replayed)', (m) => '${m.calibration}'),
    for (final r in rules) line('Rule: $r', (m) => n(m.ruleCounts[r] ?? 0, m)),
    line('Repeat (all)', (m) => n(m.repeats, m)),
    line('… of which readiness', (m) => n(m.repeatReadiness, m)),
    line('… of which recovery ("Fatigued") alone', (m) => n(m.repeatRecovery, m)),
    line('Repeats the recovery model alone forced (counterfactual)', (m) => n(m.recoveryForced, m)),
    line('Ego freeze', (m) => n(m.egoFreezes, m)),
    line('Re-anchoring from e1RM', (m) => n(m.reanchors, m)),
    line('… re-anchors seeded by a set far outside the slot\'s reps (e.g. 20 reps for a 4–6 slot)', (m) => n(m.reanchorMismatch, m)),
    line('Overshoot fast-track', (m) => n(m.fastTracks, m)),
    line('Suggested weight below last session\'s top weight', (m) => n(m.decreases, m)),
    line('Lighter option offered', (m) => n(m.lighterOffers, m)),
    line('"Failed" in total', (m) => '${m.failedTotal}'),
    line('… caused only by set 2+ (set 1 reached the top of its range)', (m) => '${m.failedBySet2Only}'),
    line('Single-number slots replayed', (m) => '${m.singleSlots}'),
    line('… suggested Failed', (m) => '${m.singleFailed}'),
    line('… suggested Increase', (m) => '${m.singleIncrease}'),
    line('… Failed ↔ Increase flips between consecutive sessions', (m) => '${m.singleFlips}'),
    line('Repeats replayed', (m) => '${m.repeatHarder.repeats}'),
    line('… with a set whose target was harder than what I did on it last time', (m) => '${m.repeatHarder.harder}'),
    line('… sets harder than last time / sets in Repeats', (m) => '${m.repeatHarder.harderSets} / ${m.repeatHarder.sets}'),
    line('Mean |suggested − actual| weight, set 1', (m) => '${m.gap.weightPct.toStringAsFixed(1)} %'),
    line('Mean |suggested − actual| reps, set 1', (m) => m.gap.reps.toStringAsFixed(1)),
    line('Actual set 1 on the suggested weight and inside the range', (m) => '${m.gap.within.toStringAsFixed(1)} %'),
  ];
  return _table(['Metric', nameA, if (b != null) nameB], rows);
}

String dayTable(Metrics a, {Metrics? b, String nameA = 'Before', String nameB = 'After'}) {
  final da = a.byDay, db = b?.byDay ?? const {};
  final days = {...da.keys, ...db.keys}.toList()..sort();
  return _table([
    'Day',
    'Suggestions ($nameA)',
    'Repeat forced by recovery ($nameA)',
    '%',
    if (b != null) ...['Suggestions ($nameB)', 'Repeat forced by recovery ($nameB)', '%'],
  ], [
    for (final d in days)
      [
        d,
        '${da[d]?.n ?? 0}',
        '${da[d]?.forced ?? 0}',
        pct(da[d]?.forced ?? 0, da[d]?.n ?? 0),
        if (b != null) ...['${db[d]?.n ?? 0}', '${db[d]?.forced ?? 0}', pct(db[d]?.forced ?? 0, db[d]?.n ?? 0)],
      ],
  ]);
}

String muscleTable(Metrics a) {
  final e = a.forcedByMuscle.entries.toList()..sort((x, y) => y.value.compareTo(x.value));
  return _table(['Fatigued muscle', 'Repeats it was named in'], [for (final x in e) [x.key, '${x.value}']]);
}

String exerciseTable(Metrics a) => _table(
      ['Exercise', 'Range', 'Sessions', 'Weight increases', 'Weeks between increases', 'Mean (actual − suggested) weight, set 1', 'Mean (actual − suggested) reps, set 1'],
      a.perExercise(),
    );

/// A weight the way a row shows it.
String fmtLoad(double w, int reps) => '${w < 0 ? '${formatKg(-w)} kg assist' : (w == 0 ? 'BW' : '${formatKg(w)} kg')} × $reps';

void writeFile(String path, String content) {
  final f = File(path);
  f.parent.createSync(recursive: true);
  f.writeAsStringSync(content);
}
