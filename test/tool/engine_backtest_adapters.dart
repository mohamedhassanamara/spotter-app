// Adapters from the backtest's engine-agnostic input to the frozen round-3 engine ("before") and the live engine ("after").
import 'dart:io';
import 'dart:math' as math;

import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/gym.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/coach/domain/energy.dart';
import 'package:spotter/features/coach/domain/suggestion_engine.dart' as v2;
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/library/domain/load_kinds.dart';
import 'package:spotter/features/program/data/program_repository.dart';
import 'package:spotter/features/program/domain/program.dart';
import 'package:spotter/features/recovery/domain/recovery.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/domain/drop_suggestions.dart';

import '../../tool/engine_backtest.dart';
import 'legacy/suggestion_engine_r3.dart' as old;

/// The round-3 engine, classified from its own explanation lines.
BtEngine legacyEngine() => (BtInput i) {
      final s = const old.SuggestionEngine().suggest(old.SuggestionInput(
        range: i.range,
        targetSets: i.targetSets,
        targetRir: i.targetRir,
        increment: Increments.defaults.of(i.info.equipmentKind),
        equipment: i.info.equipmentKind,
        history: i.history,
        readiness: old.ExerciseReadiness(score: i.readinessScore, calibrating: false),
        now: i.now,
        bodyweight: i.bodyweight,
        assisted: i.assisted,
        rangeMatched: i.rangeMatched,
        grid: i.grid,
        compound: i.info.isCompound,
        fatigued: i.fatigued,
        energy: EnergyContext.none,
      ));
      final rule = s.why.firstWhere((w) => w.startsWith('Rule:'), orElse: () => '');
      String tag;
      if (s.kind == SuggestionKind.egoFreeze) {
        tag = 'Ego freeze';
      } else if (s.kind == SuggestionKind.calibration) {
        tag = 'Calibration';
      } else if (rule.contains('fell below')) {
        tag = 'Failed';
      } else if (rule.contains('all working sets hit the top')) {
        tag = 'Increase';
      } else if (rule.contains('extend to')) {
        tag = 'Extend';
      } else if (rule.contains('heaviest you have') || rule.contains('max load')) {
        tag = 'Top (no heavier weight)';
      } else if (rule.contains('within') || rule.contains('own the reps')) {
        tag = 'Within range';
      } else if (s.kind == SuggestionKind.seeded) {
        tag = 'Re-anchor';
      } else {
        tag = 'Other';
      }
      String? repeat;
      if (s.headline.startsWith('Repeat')) {
        final line = s.why.firstWhere((w) => w.contains('repeat last session'), orElse: () => '');
        repeat = line.startsWith('Recovery') ? 'recovery' : 'readiness';
      }
      final last = i.history.where((l) => l.hasWorkingSets).toList();
      final lastTop = last.isEmpty ? 0.0 : last.last.topWeight;
      return BtOut(
        rule: tag,
        sets: [for (var k = 0; k < s.sets; k++) (s.weight, s.reps)],
        repeat: repeat,
        reanchor: s.kind == SuggestionKind.seeded,
        why: s.why,
        down: last.isNotEmpty && i.rangeMatched && s.weight < lastTop - 0.01,
        lighter: s.lighterOption != null,
      );
    };


/// The live engine (engine v2), classified from its own explanation.
BtEngine liveEngine() => (BtInput i) {
      final s = const v2.SuggestionEngine().suggest(v2.SuggestionInput(
        range: i.range,
        targetSets: i.targetSets,
        targetRir: i.targetRir,
        efforts: i.efforts,
        increment: Increments.defaults.of(i.info.equipmentKind),
        equipment: i.info.equipmentKind,
        history: i.history,
        readiness: v2.ExerciseReadiness(score: i.readinessScore, calibrating: false),
        now: i.now,
        bodyweight: i.bodyweight,
        assisted: i.assisted,
        rangeMatched: i.rangeMatched,
        grid: i.grid,
        model: i.model,
        compound: i.info.isCompound,
        fatigued: i.fatigued,
        energy: EnergyContext.none,
        earlierToday: i.dayExercisesBefore,
        failureAllowed: failureAllowed(exerciseName: i.info.name),
      ));
      return BtOut(
        rule: ruleTagV2(s),
        sets: [for (final t in s.perSet) (t.weight, t.reps)],
        repeat: s.repeat,
        reanchor: s.reanchored,
        why: s.why,
        down: s.downNote != null,
        lighter: s.lighterOption != null,
        fastTrack: s.fastTrack,
      );
    };

String ruleTagV2(v2.Suggestion s) {
  final rule = s.why.firstWhere((w) => w.startsWith('Rule:'), orElse: () => '');
  if (s.kind == SuggestionKind.egoFreeze) return 'Ego freeze';
  if (s.kind == SuggestionKind.calibration) return 'Calibration';
  if (s.kind == SuggestionKind.seeded) return 'Re-anchor';
  if (s.kind == SuggestionKind.plateauDeload) return 'Deload';
  if (rule.contains('fell below')) return 'Failed';
  if (rule.contains(' but set ')) return 'Within range';
  if (rule.contains('first session after the')) return 'Within range';
  if (rule.contains('until the jump is earned')) return 'Hold for a big jump';
  if (rule.contains('hit the top')) return 'Increase';
  if (rule.contains('heaviest you have') || rule.contains('max load')) return 'Top (no heavier weight)';
  if (rule.contains('within') || rule.contains('own the reps')) return 'Within range';
  return 'Other';
}

/// The slot assignment of the live app (sets without a range of their own go to a slot by reps).
({List<ExerciseSessionLog> logs, bool matched}) liveAssign(TrainingHistory before, ExerciseInfo info, RepRange range) =>
    (logs: before.logsForRange(info.id, range), matched: before.logsFor(info.id).isEmpty || before.hasLogsAtRange(info.id, range));

String _fmtSets(List<(double, int)> sets) => [for (final s in sets) fmtLoad(s.$1, s.$2)].join(' · ');

/// Writes docs/engine/BACKTEST_AFTER.md.
Future<void> writeAfter({
  required Map<String, String> env,
  required TrainingHistory history,
  required Map<String, ExerciseInfo> cat,
  required Set<String> bwLoaded,
  required List<(double, DateTime)> weighIns,
  required GymEquipment gym,
  required AppDatabase db,
  required DateTime now,
  required BtResult before,
  required BtResult Function(String, BtEngine, BtAssign, {List<Muscle> Function(RecoveryState, ExerciseInfo)? fatiguedOf}) run,
  required String effortText,
}) async {
  final after = run('after', liveEngine(), liveAssign, fatiguedOf: (r, info) => fatiguedMuscles(r, info.targets));
  final bm = Metrics(before.rows, before.calibration);
  final am = Metrics(after.rows, after.calibration);

  // Recovery decision: demote to information only when Fatigued forced a Repeat on more than 20 % of the suggestions of any routine day.
  const days = ['Upper', 'Lower', 'Push', 'Pull', 'Arms'];
  double worst(Metrics m) {
    var w = 0.0;
    for (final d in days) {
      final c = m.byDay[d];
      if (c != null && c.n > 0) w = math.max(w, 100 * c.forced / c.n);
    }
    return w;
  }

  final worstBefore = worst(bm), worstAfter = worst(am);
  final gates = worstBefore <= 20 && worstAfter <= 20;
  writeFile('docs/engine/recovery_decision.txt', gates ? 'gates' : 'information-only');

  // Today's suggestions for my five routines, before and after.
  final program = await ProgramRepository.load();
  final routines = await RoutineRepository(db).watchRoutines().first;
  final recovery = computeRecovery(history, now: now);
  final rows = <String>[];
  final v3Rows = <String>[];
  var changed = 0;
  for (final r in routines) {
    final seen = <String, int>{};
    for (final re in r.exercises) {
      final info = cat[re.exerciseId]!;
      final slots = decodeSlots(re.programSlots);
      final pres = prescribeSets(program: program, slotIds: slots, sets: re.targetSets);
      final groups = <List<SetPrescription>>[];
      for (final p in pres) {
        if (groups.isEmpty || groups.last.first.slotId != p.slotId) groups.add([]);
        groups.last.add(p);
      }
      final earlier = seen[info.id] ?? 0;
      var gi = 0;
      for (final g in groups) {
        final range = g.first.repRange;
        final assist = isAssisted(info.id);
        final body = bwLoaded.contains(info.id) ? weighIns.last.$1 : 0.0;
        final model = gym.modelFor(info.id, gym.resolveType(info.id, kind: info.equipmentKind, type: loadTypeOf(info), assisted: assist));
        BtInput input(bool weighted) => BtInput(
              info: info,
              range: range,
              targetSets: g.length,
              targetRir: g.first.targetRir ?? 0,
              efforts: [for (final p in g) p.targetRir ?? 0],
              history: const [],
              fullHistory: history,
              rangeMatched: true,
              bodyweight: body,
              assisted: assist,
              grid: gridForExercise(gym, history, info),
              fatigued: [for (final m in (weighted ? fatiguedMuscles(recovery, info.targets) : fatiguedPrimaries(recovery, [info.targets]))) m.label],
              readinessScore: 60,
              now: now,
              dayExercisesBefore: earlier + gi,
              model: model,
            );
        BtInput withHistory(BtInput x, BtAssign a) {
          final res = a(history, info, range);
          return BtInput(
            info: x.info, range: x.range, targetSets: x.targetSets, targetRir: x.targetRir, efforts: x.efforts, history: res.logs,
            fullHistory: history, rangeMatched: res.matched, bodyweight: x.bodyweight, assisted: x.assisted, grid: x.grid, fatigued: x.fatigued,
            readinessScore: x.readinessScore, now: x.now, dayExercisesBefore: x.dayExercisesBefore, model: x.model,
          );
        }

        final b = legacyEngine()(withHistory(input(false), legacyAssign));
        final a = liveEngine()(withHistory(input(true), liveAssign));
        final diff = _fmtSets(b.sets) != _fmtSets(a.sets);
        if (diff) changed++;
        // Plates: the loadout of the first set and the change from set to set.
        var plates = '';
        if (model.plateBased) {
          final chain = model.chain([for (final s in a.sets) s.$1]);
          plates = [for (var k = 0; k < chain.length; k++) chain[k]?.text ?? '–'].join('; ');
        } else {
          plates = a.sets.map((s) => s.$1).toSet().length > 1 ? 'pin / dumbbells: each change is easy' : '';
        }
        final reasons = [
          ...a.why.where((w) => w.startsWith('Rule:') || w.startsWith('Overshoot:') || w.startsWith('Equipment:') || w.startsWith('Band:')),
        ].map((w) => w.replaceAll('|', '/')).join(' ');
        v3Rows.add('| ${r.routine.name} | ${re.displayName ?? info.name} | $range | ${_v3Rule(a, info, range, input(true).grid, body, g.first.targetRir ?? 0)} |');
        rows.add('| ${r.routine.name} | ${re.displayName ?? info.name} | $range | ${_fmtSets(b.sets)}${b.repeat != null ? ' (repeat)' : ''} | '
            '**${_fmtSets(a.sets)}**${a.repeat != null ? ' (repeat)' : ''} | ${plates.isEmpty ? '–' : plates} | ${diff ? reasons : 'same'} |');
        gi++;
      }
      seen[info.id] = earlier + groups.length;
    }
  }

  final out = StringBuffer()
    ..writeln('# Engine backtest: AFTER (engine v2) next to BEFORE')
    ..writeln()
    ..writeln('Same replay, same history, same default gym, the engine swapped (generated by `test/tool/engine_backtest_test.dart` with '
        '`BACKTEST=both`). BEFORE = the round-3 engine with the slot assignment as it was; AFTER = engine v2 with the fixed slot assignment '
        'and the recovery rule that counts the prime mover directly and synergists at half weight.')
    ..writeln()
    ..writeln('## 1. Metrics, side by side')
    ..writeln()
    ..write(metricsTable(bm, b: am))
    ..writeln()
    ..writeln('## 2. Recovery ("Fatigued") decision')
    ..writeln()
    ..writeln('Rule: if "Fatigued" forced a Repeat on more than 20 % of the suggestions of any routine day (Arms in particular), muscle '
        'recovery becomes information only (a badge and the why text, never changing the suggestion). Otherwise it stays a gate, but '
        'counts direct fatigue on the exercise\'s prime mover and synergists at 0.5.')
    ..writeln()
    ..writeln('Worst routine day (Upper, Lower, Push, Pull, Arms), share of its suggestions where recovery alone forced the Repeat: '
        '**${worstBefore.toStringAsFixed(1)} %** with the old rule (any fatigued prime mover), **${worstAfter.toStringAsFixed(1)} %** with the new weighting.')
    ..writeln()
    ..writeln('**Decision: ${gates ? 'keep recovery as a gate (direct fatigue on the prime mover, synergists weighted 0.5)' : 'demote recovery to information only'}.** '
        'Overall: ${bm.recoveryForced} of ${bm.total} suggestions (${pct(bm.recoveryForced, bm.total)}) before, ${am.recoveryForced} of ${am.total} '
        '(${pct(am.recoveryForced, am.total)}) after.')
    ..writeln()
    ..write(dayTable(bm, b: am))
    ..writeln()
    ..writeln('By muscle, after:')
    ..writeln()
    ..write(muscleTable(am))
    ..writeln()
    ..writeln('## 3. Per exercise, after')
    ..writeln()
    ..write(exerciseTable(am))
    ..writeln()
    ..writeln('## 4. Slot assignment, after the fix')
    ..writeln()
    ..write(describeSlotCheck(after.slot))
    ..writeln('## 5. Effort logging')
    ..writeln()
    ..writeln(effortText)
    ..writeln()
    ..writeln('## 6. Today\'s suggestions for my five routines, before and after')
    ..writeln()
    ..writeln('As of ${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}, Green readiness (neutral 60), default gym '
        '(2.5 kg smallest plate, 5 + 5 kg stacks, dumbbells 2.5–50), history only up to the export (sessions logged in the app since are not in it). '
        'One row per program slot; the sets are listed in order. The plates column is the loadout of the first set and the change from set to set '
        '(plate-loaded equipment only). **$changed of ${rows.length}** slots change.')
    ..writeln()
    ..writeln('| Routine | Exercise | Reps | Before | After | Plates | Why it changed |')
    ..writeln('|---|---|---|---|---|---|---|');
  rows.forEach(out.writeln);
  out
    ..writeln()
    ..writeln('## 7. Big jumps: hold + one drop set until earned, and how often each rule fired')
    ..writeln()
    ..write(_v3Counts(after.rows))
    ..writeln()
    ..writeln('The history was logged without the hold-phase drop sets, so the readiness credit (0.3 × drop reps) rarely applies in the replay: '
        'the sessions on hold are an upper bound for someone who does the drops. Which big-jump rule applies to each routine exercise, from '
        'today\'s suggestion: a step up of more than 10 % from set 1\'s weight is a big jump → hold the weight with one drop set after the last '
        'set until set 1\'s reps + 0.3 × the drop\'s reps reach what the bottom of the range at the next weight needs; a step of 10 % or less '
        'is an ordinary increase.')
    ..writeln()
    ..writeln('| Routine | Exercise | Reps | Rule |')
    ..writeln('|---|---|---|---|');
  v3Rows.forEach(out.writeln);
  writeFile('docs/engine/BACKTEST_AFTER.md', out.toString());
  // ignore: unused_local_variable
  final _ = File('docs/engine/BACKTEST_AFTER.md');
}

/// Today's suggestion holding before a big jump (top of the range, or inside it with a big jump next).
bool _holds(List<String> why) =>
    why.any((w) => w.contains('until the jump is earned')) || why.any((w) => w.startsWith('Ready: ') && w.contains('a big jump: one drop set'));

/// The suggestion takes a big jump it earned (or reached the cap).
bool _takes(List<String> why) => why.any((w) => w.startsWith('Ready: ') && w.endsWith('→ take the jump.'));

/// The big-jump rule for one routine slot, from today's suggestion [a].
String _v3Rule(BtOut a, ExerciseInfo info, RepRange range, WeightGrid grid, double bw, int rir) {
  final safe = failureAllowed(exerciseName: info.name);
  final safety = safe ? '' : ' · **safety: no drop set** (rest and repeat)';
  final ready = a.why.where((w) => w.startsWith('Ready: ')).map((w) => RegExp(r'Ready for [^:]+: [\d.]+ / \d+ effective reps').firstMatch(w)?.group(0)).whereType<String>().firstOrNull;
  final cap = a.why.any((w) => w.contains('more than the cap')) ? ' · **cap note** (add-ons or a smaller step)' : '';
  if (_holds(a.why)) return 'big jump next: **hold + 1 drop set** ($ready)$cap$safety';
  if (_takes(a.why)) return 'big jump **earned → take it** (set 1 aims for the e1RM estimate)$cap$safety';
  if (a.why.any((w) => w.contains('is expected, not Failed'))) return 'first session after an increase: **2 under is not Failed**$safety';
  if (a.sets.isEmpty || a.sets.first.$1 <= 0) return 'no weight yet (calibration)$safety';
  final w = a.sets.first.$1;
  final next = grid.next(w);
  if (next == null) return 'heaviest weight on the grid$safety';
  final jump = (next - w) / math.max(1.0, w + bw);
  final pctText = '${formatKgText(w)} → ${formatKgText(next)} (+${(jump * 100).round()} %)';
  if (jump <= v2.SuggestionEngine.bigJump) return '$pctText: ordinary increase$safety';
  final need = v2.SuggestionEngine.requiredReps(current: w + bw, next: next + bw, targetMin: range.min, rir: rir);
  return '$pctText: big jump next; **hold + 1 drop set** once set 1 is in the range (needs $need effective reps)$safety';
}

String formatKgText(double kg) => '${v2.formatKg(kg)} kg';

/// How often each rule fired over the replay, and how many sessions a hold lasted before the jump.
String _v3Counts(List<BtRow> rows) {
  var holds = 0, holdTop = 0, capNote = 0, takes = 0, allowance = 0, drops = 0, safety = 0;
  var missedSessions = 0, missedSets = 0, missedUnsafe = 0, warmMissed = 0;
  for (final r in rows) {
    final why = r.out.why;
    if (_holds(why)) {
      holds++;
      if (why.any((w) => w.contains('until the jump is earned'))) holdTop++;
      if (why.any((w) => w.startsWith('Drop set: after set'))) drops++;
      if (why.any((w) => w.startsWith('Drop set: none here'))) safety++;
    }
    if (why.any((w) => w.contains('more than the cap'))) capNote++;
    if (_takes(why)) takes++;
    if (why.any((w) => w.contains('is expected, not Failed'))) allowance++;
    // Missed minimum (logger): every working set actually logged below the bottom of its range would have got a suggested drop.
    var missed = 0;
    for (final x in r.actual) {
      if (x.isWarmup) {
        if (x.completed && x.reps < (x.targetMin ?? r.range.min)) warmMissed++;
        continue;
      }
      if (!x.isWorking || x.isFollowUp) continue;
      if (x.reps < (x.targetMin ?? r.range.min)) missed++;
    }
    if (missed > 0) {
      if (failureAllowed(exerciseName: r.exercise)) {
        missedSessions++;
        missedSets += missed;
      } else {
        missedUnsafe += missed;
      }
    }
  }

  // Hold episodes: consecutive holding suggestions for one exercise slot, at one weight. Each ends when the engine says the jump is
  // earned (the length is the sessions it took), when the lifter jumped on their own (the next session's set 1 was heavier), when
  // something else interrupts it (set 1 fell under the range), or it is still open at the end of the history.
  final bySlot = <String, List<BtRow>>{};
  for (final r in rows) {
    (bySlot['${r.exerciseId}|${r.range}'] ??= []).add(r);
  }
  final earned = <int>[], ownJump = <int>[], interrupted = <int>[], open = <int>[];
  for (final series in bySlot.values) {
    series.sort((a, b) => a.date.compareTo(b.date));
    var len = 0;
    double? at;
    for (var i = 0; i < series.length; i++) {
      final r = series[i];
      final w = r.out.sets.isEmpty ? 0.0 : r.out.sets.first.$1;
      if (_holds(r.out.why) && (at == null || (w - at).abs() < 0.01)) {
        len++;
        at = w;
        continue;
      }
      if (len > 0) {
        if (_takes(r.out.why)) {
          earned.add(len);
        } else if (r.lastSets.isNotEmpty && r.lastSets.first.weight > at! + 0.01) {
          ownJump.add(len);
        } else {
          interrupted.add(len);
        }
      }
      len = 0;
      at = null;
      if (_holds(r.out.why)) {
        len = 1;
        at = w;
      }
    }
    if (len > 0) open.add(len);
  }
  String avg(List<int> l) => l.isEmpty ? '–' : (l.reduce((a, b) => a + b) / l.length).toStringAsFixed(1);
  String dist(List<int> l) {
    if (l.isEmpty) return '–';
    final m = <int, int>{};
    for (final x in l) {
      m[x] = (m[x] ?? 0) + 1;
    }
    final keys = m.keys.toList()..sort();
    return [for (final k in keys) '$k: ${m[k]}'].join(', ');
  }

  final n = rows.length;
  return [
    '| Rule | Fired | Share of $n replayed suggestions |',
    '|---|---|---|',
    '| Big jump next → hold + one drop set after the last set (all holding suggestions) | $holds | ${pct(holds, n)} |',
    '| … of which set 1 at the top of the range | $holdTop | ${pct(holdTop, n)} |',
    '| … of which with a planned drop set | $drops | ${pct(drops, n)} |',
    '| … of which safety: no drop (rest and repeat instead) | $safety | ${pct(safety, n)} |',
    '| Cap note: even the cap + a drop cannot earn it (add-ons or a smaller step) | $capNote | ${pct(capNote, n)} |',
    '| Jump earned → take it, set 1 aims for the e1RM estimate | $takes | ${pct(takes, n)} |',
    '| First session after an increase: down to 2 under is not Failed | $allowance | ${pct(allowance, n)} |',
    '| Missed minimum: working sets logged under the range → suggested drop (logger, unchanged) | $missedSets sets in $missedSessions slots | ${pct(missedSessions, n)} of slots |',
    '| … missed sets on no-failure lifts (rest-and-repeat note instead) | $missedUnsafe | |',
    '| Warm-ups under their range (never a drop) | $warmMissed | |',
    '',
    'Sessions on hold before the jump (episodes = holding suggestions in a row for one slot at one weight):',
    '',
    '| Episode ended by | Episodes | Average sessions on hold | Distribution (sessions: episodes) |',
    '|---|---|---|---|',
    '| The engine: jump earned | ${earned.length} | ${avg(earned)} | ${dist(earned)} |',
    '| You jumped on your own (the history went heavier) | ${ownJump.length} | ${avg(ownJump)} | ${dist(ownJump)} |',
    '| Interrupted (set 1 under the range, a Repeat, …) | ${interrupted.length} | ${avg(interrupted)} | ${dist(interrupted)} |',
    '| Still holding at the end of the history | ${open.length} | ${avg(open)} | ${dist(open)} |',
    '',
  ].join('\n');
}
