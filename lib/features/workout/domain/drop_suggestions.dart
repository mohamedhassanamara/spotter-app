import 'dart:math' as math;

import '../../../core/domain/gym.dart';
import '../../../core/domain/plates.dart';

/// Suggested drop sets (logger v3): the engine plans one after each working set on the first sessions at a weight reached by a
/// big jump (the drop "fills the volume" the jump costs), and the logger adds one right after a working set that missed the bottom
/// of its range. A suggested drop is a normal drop row (setType `drop`) carrying this technique id: dimmed and labeled
/// "Suggested drop" until it is ticked, removable with the usual swipe, and pruned at Finish when ignored (no discipline, ego or XP
/// effect). Like every drop set it counts for volume only, never for e1RM, ranks or PRs.
const String suggestedDropTechnique = 'suggested_drop';

/// Reason shown on the "target changed" marker of a drop added after a missed set.
const String missedRangeDropReason = 'missed the range: drop set to finish the job';

/// The missed-minimum drop is this much lighter (the low end is preferred when it is an easy change).
const double missedDropMinPct = 0.20;
const double missedDropMaxPct = 0.25;

/// Exercises where the program forbids attempting failure (RIR 0 = no reps left, but do not attempt and fail the rep):
/// the Hack Squat (and its machine stand-ins, the pendulum squat) and the Smith Machine Bench Press. A drop set is taken to
/// failure, so these never get one; they show [restAndRepeatNote] instead.
final RegExp _noFailureNames = RegExp(r'hack squat|pendulum squat|smith (machine )?bench press', caseSensitive: false);

bool failureAllowed({required String exerciseName, bool slotAllowsFailure = true}) =>
    slotAllowsFailure && !_noFailureNames.hasMatch(exerciseName);

const String restAndRepeatNote =
    'No drop set on this lift (safety: never taken to failure). Rest 2–3 min and repeat the weight instead if you want the volume.';

/// The reps to aim for on a drop taken right after a set of [reps] at [weight] (effective load, to failure), at [dropWeight]:
/// what the set's e1RM leaves at the lighter weight once those reps are spent, at least 2. E.g. 50 × 3 → e1RM 55 → 11 fresh at 40,
/// minus the 3 already done → "aim 8+".
int dropAim({required double weight, required int reps, required double dropWeight, int rir = 0}) {
  if (weight <= 0 || dropWeight <= 0) return 2;
  final e1rm = weight * (1 + (reps + rir) / 30);
  final fresh = ((e1rm / dropWeight) - 1) * 30;
  return math.max(2, (fresh + 1e-6).floor() - reps);
}

/// The drop weight closest to [target] (never above [ceiling], always below [from]) whose change from [from] is easy: only
/// removing plates (≤ 2 per side), or a pin / dumbbell change. Falls back to [target] snapped down when nothing nearby is easy.
double easyDropWeight({required double from, required double target, double? ceiling, required WeightGrid grid, LoadModel? model}) {
  final top = math.min(ceiling ?? from, from);
  final current = model?.move(null, from)?.to;
  bool easy(double w) => model == null || model.easy(current, w);
  // Candidates: the target snapped down, then the weights around it, nearest first, staying below [from] and [top].
  final snapped = grid.snapDown(math.min(target, top));
  final cands = <double>{
    if (snapped < from - 0.01) snapped,
    for (final w in grid.values)
      if (w < from - 0.01 && w <= top + 0.01 && w > 0) w,
  }.toList()
    ..sort((a, b) => (a - target).abs().compareTo((b - target).abs()));
  for (final w in cands.take(6)) {
    if (easy(w)) return w;
  }
  return cands.isEmpty ? (grid.previous(from) ?? from) : cands.first;
}

/// How far outside the 20–25 % window an easy change may sit and still win over a harder one inside it (percentage points).
const double missedDropEasySlack = 0.07;

/// A drop to add after a working set that missed the bottom of its range: about 20–25 % lighter, snapped to an easy change, with
/// its rep aim. An easy change (only removing plates, ≤ 2 per side; any pin or dumbbell) inside the window wins; else the easy change
/// nearest the window if it is within [missedDropEasySlack]; else the weight nearest the window.
({double weight, int aim})? missedRangeDrop({
  required double weight,
  required int reps,
  required int rangeMin,
  required WeightGrid grid,
  LoadModel? model,
  double bodyweight = 0,
  Loadout? loaded,
}) {
  if (weight <= 0 || reps <= 0 || reps >= rangeMin) return null;
  // What is on the machine now ([loaded], as the logger built it up set by set), else the simplest loadout of [weight].
  final spec = model?.plate;
  final fits = loaded != null && spec != null && (loaded.weight * (spec.twoSided ? 2 : 1) - spec.platesWeight(weight)).abs() < 0.01;
  final current = fits ? loaded : model?.move(null, weight)?.to;
  // Distance of a weight's cut from the window, in fractions of [weight] (0 inside it).
  double off(double w) {
    final pct = 1 - w / weight;
    final d = pct < missedDropMinPct ? missedDropMinPct - pct : (pct > missedDropMaxPct ? pct - missedDropMaxPct : 0.0);
    return d < 1e-9 ? 0 : d;
  }

  final cands = [for (final w in grid.values) if (w > 0 && w < weight - 0.01) w]
    ..sort((a, b) {
      final c = off(a).compareTo(off(b));
      return c != 0 ? c : b.compareTo(a); // same distance: the lighter cut (nearer 20 %) first
    });
  if (cands.isEmpty) return null;
  bool easy(double w) => model == null || model.easy(current, w);
  final pick = cands.firstWhere((w) => easy(w) && off(w) <= missedDropEasySlack + 1e-9, orElse: () => cands.first);
  return (weight: pick, aim: dropAim(weight: weight + bodyweight, reps: reps, dropWeight: pick + bodyweight));
}

/// The hold-phase drop (big jump, see SuggestionEngine): about 20 % lighter than [weight], always inside the 70–85 % window that earns
/// readiness credit (effective loads, so bodyweight counts), on an easy change from what is loaded ([loaded], else the simplest
/// loadout): only removing plates, or a pin / dumbbell change. Nearest 20 % among the easy ones; else nearest 20 %. Null when no
/// weight exists in the window.
double? holdDropWeight({required double weight, required WeightGrid grid, LoadModel? model, Loadout? loaded, double bodyweight = 0}) {
  final top = weight + bodyweight;
  if (top <= 0) return null;
  const pct = 0.20, lo = 0.70, hi = 0.85;
  final spec = model?.plate;
  final fits = loaded != null && spec != null && (loaded.weight * (spec.twoSided ? 2 : 1) - spec.platesWeight(weight)).abs() < 0.01;
  final current = fits ? loaded : model?.move(null, weight)?.to;
  double ratio(double w) => (w + bodyweight) / top;
  final cands = [
    for (final w in grid.values)
      if (w > 0 && w < weight - 0.01 && ratio(w) >= lo - 1e-9 && ratio(w) <= hi + 1e-9) w,
  ]..sort((a, b) => ((1 - ratio(a)) - pct).abs().compareTo(((1 - ratio(b)) - pct).abs()));
  if (cands.isEmpty) return null;
  bool easy(double w) => model == null || model.easy(current, w);
  return cands.firstWhere(easy, orElse: () => cands.first);
}
