import 'dart:math' as math;

import '../../../core/domain/equipment.dart';
import '../../../core/domain/gym.dart';
import '../../../core/domain/plates.dart';
import '../../../core/domain/training.dart';
import '../../readiness/domain/readiness.dart';
import '../../workout/domain/drop_suggestions.dart';
import 'energy.dart';
import 'lighter_day.dart';
import '../../../core/platform/platform_words.dart';

/// An active progression freeze caused by an ego flag.
class FreezeState {
  const FreezeState({required this.until, required this.baseWeight});
  final DateTime until;

  /// Top working weight when the freeze started; suggestions sit 5 % below it.
  final double baseWeight;

  bool isActive(DateTime now) => now.isBefore(until);

  int daysLeft(DateTime now) {
    if (!isActive(now)) return 0;
    return (until.difference(now).inHours / 24).ceil();
  }
}

/// Readiness as seen by one exercise (after the training-load modifier).
class ExerciseReadiness {
  const ExerciseReadiness({
    required this.score,
    required this.calibrating,
    this.loadPenaltyGroups = const [],
  });

  /// Neutral (60) when calibrating or data is missing, before the load penalty.
  final int score;
  final bool calibrating;

  /// Group labels that triggered the −10 training-load modifier.
  final List<String> loadPenaltyGroups;

  static const neutral = ExerciseReadiness(score: ReadinessCalculator.neutralScore, calibrating: false);

  int get adjustedScore =>
      loadPenaltyGroups.isEmpty ? score : score - ReadinessCalculator.loadPenalty;

  ReadinessBand get band => ReadinessCalculator.bandFor(adjustedScore);
}

/// "Form reset": you chose a lighter weight on purpose (to fix form). Progression restarts from
/// [weight] on [at]; older, heavier sessions no longer count (no reductions from them).
class FormReset {
  const FormReset({required this.weight, required this.at});
  final double weight;
  final DateTime at;
}

class SuggestionInput {
  const SuggestionInput({
    required this.range,
    required this.targetSets,
    required this.targetRir,
    required this.increment,
    required this.equipment,
    required this.history,
    required this.readiness,
    required this.now,
    this.freeze,
    this.bodyweight = 0,
    this.assisted = false,
    this.rangeMatched = true,
    this.grid,
    this.compound = false,
    this.fatigued = const [],
    this.energy = EnergyContext.none,
    this.formReset,
    this.efforts,
    this.model,
    this.deload = false,
    this.recoveryGates = SuggestionEngine.recoveryGatesSuggestion,
    this.earlierToday = 0,
    this.failureAllowed = true,
    this.redStreak = false,
  });

  /// The slot's prescribed rep range. A single number (20) has an internal band of ±10 % ([SuggestionEngine.bandOf]).
  final RepRange range;
  final int targetSets;

  /// Reps in reserve of the slot's first set (0 = failure).
  final int targetRir;

  /// Reps in reserve prescribed for each of the [targetSets] sets (F/2, F/1/1, 1/2 …); null = [targetRir] for all.
  final List<int>? efforts;

  /// Used only when no [grid] is given (a plain grid in this step from 0).
  final double increment;
  final EquipmentKind equipment;

  /// Finished sessions of this exercise, oldest first.
  final List<ExerciseSessionLog> history;
  final ExerciseReadiness readiness;
  final DateTime now;
  final FreezeState? freeze;

  /// For bodyweight-loaded exercises: percentage changes apply to bodyweight + weight.
  final double bodyweight;

  /// Assisted machines log assistance as negative weight (−25 = 25 kg of help).
  final bool assisted;

  /// False when none of [history] was done at [range] (e.g. imported 10–12 work for a 4–6 slot):
  /// the load is then re-anchored from the best e1RM of the last 3 sessions.
  final bool rangeMatched;

  /// The loads that exist for this exercise (Settings → My gym equipment + weights you've logged).
  final WeightGrid? grid;

  /// How the weight changes between sets (plates to move, or a pin / another dumbbell). Null = always easy.
  final LoadModel? model;

  /// Compound lifts may drop one step on a Red day; isolations never go below last session.
  final bool compound;

  /// Prime-mover muscles that are Fatigued right now (muscle recovery).
  final List<String> fatigued;

  /// Whether Fatigued muscles may turn the day into a Repeat; false = information only (a badge and the why text).
  final bool recoveryGates;

  /// Bodyweight trend and nutrition from Apple Health.
  final EnergyContext energy;
  final FormReset? formReset;

  /// A deload week you accepted: about 87.5 % of last weight, 3 reps before failure, and not a base for progression.
  final bool deload;

  /// How many times this exercise was already done earlier in the same workout.
  final int earlierToday;

  /// False where the program forbids attempting failure (Hack / pendulum squat, Smith bench): no drop sets are suggested there.
  final bool failureAllowed;

  /// Red for days on end: lighter sets, and no asking to beat last time (a deload is what is suggested then).
  final bool redStreak;
}

/// A suggested drop set right after a working set: lighter, to failure, no rest; "aim [reps]+".
class DropTarget {
  const DropTarget({required this.weight, required this.reps, required this.why, this.rir = 0, this.pause});
  final double weight;
  final int reps;
  final String why;

  /// Reps left at the end of it: 0 on a normal day, more on a lighter one.
  final int rir;

  /// Seconds before it: the second half of a set split by a short pause, at the same weight. Null = right away.
  final int? pause;

  Map<String, Object> toJson() => {'w': weight, 'r': reps, 'y': why, if (rir > 0) 'e': rir, 'p': ?pause};
  static DropTarget fromJson(Map<String, dynamic> j) =>
      DropTarget(weight: (j['w'] as num).toDouble(), reps: (j['r'] as num).toInt(), why: j['y'] as String? ?? '', rir: (j['e'] as num?)?.toInt() ?? 0, pause: (j['p'] as num?)?.toInt());
}

/// What one working set should aim for.
class SetTarget {
  const SetTarget({required this.weight, required this.reps, required this.repsHi, required this.rir, this.note, this.weightNote, this.band, this.drop, this.full});

  /// A suggested drop set after this set (first sessions at a weight reached by a big jump); null = none.
  final DropTarget? drop;

  /// On a lighter day: what this set was last time, for whoever feels strong today. Null when it is the same set.
  final ({double weight, int reps, int rir})? full;

  /// The band of a single-number slot (20 → 18–22); null for a normal range.
  final RepRange? band;

  final double weight;

  /// The rep target (the low end of the band: the number to reach).
  final int reps;

  /// The high end of the band; equal to [reps] when the target is one number.
  final int repsHi;

  /// Reps in reserve prescribed for this set (0 = failure).
  final int rir;

  /// "fatigue expected": this set is expected to land below the range.
  final String? note;

  /// Why this set's weight differs from the one before ("set 2 stays at 55: removing 2.5 each side is easy").
  final String? weightNote;

  String get repsText => reps == repsHi ? '$reps' : '$reps–$repsHi';

  Map<String, Object> toJson() => {
        'w': weight,
        'r': reps,
        'h': repsHi,
        'e': rir,
        'n': ?note,
        'wn': ?weightNote,
        if (band != null) 'b': [band!.min, band!.max],
        if (drop != null) 'd': drop!.toJson(),
        if (full != null) 'f': [full!.weight, full!.reps, full!.rir],
      };

  static SetTarget fromJson(Map<String, dynamic> j) => SetTarget(
        weight: (j['w'] as num).toDouble(),
        reps: (j['r'] as num).toInt(),
        repsHi: (j['h'] as num).toInt(),
        rir: (j['e'] as num?)?.toInt() ?? 0,
        note: j['n'] as String?,
        weightNote: j['wn'] as String?,
        band: j['b'] == null ? null : RepRange((j['b'] as List)[0] as int, (j['b'] as List)[1] as int),
        drop: j['d'] == null ? null : DropTarget.fromJson(j['d'] as Map<String, dynamic>),
        full: switch (j['f']) { [final num w, final num r, final num e] => (weight: w.toDouble(), reps: r.toInt(), rir: e.toInt()), _ => null },
      );
}

/// Holding at a weight because the next one is a big jump: what earning it takes. [effective] = set 1's reps last time + the credit for
/// the drop set after it ([SuggestionEngine.dropCredit] × its reps); [required] = the reps at the current weight whose e1RM supports
/// the bottom of the range at [next].
class JumpReadiness {
  const JumpReadiness({required this.next, required this.effective, required this.required, this.unreachable = false});
  final double next;
  final double effective;
  final int required;

  /// Even the rep cap plus a drop set's credit can't reach [required]: add-ons or a smaller step.
  final bool unreachable;

  bool get ready => effective >= required - 1e-9;

  /// "Ready for 40 kg: 22 / 25 effective reps".
  String get line => 'Ready for ${formatKg(next)} kg: ${formatReps(effective)} / $required effective reps';
}

/// Effective reps as shown: whole numbers plain, otherwise one decimal (22.9).
String formatReps(double r) {
  final t = (r * 10).floorToDouble() / 10;
  return t == t.roundToDouble() ? t.toStringAsFixed(0) : t.toStringAsFixed(1);
}

/// The work of a lighter day against last time's, in kg (working sets; reps when the bodyweight is unknown).
class LighterDayInfo {
  const LighterDayInfo({required this.before, required this.work, required this.reason, this.bodyweight = 0, this.inReps = false});
  final double before, work;
  final String reason;

  /// Added to every set's load (pull-ups); [inReps]: it is not known, so the work is the reps alone.
  final double bodyweight;
  final bool inReps;

  /// The work of one set, as [before] and [work] count it.
  double of(double weight, int reps) => inReps ? reps.toDouble() : (weight + bodyweight) * reps;

  /// Asks for more than last time (not after days of Red).
  bool get beats => work > before + 0.01;

  int get percent => before <= 0 ? 0 : ((work / before - 1) * 100).round();
  LighterDayInfo operator +(LighterDayInfo o) => LighterDayInfo(before: before + o.before, work: work + o.work, reason: reason, bodyweight: bodyweight, inReps: inReps || o.inReps);

  Map<String, Object> toJson() => {'before': before, 'work': work, 'reason': reason, if (bodyweight > 0) 'bw': bodyweight, if (inReps) 'reps': true};
  static LighterDayInfo? fromJson(Object? j) => j is Map<String, dynamic>
      ? LighterDayInfo(before: (j['before'] as num).toDouble(), work: (j['work'] as num).toDouble(), reason: j['reason'] as String? ?? '', bodyweight: (j['bw'] as num?)?.toDouble() ?? 0, inReps: j['reps'] == true)
      : null;
}

class Suggestion {
  const Suggestion({
    required this.kind,
    required this.weight,
    required this.reps,
    required this.sets,
    required this.rir,
    required this.headline,
    required this.why,
    this.techniqueDay = false,
    this.rampUp = false,
    this.band = ReadinessBand.green,
    this.formResetHint,
    this.maxReached = false,
    this.downNote,
    this.lighterOption,
    this.setTargets = const [],
    this.repBand,
    this.fastTrack = false,
    this.stepAdvice,
    this.redOption,
    this.reanchored = false,
    this.repeat,
    this.recoveryInfo,
    this.dropNote,
    this.jumpReady,
    this.readyLineOverride,
    this.lighterDay,
  });

  final SuggestionKind kind;

  /// Set 1's weight and rep target (see [setTargets] for every set).
  final double weight;
  final int reps;

  /// The number of working sets (always the routine's).
  final int sets;
  final int rir;
  final String headline;

  /// The target of every working set, in order ([sets] entries); empty only for old stored suggestions.
  final List<SetTarget> setTargets;

  /// The chain behind the number, one step per line, each starting with its stage:
  /// "Base:", "Rule:", "Sets:", "Equipment:", "Readiness:", "Recovery:", "Nutrition:", "Weight:".
  final List<String> why;
  final bool techniqueDay;

  /// Calibration: ramp the weight up across sets instead of a fixed load.
  final bool rampUp;
  final ReadinessBand band;

  /// Set when the last session looks like a deliberate step down to fix form: the weight a
  /// "Form reset" would restart from.
  final double? formResetHint;

  /// The target weight is the exercise's max load: only reps can progress.
  final bool maxReached;

  /// "↓ from 10 kg: …" whenever the target is below last time's weight; null otherwise. A decrease without a stated rule is a
  /// bug (asserted in debug builds and in tests).
  final String? downNote;

  /// After three sessions in a row below the range at one weight (two in a deficit): a lighter weight the lifter may choose. Never applied.
  final double? lighterOption;

  /// The rep band a single-number slot is judged by (20 → 18–22); null for a normal range.
  final RepRange? repBand;

  /// Set 1 beat the range by a lot: the next weight came from the e1RM, not a single step.
  final bool fastTrack;

  /// The jump to the next weight would put set 1 more than 2 under the range (hard cap): take it knowing, or use add-ons.
  final String? stepAdvice;

  /// On a Red day: the option of stopping one rep short, at the same weight.
  final String? redOption;

  /// The weight was re-derived from e1RM (no history at this slot).
  final bool reanchored;

  /// 'readiness' | 'recovery' when the day was turned into a Repeat.
  final String? repeat;

  /// "Fatigued" muscles named when recovery is information only.
  final String? recoveryInfo;

  /// A drop set would be suggested, but this lift is never taken to failure: rest and repeat instead.
  final String? dropNote;

  /// Holding before a big jump: progress toward earning it ("Ready for 40 kg: 22 / 25 effective reps"); null otherwise.
  final JumpReadiness? jumpReady;

  /// A suggestion combined from several slots: their [jumpReady] lines, each named by its slot.
  final String? readyLineOverride;

  /// A Yellow or Red day planned with less weight and no less work; the sets' [SetTarget.full] is last time.
  final LighterDayInfo? lighterDay;

  /// The targets of the sets, from [setTargets] or, for a stored suggestion without them, set 1's weight and reps repeated.
  List<SetTarget> get perSet => setTargets.isNotEmpty
      ? setTargets
      : [for (var i = 0; i < sets; i++) SetTarget(weight: weight, reps: reps, repsHi: reps, rir: rir)];
}

/// Shown at max load, in the logger and in the suggestion's explanation.
const String maxReachedMessage = 'Machine max reached: progress with reps or switch variation';

/// Loads as the lifter reads them. Multiples of 0.25 kg (plates, micro-plates) show exactly;
/// anything else (pound conversions from the Liftoff import, stored at full precision) is
/// rounded to the nearest 0.5 kg for display.
String formatKg(double kg) {
  final quarters = kg * 4;
  if ((quarters - quarters.roundToDouble()).abs() > 1e-6) kg = (kg * 2).roundToDouble() / 2;
  if (kg == kg.roundToDouble()) return kg.toStringAsFixed(0);
  final s = kg.toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

String formatRpe(double rpe) => rpe == rpe.roundToDouble() ? rpe.toStringAsFixed(0) : rpe.toStringAsFixed(1);

/// Double progression on the weights that exist, driven by **set 1**: the weight goes up when set 1 reaches the top of its range at its
/// prescribed effort and every later set stays within one rep of the bottom; it is "failed" only when set 1 misses the bottom. Every
/// working set has its own target. A Yellow or Red day may lower the weight, never the work ([lighterPlan]); recovery and nutrition lower neither. Every step is explained in
/// [Suggestion.why].
class SuggestionEngine {
  const SuggestionEngine();

  static const double failureReduction = 0.05;
  static const double freezeReduction = 0.05;
  static const double calibrationStopRpe = 8;

  /// A jump to the next available weight bigger than this (relative) is a big jump: the weight is held, with one drop set after the
  /// slot's last working set, until the jump is earned ([JumpReadiness]).
  static const double bigJump = 0.10;

  /// On the first session at a weight reached by a big jump, set 1 may land this many reps under the bottom of the range (or band)
  /// without counting as Failed.
  static const int bigJumpBelow = 2;

  /// Reps above the top of the range (or band) are allowed up to the top + this: while holding before a big jump, and when no heavier
  /// weight exists.
  static const int extendCap = 6;

  /// Big-jump readiness (a heuristic, not a law): each rep of the drop set after the top set counts this much toward the reps needed
  /// at the current weight. The drop only counts at [dropCreditMin]–[dropCreditMax] of the top set's load, taken to failure.
  static const double dropCredit = 0.3;
  static const double dropCreditMin = 0.70;
  static const double dropCreditMax = 0.85;

  /// The hold-phase drop set: about this much lighter than the last working set (snapped to an easy change, inside the credit window).
  static const double holdDropPct = 0.20;

  /// Reps needed at [current] (effective load) for an e1RM (Epley) that supports [targetMin] reps at [next] at [rir] in reserve.
  /// 35 → 40 kg for 18: 40 × (1 + 18/30) = 64 → 30 × (64 / 35 − 1) = 24.9 → 25.
  static int requiredReps({required double current, required double next, required int targetMin, int rir = 0}) {
    if (current <= 0) return 1 << 20;
    final need = next * (1 + (targetMin + rir) / 30);
    return math.max(1, (((need / current) - 1) * 30 - rir - 1e-6).ceil());
  }

  /// The drop set of [log] that earns readiness credit: after a working set, at [dropCreditMin]–[dropCreditMax] of [topWeight]
  /// (effective loads), taken to failure (RPE 9.5+ or logged without effort). The one with the most reps.
  static LoggedSet? creditDrop(ExerciseSessionLog log, double topWeight, {double bodyweight = 0}) {
    LoggedSet? best;
    final top = topWeight + bodyweight;
    if (top <= 0) return null;
    for (final x in log.sets) {
      if (!x.isDrop || x.isWarmup || !x.completed || x.reps <= 0) continue;
      final ratio = (x.weight + bodyweight) / top;
      if (ratio < dropCreditMin - 1e-9 || ratio > dropCreditMax + 1e-9) continue;
      if ((x.rpe ?? 10.0 - (x.slotRir ?? 0)) < 9.5) continue;
      if (best == null || x.reps > best.reps) best = x;
    }
    return best;
  }

  /// Sessions in a row below the range, at the same weight, before a lighter weight is offered (never applied); two in a detected deficit.
  static const int lighterOptionAfter = 3;
  static const int lighterOptionAfterDeficit = 2;

  /// A later set may land this many reps under the bottom of the range and still let set 1's weight go up.
  static const int laterSetSlack = 1;

  /// A single-number slot (20) is judged by a band of this much either side (18–22).
  static const double singleBand = 0.10;

  /// Overshoot fast-track: set 1 beat the top by this many reps, or reached it with this many more reps in reserve than prescribed.
  static const int overshootReps = 3;
  static const int overshootExtraRir = 2;

  /// The fast-track weight never exceeds this fraction above last time's or this many grid steps.
  static const double fastTrackMaxRise = 0.15;
  static const int fastTrackMaxSteps = 3;

  /// Re-anchoring from e1RM, slots of this many reps or more: Epley overstates high-rep maxes.
  static const int highRepFrom = 15;
  static const double highRepFactor = 0.9;

  /// …and when the same exercise was already done earlier in the workout.
  static const double sameWorkoutFactor = 0.9;

  /// A deload week you accept: weights at this fraction (snapped to your grid), this many reps before failure.
  static const double deloadFactor = 0.875;
  static const int deloadRir = 3;

  /// Whether Fatigued muscles may turn a day into a Repeat. The backtest (docs/engine/BACKTEST_AFTER.md) found recovery forced a
  /// Repeat on far less than 20 % of the suggestions of every routine day, so it stays a gate (counting the prime mover directly and
  /// synergists at half weight); above 20 % for any day it would be information only.
  static const bool recoveryGatesSuggestion = true;

  /// The rep band a slot is judged by: the range itself, or for a single number n the band n ± 10 % (10 → 9–11, 20 → 18–22, 30 → 27–33).
  static RepRange bandOf(RepRange r) {
    if (r.min != r.max) return r;
    final n = r.min;
    final lo = math.max(1, (n * (1 - singleBand)).round());
    final hi = math.max(n, (n * (1 + singleBand)).round());
    return RepRange(math.min(lo, n), hi);
  }

  /// Reps you can do at [weight] (effective load) at [rir] reps in reserve, given an e1RM; at least 1.
  static int repsAt(double e1rm, double weight, int rir) {
    if (weight <= 0) return 1;
    final r = ((e1rm / weight) - 1) * 30 - rir;
    return math.max(1, (r + 1e-6).floor());
  }

  Suggestion suggest(SuggestionInput input) {
    final grid = input.grid ?? _plainGrid(input);
    var all = input.history.where((l) => l.hasWorkingSets).toList();
    final reset = input.formReset;
    if (reset != null) all = [for (final l in all) if (!dateOnlyOf(l.date).isBefore(dateOnlyOf(reset.at))) l];
    if (all.isEmpty && reset == null) return _calibration(input, grid);

    // Readiness is applied after progression, so a small-deload day (load cut for recovery, not performance) or a deload week is not the
    // progression base. Use the last normal session instead.
    // A lighter day says nothing about the next weight when even its first set was lighter; else its first set counts, and the lighter
    // ones after it stand for what they were.
    final normal = [for (final l in all) if (!l.techniqueDay && !l.startsLighter) l.asFull];
    final logs = normal.isEmpty ? [for (final l in all) l.asFull] : normal;
    final slot = input.range;
    final range = bandOf(slot);
    final single = slot.min == slot.max;
    // Where a set aims after the weight changes: the bottom of a range, the number itself for a single-number slot.
    final aim = single ? slot.min : range.min;
    final n = input.targetSets;
    final efforts = [for (var k = 0; k < n; k++) _rirOf(input, k)];
    final bw = input.bodyweight;
    final why = <String>[];
    final energy = input.energy;
    if (single) why.add('Band: $slot is judged as ${range.min}–${range.max} (±${(singleBand * 100).round()} %).');

    late SuggestionKind kind;
    double lastTop;
    double? resetHint;
    double? lighter;
    var reanchored = false;
    var fastTrack = false;
    String? stepAdvice;
    // Holding before a big jump: progress toward it, and last time's credited drop (its reps are the next drop's aim).
    JumpReadiness? jumpReady;
    LoggedSet? lastDrop;
    // The plates on the machine after the last working set (plate-loaded equipment), for an easy drop.
    Loadout? lastLoad;

    // Per-set plan before readiness: weights and (low, high) rep targets.
    late List<double> weights;
    late List<(int, int)> reps;
    final notes = List<String?>.filled(n, null);
    final weightNotes = List<String?>.filled(n, null);

    // Why the target may sit below last time's weight. Every decrease must have one (asserted below); there is no
    // silent way down.
    String? decreaseWhy;
    ExerciseSessionLog? last;

    if (logs.isEmpty) {
      // Form reset with nothing logged since: start from the reset weight.
      lastTop = reset!.weight;
      weights = List.filled(n, reset.weight);
      reps = List.filled(n, (aim, aim));
      kind = SuggestionKind.seeded;
      why.add('Base: form reset on ${_d(reset.at)} at ${_loadText(reset.weight)}; nothing logged since.');
      why.add('Rule: progression restarts from the reset weight at $aim reps.');
    } else {
      last = logs.last;
      final working = last.workingSets;
      final s1 = working.first;
      // Progression reads from set 1: a lighter later set that was chosen on purpose is not a regression.
      lastTop = s1.weight;
      why.add('Base: ${_describe('last session', last)}${reset != null ? ' (since your form reset on ${_d(reset.at)})' : ''}');

      if (last.suggestionKind == SuggestionKind.calibration || !input.rangeMatched) {
        final recent = logs.sublist(math.max(0, logs.length - 3));
        final best = recent.map((l) => _bestSet(l, bw)).reduce((a, b) => b.e1rm(bodyweight: bw) > a.e1rm(bodyweight: bw) ? b : a);
        final e1rm = best.e1rm(bodyweight: bw);
        var w = e1rm / (1 + (aim + efforts[0]) / 30) - bw;
        kind = SuggestionKind.seeded;
        reanchored = true;
        why.add(last.suggestionKind == SuggestionKind.calibration
            ? 'Rule: calibration best set ${_loadText(best.weight)} × ${best.reps} @ RPE ${formatRpe(best.effectiveRpe)} '
                '→ e1RM ${e1rm.toStringAsFixed(1)} kg → ${formatKg(w)} kg for $aim reps at ${efforts[0]} RIR.'
            : 'Rule: no recent sets at $slot. Best of the last ${recent.length} session(s): ${_loadText(best.weight)} × ${best.reps} '
                '@ RPE ${formatRpe(best.effectiveRpe)} → e1RM ${e1rm.toStringAsFixed(1)} kg → ${formatKg(w)} kg for $aim reps at ${efforts[0]} RIR.');
        // High-rep slots: Epley overstates the max, and a second set of the same exercise in one workout starts fatigued.
        if (last.suggestionKind != SuggestionKind.calibration && slot.min >= highRepFrom) {
          final before = w;
          w = (w + bw) * highRepFactor - bw;
          why.add('Rule: $slot is a high-rep slot, so the e1RM weight is cut ${((1 - highRepFactor) * 100).round()} % '
              '(${formatKg(before)} → ${formatKg(w)} kg).');
          if (input.earlierToday > 0) {
            final b2 = w;
            w = (w + bw) * sameWorkoutFactor - bw;
            why.add('Rule: this exercise was already done earlier in the workout, so another ${((1 - sameWorkoutFactor) * 100).round()} % off '
                '(${formatKg(b2)} → ${formatKg(w)} kg).');
          }
        }
        decreaseWhy = last.suggestionKind == SuggestionKind.calibration
            ? 'your calibration sets set the starting load for $slot'
            : 'you have no recent sets at $slot, so it starts from your best estimated max';
        weights = List.filled(n, w);
        reps = List.filled(n, (aim, aim));
      } else {
        // Effort is judged against the prescription: going to failure is never a failed set, only missing the bottom of the range is.
        // The top only counts at the prescribed effort; a set logged without effort counts at the prescribed effort.
        final maxRpe0 = 10.0 - efforts[0];
        // The weight before the last change of set 1's weight, when that change was up. Set 1's target at a new weight is the e1RM
        // estimate there, which can sit under the range, so the first session after any increase gets the allowance below.
        double? jumpedFrom;
        var firstAtJump = false;
        for (var i = logs.length - 2; i >= 0; i--) {
          final w0 = logs[i].workingSets.first.weight;
          if ((w0 - lastTop).abs() < 0.01) continue;
          if (w0 < lastTop) {
            jumpedFrom = w0;
            firstAtJump = i == logs.length - 2;
          }
          break;
        }
        // First session after an increase: down to [bigJumpBelow] reps under the range is expected, not a failure.
        final expectedShort = jumpedFrom != null && firstAtJump && s1.reps < range.min && s1.reps >= range.min - bigJumpBelow;
        final set1Failed = s1.reps < range.min && !expectedShort;
        final set1Top = s1.reps >= range.max && s1.effectiveRpe <= maxRpe0 + 1e-9;
        // Later sets (at their own prescribed effort) must stay within a rep of the bottom: fatigue under the range is expected.
        int? badSet;
        for (var k = 1; k < working.length; k++) {
          // Judged at its own prescribed effort: a set taken harder than prescribed counts for the reps that effort would have given.
          if (_reps(working[k], _rirOf(input, k)) < range.min - laterSetSlack) {
            badSet = k;
            break;
          }
        }
        final rir0 = efforts[0];
        final e1rm1 = s1.e1rm(bodyweight: bw);

        if (set1Failed) {
          // Only set 1 missing the bottom is a failed session. Missing reps never lowers the weight by itself: hold it and try again.
          kind = SuggestionKind.addReps;
          weights = List.filled(n, lastTop);
          reps = List.filled(n, (aim, aim));
          why.add('Rule: set 1 (${s1.reps} reps) fell below $range → hold ${_loadText(lastTop)} and try again for $aim reps '
              '(the weight only goes down if you choose it).');
          final after = energy.deficit ? lighterOptionAfterDeficit : lighterOptionAfter;
          if (_belowRangeStreak(logs, range) >= after) {
            lighter = _reduced(input, grid, lastTop, failureReduction);
            if (lighter >= lastTop - 0.01) lighter = null;
            if (lighter != null) {
              why.add('Option: $after sessions in a row below $range at ${_loadText(lastTop)}${energy.deficit ? ' (in a deficit it is offered sooner)' : ''} → a lighter option, '
                  '${_loadText(lighter)}, is offered. It is never applied for you.');
            }
          }
        } else if (set1Top && badSet == null) {
          final next = grid.next(lastTop);
          final jump = grid.nextJump(lastTop, bodyweight: bw);
          final overshoot = s1.reps >= range.max + overshootReps || s1.effectiveRpe <= maxRpe0 - overshootExtraRir + 1e-9;
          if (next == null && grid.atMax(lastTop)) {
            // The machine's max load: reps keep progressing past the range, with no cap.
            kind = SuggestionKind.addReps;
            weights = List.filled(n, lastTop);
            reps = List.filled(n, (s1.reps + 1, s1.reps + 1));
            why.add('Rule: top of $range at the max load (${_loadText(lastTop)}) → same weight, aim for ${s1.reps + 1} reps. $maxReachedMessage.');
          } else if (next == null) {
            kind = SuggestionKind.addReps;
            weights = List.filled(n, lastTop);
            final t = math.min(range.max + extendCap, s1.reps + 1);
            reps = List.filled(n, (t, t));
            why.add('Rule: top of $range, but ${_loadText(lastTop)} is the heaviest you have → keep it and add reps.');
          } else {
            // The weight to go to: the next one, or (overshoot) what the e1RM says, capped at +15 % or 3 grid steps.
            var target = next;
            String? ftWhy;
            if (overshoot && e1rm1 > 0) {
              final wNeed = e1rm1 / (1 + (aim + rir0) / 30) - bw;
              final capPct = lastTop + fastTrackMaxRise * math.max(1.0, lastTop + bw);
              var capSteps = lastTop;
              for (var i = 0; i < fastTrackMaxSteps; i++) {
                capSteps = grid.next(capSteps) ?? capSteps;
              }
              final cap = math.min(capPct, capSteps);
              final cand = grid.snapDown(math.min(wNeed, cap));
              if (cand > next + 0.01) {
                target = cand;
                fastTrack = true;
                ftWhy = s1.reps >= range.max + overshootReps
                    ? 'you beat the range by ${s1.reps - range.max} reps'
                    : 'you hit the top with ${(maxRpe0 - s1.effectiveRpe).round()} more in reserve than prescribed';
                why.add('Overshoot: $ftWhy → the e1RM (${e1rm1.toStringAsFixed(1)} kg) supports ${formatKg(wNeed)} kg for $aim reps; '
                    'capped at ${(fastTrackMaxRise * 100).round()} % or $fastTrackMaxSteps steps → ${_loadText(target)}.');
              }
            }
            final bigJumpTest = !fastTrack && jump != null && jump > bigJump && lastTop + bw > 0;
            var hold = false;
            if (bigJumpTest) {
              // Big jump: hold the weight (with one drop set after the last working set) until set 1's reps, plus the drop's credit,
              // reach what the bottom of the range at the next weight needs.
              final (r, credit) = _readiness(last, s1, lastTop, next, range, rir0, bw);
              final need = r.required;
              final capReps = range.max + extendCap;
              final unreachable = r.unreachable;
              final pct = '+${(jump * 100).round()} %';
              final how = 'set 1 ${s1.reps}${credit == null ? '' : ' + $dropCredit × ${credit.reps} (drop at ${_loadText(credit.weight)})'} = '
                  '${formatReps(r.effective)} effective reps; ${_loadText(next)} × ${range.min} needs $need at ${_loadText(lastTop)} (Epley)';
              if (unreachable) {
                stepAdvice = '${_loadText(lastTop)} → ${_loadText(next)} is $pct: the bottom of $range there needs $need reps at '
                    '${_loadText(lastTop)}, more than the cap of $capReps even with a drop set. Add an add-on (a 1.25 or 2.5 kg magnet, '
                    'fractional plates) or use a smaller step; at $capReps reps the jump is taken anyway.';
              }
              if (!r.ready && s1.reps < capReps) {
                hold = true;
                jumpReady = r;
                lastDrop = credit;
                kind = SuggestionKind.addReps;
                weights = List.filled(n, lastTop);
                final t = math.min(capReps, s1.reps + 1);
                reps = List.filled(n, (t, t));
                why.add('Rule: set 1 hit the top of $range, but ${_loadText(next)} is a big jump ($pct) → hold ${_loadText(lastTop)}, '
                    'beat ${s1.reps} reps (up to $capReps), one drop set after the last set, until the jump is earned.');
                why.add('Ready: ${r.line}: $how. Each drop rep counts $dropCredit (only a drop at '
                    '${(dropCreditMin * 100).round()}–${(dropCreditMax * 100).round()} % of the top weight, to failure); a heuristic.');
                if (stepAdvice != null) why.add('Rule: $stepAdvice');
              } else {
                why.add('Ready: ${r.ready ? r.line : 'set 1 is at the cap of $capReps reps'}: $how → take the jump.');
                if (stepAdvice != null) why.add('Rule: $stepAdvice');
              }
            }
            if (!hold) {
              kind = SuggestionKind.increase;
              weights = List.filled(n, target);
              why.add('Rule: set 1 hit the top of $range at the prescribed effort '
                  '(${rir0 == 0 ? 'failure' : 'RPE ≤ ${formatRpe(maxRpe0)}'})'
                  '${working.length > 1 ? ' and the later sets stayed within $laterSetSlack rep of the bottom' : ''} '
                  '→ ${fastTrack ? 'overshoot weight' : 'next available weight'} ${_loadText(target)}.');
              // Set 1's target at the new weight comes from the e1RM (below), never the slot's nominal number.
              final est = repsAt(e1rm1, target + bw, rir0);
              if (est < range.min) {
                notes[0] = 'under the range is expected after the jump';
                why.add('Target: the e1RM says about $est rep${est == 1 ? '' : 's'} at ${_loadText(target)}'
                    ' (under $range: down to ${range.min - bigJumpBelow} is expected on this first session and is not Failed).');
              }
              reps = List.filled(n, (aim, aim));
            }
          }
        } else {
          kind = SuggestionKind.addReps;
          weights = List.filled(n, lastTop);
          final t = math.min(range.max, s1.reps + 1);
          reps = List.filled(n, (t, t));
          if (set1Top && badSet != null) {
            why.add('Rule: set 1 hit the top of $range but set ${badSet + 1} (${working[badSet].reps} reps${_reps(working[badSet], _rirOf(input, badSet)) != working[badSet].reps ? ', ${_reps(working[badSet], _rirOf(input, badSet))} at its prescribed effort' : ''}) '
                'fell more than $laterSetSlack rep under the bottom → same weight, bring the later sets up first.');
          } else {
            why.add(expectedShort
                ? 'Rule: first session after the increase (${_loadText(jumpedFrom)} → ${_loadText(lastTop)}): ${s1.reps} reps, under $range by no more '
                    'than $bigJumpBelow, is expected, not Failed → same weight, beat ${s1.reps} reps.'
                : s1.reps >= range.max
                    ? 'Rule: top of $range reached but past the prescribed effort → same weight, own the reps.'
                    : 'Rule: set 1 within $range → same weight, beat last time\'s ${s1.reps} reps.');
            // Inside the range with a big jump next: still the hold phase (one drop after the last set, the progress line), so a
            // session that slips under the top keeps working toward the jump. It never moves up from here.
            final next = grid.next(lastTop);
            final jump = grid.nextJump(lastTop, bodyweight: bw);
            if (!expectedShort && s1.reps >= range.min && next != null && jump != null && jump > bigJump && lastTop + bw > 0) {
              final (r, credit) = _readiness(last, s1, lastTop, next, range, rir0, bw);
              jumpReady = r;
              lastDrop = credit;
              why.add('Ready: ${r.line} (${_loadText(next)} is +${(jump * 100).round()} %, a big jump: one drop set after the last set until it is earned).');
            }
          }
        }

        // The per-set targets: each set from its own last performance, at its own prescribed effort.
        final base = weights.first;
        final raised = base > lastTop + 0.01;
        var lowered = false;
        final chainLoads = <Loadout?>[];
        for (var k = 0; k < n; k++) {
          final src = k < working.length ? working[k] : (working.length > 1 ? working.last : s1);
          final rir = efforts[k];
          final srcE1 = src.e1rm(bodyweight: bw);
          // A later set keeps the weight it had last time (a lighter set you chose, or a ramp up); only a set that was at set 1's weight
          // moves with it.
          var wk = k == 0 ? base : (src.weight);
          final atTop = (src.weight - lastTop).abs() < 0.01;
          if (k > 0 && atTop) wk = base;
          // After an increase, a set that was at set 1's weight may stay at last time's weight when the new one would push it under the
          // range, but only when changing the weight is easy (a pin, another pair of dumbbells, or only adding / removing plates).
          if (k > 0 && raised && atTop) {
            final estNew = repsAt(srcE1, base + bw, rir);
            final estOld = repsAt(srcE1, lastTop + bw, rir);
            if (lowered || (estNew < range.min && estOld >= range.min)) {
              final model = input.model;
              final from = chainLoads.isEmpty ? null : chainLoads.last;
              final easy = model == null || model.easy(from, lastTop);
              if (easy) {
                lowered = true;
                wk = lastTop;
                final mv = model?.move(from, lastTop);
                final plate = model != null && model.plateBased && mv != null;
                weightNotes[k] = plate ? mv.text : 'at ${_loadText(lastTop)}';
                why.add('Equipment: set ${k + 1} stays at ${_loadText(lastTop)} (the new ${_loadText(base)} would push it under $range) because '
                    '${plate ? 'only plates ${mv.remove.count > 0 ? 'come off' : 'go on'} (${mv.text})' : 'changing the pin / dumbbells is easy'}.');
              } else {
                why.add('Equipment: set ${k + 1} would stay in the range at ${_loadText(lastTop)}, but going back is awkward on this machine '
                    '(plates come off and others go on), so all sets use ${_loadText(base)}.');
              }
            }
          }
          weights[k] = wk;
          final model = input.model;
          if (model != null && model.plateBased) {
            final from = chainLoads.isEmpty ? null : chainLoads.last;
            chainLoads.add(model.move(from, wk)?.to ?? from);
            lastLoad = chainLoads.last;
          }
          // Reps. Set 1 aims to beat its reps; later sets show a realistic band from their own history.
          if (k == 0) {
            if (kind == SuggestionKind.increase) {
              // A new weight: the e1RM estimate there, clamped to the range (never above what the e1RM supports).
              final est = repsAt(srcE1, wk + bw, rir);
              final lo = math.min(aim, est);
              reps[0] = (lo, math.max(lo, math.min(range.max, est)));
            }
            // otherwise set 1's target was set by the rule above
          } else {
            var int0 = repsAt(srcE1, wk + bw, rir) - (k >= working.length && working.length == 1 ? math.min<int>(k, 3) : 0);
            // After the weight went up, a later set never aims above set 1's band (fatigue only takes reps away).
            if (kind == SuggestionKind.increase && (wk - weights[0]).abs() < 0.01) int0 = math.min<int>(int0, reps[0].$2);
            final int est = int0;
            final int lo = math.max<int>(1, est);
            final atHeld = kind == SuggestionKind.addReps && (wk - src.weight).abs() < 0.01;
            final int hiCap = math.max<int>(lo, range.max);
            final int hi = (atHeld || lowered) ? math.min<int>(hiCap, lo + 1) : lo;
            reps[k] = (lo, math.max<int>(lo, hi));
            if (lo < range.min) notes[k] = 'fatigue expected';
          }
        }
        if (n > 1) {
          why.add('Sets: ${[for (var k = 0; k < n; k++) 'set ${k + 1} ${formatKg(weights[k])} kg × ${reps[k].$1 == reps[k].$2 ? reps[k].$1 : '${reps[k].$1}–${reps[k].$2}'}${notes[k] == null ? '' : ' (${notes[k]})'}'].join(', ')}.');
        }

        // A deliberate step down at the top of the range looks like a form reset.
        final previous = logs.length > 1 ? logs.sublist(math.max(0, logs.length - 4), logs.length - 1) : const <ExerciseSessionLog>[];
        final prevBest = previous.isEmpty ? null : previous.map((l) => l.workingSets.first.weight).reduce(math.max);
        final hitTop = working.any((x) => (x.weight - lastTop).abs() < 0.01 && x.reps >= range.max);
        if (prevBest != null && grid.previous(prevBest) != null && lastTop <= grid.previous(prevBest)! + 0.01 && hitTop && !last.techniqueDay) {
          resetHint = lastTop;
          why.add('Form reset? You went from ${_loadText(prevBest)} to ${_loadText(lastTop)} and hit ${range.max}+ reps. If that was on purpose, '
              'use Form reset so progression starts from ${_loadText(lastTop)} and the heavier sessions stop counting.');
        }
      }
    }

    // The routine's set count is never changed by any coaching input.
    final sets = n;

    // Ego freeze overrides progression: the one deliberate way down, always shown.
    final freeze = input.freeze;
    if (freeze != null && freeze.isActive(input.now)) {
      final frozen = grid.snapDown((freeze.baseWeight + bw) * (1 - freezeReduction) - bw);
      if (frozen < weights.first - 0.01) decreaseWhy = 'ego flag: progression is frozen ${freeze.daysLeft(input.now)} more day(s) at 5 % below ${formatKg(freeze.baseWeight)} kg';
      weights = [for (final w in weights) math.min(w, frozen)];
      kind = SuggestionKind.egoFreeze;
      reps = List.filled(n, (aim, aim));
      fastTrack = false;
      why.add('Rule: ego flag, progression frozen for ${freeze.daysLeft(input.now)} more day(s) '
          '→ 5 % below ${formatKg(freeze.baseWeight)} kg.');
    }

    // Readiness + recovery adjust the target, never the weight downwards and never the volume: a day that isn't
    // Green (or, when recovery gates, a Fatigued muscle) means "repeat": what you actually did on each set last time.
    final r = input.readiness;
    final band = r.band;
    var adjustment = '';
    String? repeat;
    String? redOption;
    String? recoveryInfo;
    LighterPlan? plan;
    LighterDayInfo? lighterDay;
    if (r.loadPenaltyGroups.isNotEmpty) {
      why.add('Readiness: ${r.loadPenaltyGroups.join(', ')} volume over the last 7 days is above 1.5× your 4-week average '
          '→ readiness −${ReadinessCalculator.loadPenalty} for this exercise.');
    }
    final scoreText = r.calibrating ? 'calibrating, treated as Green' : '${r.adjustedScore}';
    final fatiguedNames = input.fatigued.map((m) => m.toLowerCase()).join(', ');
    final gating = input.fatigued.isNotEmpty && input.recoveryGates;
    if (input.fatigued.isNotEmpty && !input.recoveryGates) recoveryInfo = fatiguedNames;
    final cause = [
      if (band != ReadinessBand.green) 'Readiness ${band.label} ($scoreText)',
      if (gating) '$fatiguedNames Fatigued',
    ].join(' + ');
    final lastSets = last?.workingSets ?? const <LoggedSet>[];
    if (band == ReadinessBand.green && !gating) {
      why.add('Readiness: Green ($scoreText) → no change.');
      if (recoveryInfo != null) why.add('Recovery: $fatiguedNames Fatigued (information only, the suggestion is not changed).');
    } else if (weights.first >= lastTop - 0.01 && kind != SuggestionKind.egoFreeze && kind != SuggestionKind.seeded && lastSets.isNotEmpty) {
      // Repeat = each set as it was last time (its own weight and reps), never the best reps on every set.
      final rw = <double>[], rr = <(int, int)>[];
      for (var k = 0; k < n; k++) {
        final src = lastSets[math.min(k, lastSets.length - 1)];
        rw.add(src.weight);
        rr.add((src.reps, src.reps));
      }
      weights = rw;
      reps = rr;
      for (var k = 0; k < n; k++) {
        notes[k] = null;
        weightNotes[k] = null;
      }
      fastTrack = false;
      stepAdvice = null;
      if (kind == SuggestionKind.increase) kind = SuggestionKind.addReps;
      final red = band == ReadinessBand.red;
      var inARow = 0;
      for (final l in all.reversed) {
        if (!l.isLighter) break;
        inARow++;
      }
      // Yellow goes back to last time's weights after two lighter sessions; Red never has to.
      final due = !red && inARow >= LighterDay.inARow;
      if (band != ReadinessBand.green && !input.deload && !due) {
        plan = lighterPlan(
          full: [
            for (var k = 0; k < n; k++)
              FullSet(
                weight: rw[k],
                reps: rr[k].$1,
                left: math.max(0, (10 - lastSets[math.min(k, lastSets.length - 1)].effectiveRpe).round()),
                rir: efforts[k],
              ),
          ],
          red: red,
          // The first set of the exercise is the heavy one; the sets of a later slot (a back-off set) are not.
          keepFirst: !red && input.earlierToday == 0,
          grid: grid,
          model: input.model,
          bodyweight: bw,
          // Drops belong on machines, cables and dumbbells: not on a heavy barbell lift, and not where failure is off limits.
          drops: input.failureAllowed && !(input.compound && input.equipment == EquipmentKind.barbell),
          minLoad: _minLoad(input),
          beat: !input.redStreak,
        );
      }
      if (plan != null) {
        weights = [for (final s in plan.sets) s.weight];
        reps = [for (final s in plan.sets) (s.reps, s.reps)];
        adjustment = 'Lighter';
        final first = (plan.sets.first.weight - rw.first).abs() < 0.01 && plan.sets.first.reps == rr.first.$1;
        final how = plan.isSplit
            ? '${first ? 'the last set' : 'each set'} ends early and goes on after ${LighterDay.pause} seconds'
            : plan.hasDrops
                ? '${first ? 'the last set' : 'each set'} ends early and a drop set finishes the work'
                : first
                    ? 'first set as last time, then lighter with more reps'
                    : 'lighter weight, more reps';
        final more = ((plan.work / plan.before - 1) * 100).round();
        final bare = bw <= 0 && rw.any((w) => w <= 0);
        final unit = bare ? 'reps' : 'kg';
        final reason = '${band.label} day: $how';
        lighterDay = LighterDayInfo(before: plan.before, work: plan.work, reason: reason, bodyweight: bw, inReps: bare);
        decreaseWhy = reason;
        why.add('Readiness: $cause → $how (${[
          for (final s in plan.sets)
            '${formatKg(s.weight)} × ${s.reps}${s.drop == null ? '' : s.pause != null ? ' + ${s.drop!.reps} after a pause' : ' + drop ${formatKg(s.drop!.weight)} × ${s.drop!.reps}'}',
        ].join(', ')}): ${plan.work.round()} $unit in all, ${more > 0 ? '$more % more than' : more == 0 ? 'the same as' : '${-more} % less than'} last time (${plan.before.round()} $unit).');
        why.add('Option: feeling strong? Last time was ${[for (var k = 0; k < n; k++) '${formatKg(rw[k])} × ${rr[k].$1}'].join(', ')}. Doing that again is never ego lifting.');
        if (input.redStreak) why.add('Readiness: Red for days in a row, so this only keeps you moving. A deload week would help more.');
      } else {
      if (due) why.add('Readiness: lighter $inARow times in a row, so last time\'s weights are due today.');
      adjustment = 'Repeat';
      repeat = band == ReadinessBand.green ? 'recovery' : 'readiness';
      why.add('${band == ReadinessBand.green ? 'Recovery' : 'Readiness'}: $cause → repeat last session, each set as you did it '
          '(${[for (var k = 0; k < n; k++) '${formatKg(weights[k])} × ${reps[k].$1}'].join(', ')}), all $sets sets.');
      if (band == ReadinessBand.red) {
        redOption = 'Red day: you can also stop 1 rep before failure today, same weight.';
        why.add('Readiness: $redOption');
      }
      }
    } else {
      why.add('${band == ReadinessBand.green ? 'Recovery' : 'Readiness'}: $cause → no extra change.');
      if (band == ReadinessBand.red) {
        redOption = 'Red day: you can also stop 1 rep before failure today, same weight.';
        why.add('Readiness: $redOption');
      }
    }

    // A deload week you accepted: lighter, stopping short of failure, and not a base for progression.
    var techniqueDay = false;
    if (input.deload && lastSets.isNotEmpty && kind != SuggestionKind.egoFreeze) {
      final dw = <double>[], dr = <(int, int)>[];
      for (var k = 0; k < n; k++) {
        final src = lastSets[math.min(k, lastSets.length - 1)];
        final w = grid.snap((src.weight + bw) * deloadFactor - bw);
        dw.add(math.max(w, _minLoad(input)));
        final est = repsAt(src.e1rm(bodyweight: bw), dw.last + bw, deloadRir);
        dr.add((math.min(est, math.max(range.max, src.reps)), math.min(est, math.max(range.max, src.reps))));
      }
      weights = dw;
      reps = dr;
      kind = SuggestionKind.plateauDeload;
      techniqueDay = true;
      fastTrack = false;
      stepAdvice = null;
      adjustment = 'Deload';
      decreaseWhy = 'deload week you accepted: about ${(deloadFactor * 100).toStringAsFixed(1).replaceFirst('.0', '')} % of last weight, $deloadRir reps before failure';
      why.add('Rule: deload week (you accepted it) → about ${(deloadFactor * 100).toStringAsFixed(1).replaceFirst('.0', '')} % of last session, '
          'stop $deloadRir–${deloadRir + 1} reps before failure. These sessions are not a base for progression.');
    }

    // Nutrition: modest, transparent, never a reason to add or cut load.
    if (!energy.hasNutrition && energy.trend == null) {
      why.add('Nutrition: no nutrition or bodyweight trend data in ${PlatformWords.health}, so it isn\'t used.');
    } else {
      if (energy.deficit) {
        why.add('Nutrition: deficit (${energy.deficitReason}): stalls are expected, so missing reps holds the weight and nothing is lowered.');
      } else if (energy.trend != null) {
        why.add('Nutrition: bodyweight ${energy.trend!.label}${energy.hasNutrition ? '' : ' (no food logged in Health)'} → no effect.');
      }
      if (energy.lowProtein) {
        why.add('Nutrition: protein ${energy.proteinPerKg!.toStringAsFixed(1)} g/kg over the last 7 days is under ${EnergyConfig.lowProteinPerKg} g/kg; loads unchanged.');
      }
    }

    // Only weights that exist.
    final exactFirst = math.max(weights.first, _minLoad(input));
    final snapped = <double>[];
    for (final w in weights) {
      final e = math.max(w, _minLoad(input));
      var s = grid.contains(e) ? grid.snap(e) : grid.snapDown(e);
      if (s < _minLoad(input)) s = grid.snapUp(_minLoad(input));
      snapped.add(s);
    }
    weights = snapped;
    final weight = weights.first;
    final exact = exactFirst;
    why.add(grid.contains(exact)
        ? 'Weight: ${_loadText(weight)} exists in your gym.'
        : 'Weight: ${formatKg(exact)} kg isn\'t available → ${_loadText(weight)} (the next lighter one you have).');

    // The visible reason whenever the target is below last time's weight *for this slot*. Nothing else may lower it.
    // A slot with no sets at its rep range yet (a back-off set after top sets) has no "last time" to be below.
    String? downNote;
    // A later set is judged against what that set did last time (a lighter later set you chose is not a regression to undo).
    bool down(int k) => weights[k] < (k == 0 || lastSets.isEmpty ? lastTop : math.min(lastTop, lastSets[math.min(k, lastSets.length - 1)].weight)) - 0.01;
    if (logs.isNotEmpty && input.rangeMatched && List.generate(n, down).any((d) => d)) {
      if (decreaseWhy == null && grid.maxLoad != null && lastTop > grid.maxLoad! + 0.01) decreaseWhy = 'your max load for this exercise is ${formatKg(grid.maxLoad!)} kg';
      if (decreaseWhy == null && !grid.contains(exact) && exact >= lastTop - 0.01) decreaseWhy = 'that weight isn\'t available in your gym';
      assert(decreaseWhy != null,
          'Unexplained decrease: ${_loadText(lastTop)} → ${weights.map(_loadText).join(', ')} (${kind.name}). Every decrease needs a stated rule.');
      downNote = '↓ from ${_loadText(lastTop)}: ${decreaseWhy ?? 'see the explanation'}';
    }

    // Holding before a big jump: one suggested drop set after the slot's last working set, about 20 % lighter on an easy change, to
    // failure, "aim N+" from last time's drop (or the e1RM the first time). Never on a Repeat, deload or ego freeze, and never on a lift
    // that is not taken to failure (rest and repeat instead).
    final drops = List<DropTarget?>.filled(n, null);
    String? dropNote;
    if (jumpReady != null && repeat == null && plan == null && !techniqueDay && kind != SuggestionKind.egoFreeze) {
      if (!input.failureAllowed) {
        dropNote = restAndRepeatNote;
        why.add('Drop set: none here: $restAndRepeatNote');
      } else {
        final k = n - 1;
        final top = weights[k];
        final dw = holdDropWeight(weight: top, grid: grid, model: input.model, loaded: lastLoad, bodyweight: bw);
        if (dw != null) {
          final prev = lastDrop;
          final aimDrop = prev != null && (prev.weight - dw).abs() < 0.01
              ? prev.reps
              : dropAim(weight: top + bw, reps: reps[k].$1, dropWeight: dw + bw);
          drops[k] = DropTarget(weight: dw, reps: aimDrop, why: 'Big jump → hold, one drop set until the jump is earned');
          why.add('Drop set: after set ${k + 1}, ${_loadText(dw)} × $aimDrop+ (${((1 - (dw + bw) / (top + bw)) * 100).round()} % lighter, '
              'an easy change; to failure, no rest; ${prev != null && (prev.weight - dw).abs() < 0.01 ? 'match or beat last time' : 'aim from the e1RM'}).');
        }
      }
    }

    if (plan != null) {
      for (var k = 0; k < n; k++) {
        final d = plan.sets[k].drop;
        if (d == null) continue;
        drops[k] = DropTarget(
          weight: d.weight,
          reps: d.reps,
          rir: LighterDay.redLeft,
          pause: plan.sets[k].pause,
          why: plan.sets[k].pause != null ? 'The rest of the set, after a short pause' : 'The next lighter weight is a big step, so a drop finishes the work',
        );
      }
    }
    // A set that differs from last time's.
    bool changed(int k) => plan != null &&
        (plan.sets[k].drop != null ||
            plan.sets[k].reps != lastSets[math.min(k, lastSets.length - 1)].reps ||
            (plan.sets[k].weight - lastSets[math.min(k, lastSets.length - 1)].weight).abs() > 0.01);
    final targets = [
      for (var k = 0; k < n; k++)
        SetTarget(
          weight: weights[k],
          reps: reps[k].$1,
          repsHi: reps[k].$2,
          rir: input.deload ? deloadRir : changed(k) ? plan!.sets[k].left.clamp(1, 3) : efforts[k],
          full: changed(k) ? (weight: lastSets[math.min(k, lastSets.length - 1)].weight, reps: lastSets[math.min(k, lastSets.length - 1)].reps, rir: efforts[k]) : null,
          note: notes[k],
          weightNote: weightNotes[k],
          band: single ? range : null,
          drop: drops[k],
        ),
    ];
    return Suggestion(
      kind: kind,
      weight: weight,
      reps: reps.first.$1,
      sets: sets,
      rir: targets.first.rir,
      band: band,
      lighterDay: lighterDay,
      headline: _headline(targets, adjustment, input.equipment, single ? slot : null),
      why: why,
      techniqueDay: techniqueDay,
      formResetHint: resetHint,
      maxReached: grid.atMax(weight),
      downNote: downNote,
      lighterOption: lighter,
      setTargets: targets,
      repBand: single ? range : null,
      fastTrack: fastTrack,
      stepAdvice: stepAdvice,
      redOption: redOption,
      reanchored: reanchored,
      repeat: repeat,
      recoveryInfo: recoveryInfo,
      dropNote: dropNote,
      jumpReady: jumpReady,
    );
  }

  /// Progress toward the big jump [lastTop] → [next]: set 1's reps in [last] plus the credit of its drop, against the reps needed.
  static (JumpReadiness, LoggedSet?) _readiness(ExerciseSessionLog last, LoggedSet s1, double lastTop, double next, RepRange range, int rir0, double bw) {
    final need = requiredReps(current: lastTop + bw, next: next + bw, targetMin: range.min, rir: rir0);
    final credit = creditDrop(last, lastTop, bodyweight: bw);
    final effective = s1.reps + (credit == null ? 0.0 : dropCredit * credit.reps);
    final capReps = range.max + extendCap;
    final bestDrop = dropAim(weight: lastTop + bw, reps: capReps, dropWeight: (lastTop + bw) * (1 - holdDropPct));
    final unreachable = need > capReps + dropCredit * bestDrop + 1e-9;
    return (JumpReadiness(next: next, effective: effective, required: need, unreachable: unreachable), credit);
  }

  static int _rirOf(SuggestionInput input, int k) {
    final e = input.efforts;
    if (e == null || e.isEmpty) return input.targetRir;
    return e[math.min(k, e.length - 1)];
  }

  /// The reps of [s] at [rir] reps in reserve: a set taken harder than that counts for the reps the lighter effort would have given.
  static int _reps(LoggedSet s, int rir) => s.reps - math.max(0, rir - (10 - s.effectiveRpe).round());


  /// Sessions in a row, ending with the last, whose set 1 fell below [range] at the last session's set-1 weight.
  static int _belowRangeStreak(List<ExerciseSessionLog> logs, RepRange range) {
    final w = logs.last.workingSets.first.weight;
    var n = 0;
    for (var i = logs.length - 1; i >= 0; i--) {
      final l = logs[i];
      final first = l.workingSets.first;
      if ((first.weight - w).abs() > 0.01 || first.reps >= range.min) break;
      n++;
    }
    return n;
  }

  Suggestion _calibration(SuggestionInput input, WeightGrid grid) {
    // Assisted machines start with about half of bodyweight as assistance.
    final raw = input.assisted ? -input.bodyweight * 0.5 : startingWeight(input.equipment, input.increment);
    final start = input.assisted ? grid.snapDown(raw) : grid.snapUp(raw);
    final r = input.readiness;
    final sets = input.targetSets;
    final why = <String>[
      'Base: no history for this exercise → calibration session.',
      'Rule: start at ${_loadText(start)} and add weight each set while form stays clean. '
          'Stop every set at RPE ${formatRpe(calibrationStopRpe)} (2 reps left). Your best working set today seeds future suggestions.',
    ];
    if (r.band == ReadinessBand.red) {
      why.add('Readiness: Red (${r.adjustedScore}) → ramp up conservatively; all $sets sets.');
    }
    why.add('Weight: ${_loadText(start)} is the lightest you have for it.');
    final loadText = _loadText(start);
    return Suggestion(
      kind: SuggestionKind.calibration,
      weight: start,
      reps: input.range.min,
      sets: sets,
      rir: 2,
      rampUp: true,
      band: r.band,
      headline: 'Calibration: start at $loadText and ramp up, $sets sets, stop each set at RPE 8',
      why: why,
      setTargets: [for (var k = 0; k < sets; k++) SetTarget(weight: start, reps: input.range.min, repsHi: input.range.min, rir: 2)],
    );
  }

  /// "Today: …", or "Repeat: …" / "Deload: …" when readiness, recovery or a deload week adjusted the target.
  static String _headline(List<SetTarget> t, String adjustment, EquipmentKind eq, RepRange? single) {
    String load(double w) => (w == 0 && eq == EquipmentKind.bodyweight) ? 'Bodyweight' : (w < 0 ? '${formatKg(-w)} kg assistance' : '${formatKg(w)} kg');
    final first = t.first;
    final sets = t.length;
    String reps(SetTarget x) => single != null && adjustment.isEmpty ? '${x.reps} (${bandOf(single).min}–${bandOf(single).max})' : '${x.reps}';
    final sameWeight = t.every((x) => (x.weight - first.weight).abs() < 0.01);
    String core;
    if (sameWeight) {
      core = '${load(first.weight)} × ${reps(first)}, $sets ${sets == 1 ? 'set' : 'sets'}, stop at ${first.rir} reps in reserve';
    } else {
      // Per-set weights: the weight of each run of sets, with the reps of its first set.
      final parts = <String>[];
      double? prev;
      for (final x in t) {
        if (prev == null || (x.weight - prev).abs() >= 0.01) parts.add('${load(x.weight)} × ${reps(x)}');
        prev = x.weight;
      }
      core = '${parts.join(', then ')}, $sets sets, stop at ${first.rir} reps in reserve';
    }
    return '${adjustment.isEmpty ? 'Today' : adjustment}: $core';
  }

  /// When no gym grid is given: every multiple of the increment (and every logged weight).
  static WeightGrid _plainGrid(SuggestionInput input) {
    final inc = input.increment <= 0 ? 2.5 : input.increment;
    final lo = input.assisted ? -(input.bodyweight <= 0 ? 150 : input.bodyweight) : 0.0;
    return WeightGrid([
      for (var w = lo; w <= 400; w += inc) (w * 1000).roundToDouble() / 1000,
      for (final l in input.history) for (final s in l.sets) snapNoise(s.weight),
    ]);
  }

  /// [lastTop] reduced by [fraction] on the effective load, on the next available lighter weight
  /// (always at least one step lighter).
  static double _reduced(SuggestionInput input, WeightGrid grid, double lastTop, double fraction) {
    final bw = input.bodyweight;
    var w = grid.snapDown((lastTop + bw) * (1 - fraction) - bw);
    if (w >= lastTop - 0.01) w = grid.previous(lastTop) ?? lastTop;
    return math.max(w, _minLoad(input));
  }

  /// Plain lifts can't go below 0 kg; assisted lifts can add assistance down to full bodyweight.
  static double _minLoad(SuggestionInput input) => input.assisted ? -input.bodyweight : 0;

  static String _loadText(double w) => w == 0 ? 'bodyweight' : (w < 0 ? '${formatKg(-w)} kg assistance' : '${formatKg(w)} kg');

  static String _d(DateTime d) => '${d.day}/${d.month}';

  static LoggedSet _bestSet(ExerciseSessionLog log, double bodyweight) {
    LoggedSet best = log.workingSets.first;
    for (final s in log.workingSets) {
      if (s.e1rm(bodyweight: bodyweight) > best.e1rm(bodyweight: bodyweight)) best = s;
    }
    return best;
  }

  static String _describe(String label, ExerciseSessionLog log) {
    final w = log.workingSets;
    final weights = w.map((s) => s.weight).toSet();
    final reps = w.map((s) => s.reps).join(', ');
    final rpes = w.map((s) => s.rpe == null ? (s.slotRir != null ? '${formatRpe(s.effectiveRpe)}*' : '–') : formatRpe(s.rpe!)).join(', ');
    final load = weights.length == 1
        ? '${formatKg(weights.first)} kg × $reps'
        : w.map((s) => '${formatKg(s.weight)}×${s.reps}').join(', ');
    final d = log.date;
    return '$label (${d.day}/${d.month}): $load @ RPE $rpes.';
  }
}

DateTime dateOnlyOf(DateTime d) => DateTime(d.year, d.month, d.day);
