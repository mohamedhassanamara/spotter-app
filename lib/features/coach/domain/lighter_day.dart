import 'dart:math' as math;

import '../../../core/domain/gym.dart';
import '../../../core/domain/plates.dart';

/// Yellow and Red days: less weight, never less work. Every number here is a default that can be tuned.
///
/// - **Yellow**: the first set as last time, the rest a little lighter with more reps.
/// - **Red**: every set lighter, with more reps and further from failure.
/// - Where the next lighter weight is too big a step, the weight stays, the set ends earlier and a drop set finishes the work.
///   With no lighter weight at all (a pull-up), the set is split by a short pause.
///
/// The work of a day is weight × reps over its sets (bodyweight included); the plan asks for a little more than last time.
abstract final class LighterDay {
  /// How much lighter: aimed at, and allowed.
  static const double yellowCut = 0.065, yellowMinCut = 0.02;
  static const double redCut = 0.10, redMinCut = 0.05;

  /// The next lighter weight is too big a step beyond this: a drop set instead.
  static const double maxCut = 0.12;

  /// Where no drop set is possible, the biggest step down.
  static const double farCut = 0.20;

  /// The work asked for, compared with last time.
  static const double beat = 1.03;

  /// Reps left at the end of a lighter set, at least; never fewer than the set is prescribed.
  static const int yellowLeft = 1, redLeft = 2;

  /// The reps left are an estimate: this close to a whole rep counts as it.
  static const double slack = 0.25;

  /// Reps left before the drop (or the pause), and the lightest drop compared with the weight above it.
  static const int yellowLeftBeforeDrop = 2, redLeftBeforeDrop = 3;
  static const double dropCut = 0.25, maxDropCut = 0.40;
  static const int leastReps = 3;

  /// Seconds between the two halves of a split set, and the reps that come back in them.
  static const int pause = 20;
  static const int pauseBack = 2;

  /// After this many lighter sessions in a row, a Yellow day goes back to last time's weights.
  static const int inARow = 2;
}

/// A set as it was last time; [left] = the reps that were left at the end of it.
class FullSet {
  const FullSet({required this.weight, required this.reps, required this.left, required this.rir});
  final double weight;
  final int reps;
  final int left;

  /// Reps in reserve prescribed for it.
  final int rir;
}

class LighterSet {
  const LighterSet({required this.weight, required this.reps, required this.left, this.drop, this.pause});
  final double weight;
  final int reps;

  /// Reps left at the end, as far as last time can tell.
  final int left;

  /// What follows right after it: a lighter drop, or the same weight after [pause] seconds.
  final ({double weight, int reps})? drop;
  final int? pause;
}

class LighterPlan {
  const LighterPlan({required this.sets, required this.before, required this.work});
  final List<LighterSet> sets;

  /// The work of last time and of this plan, in kg.
  final double before, work;

  int get percent => ((work / before - 1) * 100).round();
  bool get hasDrops => sets.any((s) => s.drop != null && s.pause == null);
  bool get isSplit => sets.any((s) => s.pause != null);
}

/// Today's sets for a Yellow ([red] false) or Red day, from what was done last time ([full]); null when nothing lighter makes sense and
/// last time should simply be repeated.
///
/// [keepFirst]: the first set stays as it was. [drops]: this lift may end in a drop set. [beat] false = lighter without asking for more.
LighterPlan? lighterPlan({
  required List<FullSet> full,
  required bool red,
  required bool keepFirst,
  required WeightGrid grid,
  LoadModel? model,
  double bodyweight = 0,
  bool drops = true,
  double minLoad = 0,
  bool beat = true,
}) {
  final first = keepFirst ? 1 : 0;
  if (full.length <= first) return null;
  // Unknown bodyweight: the reps alone are the work.
  final bare = full.any((s) => s.weight + bodyweight <= 0);
  double eff(double w) => bare ? 1 : w + bodyweight;
  double fresh(FullSet s, double w) => 30 * (eff(s.weight) * (1 + (s.reps + s.left) / 30) / eff(w) - 1);
  final before = full.fold(0.0, (a, s) => a + eff(s.weight) * s.reps);
  if (before <= 0) return null;
  final goal = before * (beat ? LighterDay.beat : 1 - LighterDay.maxCut) - 1e-6;
  final kept = [for (final s in full.take(first)) LighterSet(weight: s.weight, reps: s.reps, left: s.left)];

  // ---- lighter weight, more reps ----
  final aim = red ? LighterDay.redCut : LighterDay.yellowCut, least = red ? LighterDay.redMinCut : LighterDay.yellowMinCut;
  final rest = full.sublist(first);

  /// The lighter weights for a set, best first.
  List<double> lighter(double w, double most) {
    if (bare) return const [];
    final now = model?.move(null, w)?.to;
    double cut(double v) => (w - v) / eff(w);
    final c = [for (final v in grid.values) if (v + bodyweight > 0 && v >= minLoad - 0.01 && cut(v) >= least - 1e-9 && cut(v) <= most + 1e-9) v]
      ..sort((a, b) => (cut(a) - aim).abs().compareTo((cut(b) - aim).abs()));
    // Between sets an easy change wins (only taking plates off); on a Red day all sets have the new weight from the start.
    if (red || model == null) return c;
    return [...c.where((v) => model.easy(now, v)), ...c.where((v) => !model.easy(now, v))];
  }

  LighterPlan? straight(double most) {
    final options = [for (final s in rest) lighter(s.weight, most)];
    if (options.any((o) => o.isEmpty)) return null;
    final tries = options.map((o) => o.length).reduce(math.max);

    LighterPlan? attempt(int k, int leave, double target) {
      final w = [for (final o in options) o[math.min(k, o.length - 1)]], reps = [for (final s in rest) s.reps];
      double left(int i) => fresh(rest[i], w[i]) - reps[i];
      double work() {
        var sum = [for (final s in full.take(first)) eff(s.weight) * s.reps].fold(0.0, (a, b) => a + b);
        for (var i = 0; i < rest.length; i++) {
          sum += eff(w[i]) * reps[i];
        }
        return sum;
      }

      // One more rep at a time, where most is left.
      while (work() < target) {
        final open = [for (var i = 0; i < rest.length; i++) if (left(i) - 1 >= math.max(leave, rest[i].rir) - LighterDay.slack) i]..sort((a, b) {
            final c = left(b).floor().compareTo(left(a).floor());
            return c != 0 ? c : a.compareTo(b);
          });
        if (open.isEmpty) return null;
        reps[open.first]++;
      }
      return LighterPlan(
        before: before,
        work: work(),
        sets: [...kept, for (var i = 0; i < rest.length; i++) LighterSet(weight: w[i], reps: reps[i], left: math.max(0, (left(i) + LighterDay.slack).floor()))],
      );
    }

    // The asked reps in reserve first; on a Red day one rep left is still easier than last time. Beating last time first, else matching it.
    for (final target in [goal, if (beat) before - 1e-6]) {
      for (final leave in [if (red) LighterDay.redLeft, LighterDay.yellowLeft]) {
        for (var k = 0; k < tries; k++) {
          final p = attempt(k, leave, target);
          if (p != null) return p;
        }
      }
    }
    return null;
  }

  final plan = straight(LighterDay.maxCut);
  if (plan != null) return plan;
  return _chain(full, kept: kept, red: red, grid: grid, model: model, bodyweight: bodyweight, drops: drops, minLoad: minLoad, beat: beat, bare: bare, before: before, goal: goal) ??
      // No drop set on this lift, or not enough room for one: a bigger step down is still easier than last time.
      straight(LighterDay.farCut);
}

/// The same weight, an earlier end, and a drop (or a pause): on the last set of a Yellow day, on every set of a Red one.
LighterPlan? _chain(
  List<FullSet> full, {
  required List<LighterSet> kept,
  required bool red,
  required WeightGrid grid,
  required LoadModel? model,
  required double bodyweight,
  required bool drops,
  required double minLoad,
  required bool beat,
  required bool bare,
  required double before,
  required double goal,
}) {
  double eff(double w) => bare ? 1 : w + bodyweight;
  double fresh(FullSet s, double w) => 30 * (eff(s.weight) * (1 + (s.reps + s.left) / 30) / eff(w) - 1);
  final from = red || kept.isEmpty ? 0 : full.length - 1;
  final leave = red ? LighterDay.redLeftBeforeDrop : LighterDay.yellowLeftBeforeDrop;
  final split = bare || grid.previous(full.last.weight) == null || grid.previous(full.last.weight)! < minLoad - 0.01;
  if (!split && !drops) return null;
  final sets = <LighterSet>[], room = <int>[];
  for (var i = 0; i < full.length; i++) {
    final s = full[i];
    if (i < from) {
      sets.add(LighterSet(weight: s.weight, reps: s.reps, left: s.left));
      room.add(0);
      continue;
    }
    final int main = math.min<int>(s.reps, s.reps + s.left - math.max(leave, s.rir));
    if (main < LighterDay.leastReps) return null;
    final dw = split ? s.weight : _drop(s.weight, grid, model, bodyweight, minLoad);
    if (dw == null) {
      // Nothing to drop to: it ends early, and the other sets make up for it.
      sets.add(LighterSet(weight: s.weight, reps: main, left: s.reps + s.left - main));
      room.add(0);
      continue;
    }
    final int after = split ? s.reps + s.left - main + LighterDay.pauseBack : (fresh(s, dw) + LighterDay.slack).floor() - main - 1;
    sets.add(LighterSet(weight: s.weight, reps: main, left: s.reps + s.left - main, drop: (weight: dw, reps: 0), pause: split ? LighterDay.pause : null));
    room.add(math.min<int>(after, main + 2));
  }
  final extra = List.filled(full.length, 0);
  double work() {
    var sum = 0.0;
    for (var i = 0; i < sets.length; i++) {
      sum += eff(sets[i].weight) * sets[i].reps + (sets[i].drop == null ? 0 : eff(sets[i].drop!.weight) * extra[i]);
    }
    return sum;
  }

  // A drop is worth setting up from three reps on (a split set from two).
  final leastDrop = split ? 2 : LighterDay.leastReps;
  for (var i = from; i < full.length; i++) {
    if (sets[i].drop == null) continue;
    if (room[i] < leastDrop) return null;
    extra[i] = leastDrop;
  }
  while (work() < goal) {
    final open = [for (var i = from; i < full.length; i++) if (extra[i] < room[i]) i]..sort((a, b) => extra[a] != extra[b] ? extra[a].compareTo(extra[b]) : a.compareTo(b));
    if (open.isEmpty) break;
    extra[open.first]++;
  }
  if (sets.every((s) => s.drop == null) || (work() < before - 1e-6 && beat)) return null;
  return LighterPlan(
    before: before,
    work: work(),
    sets: [
      for (var i = 0; i < sets.length; i++)
        sets[i].drop == null
            ? sets[i]
            : LighterSet(weight: sets[i].weight, reps: sets[i].reps, left: sets[i].left, drop: (weight: sets[i].drop!.weight, reps: extra[i]), pause: sets[i].pause),
    ],
  );
}

double? _drop(double w, WeightGrid grid, LoadModel? model, double bodyweight, double minLoad) {
  final top = w + bodyweight;
  final now = model?.move(null, w)?.to;
  final c = [
    for (final v in grid.values)
      if (v < w - 0.01 && v + bodyweight > 0 && v >= minLoad - 0.01 && (w - v) / top <= LighterDay.maxDropCut + 1e-9) v,
  ]..sort((a, b) => ((w - a) / top - LighterDay.dropCut).abs().compareTo(((w - b) / top - LighterDay.dropCut).abs()));
  if (c.isEmpty) return null;
  return c.where((v) => model == null || model.easy(now, v)).firstOrNull ?? c.first;
}
