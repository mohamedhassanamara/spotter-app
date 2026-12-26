import 'units.dart';
import 'dart:math' as math;


/// The plates the gym has and how many of each (gym-wide). Editable in Settings → My gym equipment.
///
/// The default lists 20, 15, 10, 5, 2.5 and 1.25 kg, but with **no** 1.25 kg plates: this gym's smallest plate is 2.5 kg (see
/// `GymRepository.ensureSmallestPlate`), so the grid stays as it always was until fractional plates are added.
class PlateInventory {
  PlateInventory(this.counts);

  /// Plate weight (kg) → how many of that plate the gym has in total.
  final Map<double, int> counts;

  static final PlateInventory defaults = PlateInventory({20: 10, 15: 8, 10: 8, 5: 8, 2.5: 6, 1.25: 0});

  /// The plates that exist (count > 0), heaviest first.
  List<double> get plates => [for (final e in counts.entries) if (e.value > 0) e.key]..sort((a, b) => b.compareTo(a));

  double get smallest => plates.isEmpty ? 2.5 : plates.last;

  /// The heaviest load per side (or on the horn) these plates can make.
  double loadable({required bool twoSided}) =>
      counts.entries.fold<double>(0, (t, e) => t + e.key * (twoSided ? e.value ~/ 2 : e.value));

  int countOf(double plate) => counts[plate] ?? 0;

  PlateInventory withCount(double plate, int n) => PlateInventory({...counts, plate: n});

  Map<String, Object> toJson() => {for (final e in counts.entries) _key(e.key): e.value};

  static String _key(double p) => p == p.roundToDouble() ? p.toStringAsFixed(0) : '$p';

  static PlateInventory fromJson(Map<String, dynamic> j) =>
      PlateInventory({for (final e in j.entries) double.parse(e.key): (e.value as num).toInt()});

  /// What older settings (a single "smallest plate") meant: the default plates from that size up.
  static PlateInventory fromSmallest(double smallest) => PlateInventory({
        for (final e in defaults.counts.entries)
          if (e.key >= smallest - 1e-9) e.key: e.value > 0 ? e.value : 4,
        if (smallest < 1.25 - 1e-9) smallest: 4,
      });

  @override
  bool operator ==(Object other) => other is PlateInventory && _mapEq(other.counts, counts);

  @override
  int get hashCode => Object.hashAll([for (final e in counts.entries) Object.hash(e.key, e.value)]);

  static bool _mapEq(Map<double, int> a, Map<double, int> b) => a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
}

/// How a plate-loaded exercise is loaded and what the number you log means.
class PlateSpec {
  const PlateSpec({required this.twoSided, this.base = 0, this.baseIncluded = false});

  /// Plates go on both sides (symmetric) or on one horn / sleeve.
  final bool twoSided;

  /// The bar, sled or carriage's own weight.
  final double base;

  /// Whether [base] is part of the logged number (a barbell: yes; the "How to log" convention for machines: plates only).
  final bool baseIncluded;

  /// The weight the plates make up for a logged [weight].
  double platesWeight(double weight) => baseIncluded ? weight - base : weight;

  Map<String, Object> toJson() => {'two': twoSided, 'base': base, 'incl': baseIncluded};

  static PlateSpec fromJson(Map<String, dynamic> j) => PlateSpec(
        twoSided: j['two'] as bool? ?? true,
        base: (j['base'] as num?)?.toDouble() ?? 0,
        baseIncluded: j['incl'] as bool? ?? false,
      );

  @override
  bool operator ==(Object other) => other is PlateSpec && other.twoSided == twoSided && other.base == base && other.baseIncluded == baseIncluded;

  @override
  int get hashCode => Object.hash(twoSided, base, baseIncluded);
}

/// The plates on one side (or on the horn): plate weight → count.
class Loadout {
  const Loadout(this.plates);
  final Map<double, int> plates;

  static const empty = Loadout({});

  double get weight => plates.entries.fold<double>(0, (t, e) => t + e.key * e.value);
  int get count => plates.values.fold<int>(0, (t, c) => t + c);
  bool get isEmpty => count == 0;

  /// Heaviest first, e.g. [20, 5, 5].
  List<double> get list => [for (final k in plates.keys.toList()..sort((a, b) => b.compareTo(a))) for (var i = 0; i < plates[k]!; i++) k];

  Loadout plus(Loadout o) {
    final m = {...plates};
    for (final e in o.plates.entries) {
      m[e.key] = (m[e.key] ?? 0) + e.value;
    }
    return Loadout(m);
  }

  /// Removes [o]; null when [o] is not contained.
  Loadout? minus(Loadout o) {
    final m = {...plates};
    for (final e in o.plates.entries) {
      final have = m[e.key] ?? 0;
      if (have < e.value) return null;
      m[e.key] = have - e.value;
    }
    return Loadout({for (final e in m.entries) if (e.value > 0) e.key: e.value});
  }

  bool contains(Loadout o) => minus(o) != null;

  /// "20 + 5 + 5"
  String get text => list.map(_f).join(' + ');

  @override
  bool operator ==(Object other) => other is Loadout && other.weight == weight && other.count == count && other.list.join() == list.join();

  @override
  int get hashCode => list.join().hashCode;

  static String _f(double p) => Units.lb ? formatKg(p) : (p == p.roundToDouble() ? p.toStringAsFixed(0) : '$p');
}

/// One move from the plates on the machine to the plates for the next set.
class PlateMove {
  const PlateMove({required this.easy, required this.to, required this.add, required this.remove, required this.twoSided, required this.fromEmpty});

  /// Only adding or only removing, at most [PlateMath.easyMaxPlates] plates per side.
  final bool easy;

  /// What is on the machine afterwards (per side).
  final Loadout to;
  final Loadout add;
  final Loadout remove;
  final bool twoSided;
  final bool fromEmpty;

  bool get none => add.isEmpty && remove.isEmpty;

  /// "Load 20 + 5 each side", "+5 each side", "remove 2.5 each side", "remove 10, add 15 + 5 each side".
  String get text {
    final side = twoSided ? ' each side' : '';
    if (fromEmpty) return 'Load ${to.text}$side';
    if (none) return 'Same plates';
    final parts = [
      if (remove.count > 0) 'remove ${remove.text}',
      if (add.count > 0) (remove.count > 0 ? 'add ${add.text}' : '+${add.text}'),
    ];
    return '${parts.join(', ')}$side';
  }
}

abstract final class PlateMath {
  /// An "easy" change adds (or removes) at most this many plates per side.
  static const int easyMaxPlates = 2;

  // Whole numbers to count with: hundredths of a kilo, or half pounds (so 2 × 45 + 45 is exactly 135).
  static int _units(double kg) => Units.lb ? (kg / Units.kgPerLb * 2).round() : (kg * 100).round();
  static double _kg(int units) => Units.lb ? units / 2 * Units.kgPerLb : units / 100;

  /// The fewest plates (heaviest first on ties) that make [target] kg with at most [limit] of each plate; null when impossible.
  static Loadout? decompose(double target, PlateInventory inv, {required bool twoSided, Loadout? onTop}) {
    final t = _units(target);
    if (t < 0) return null;
    if (t == 0) return Loadout.empty;
    final plates = inv.plates;
    final avail = {
      for (final p in plates) p: (twoSided ? inv.countOf(p) ~/ 2 : inv.countOf(p)) - (onTop?.plates[p] ?? 0),
    };
    Loadout? best;
    int bestCount = 1 << 30;
    void go(int i, int left, Map<double, int> used, int n) {
      if (n >= bestCount) return;
      if (left == 0) {
        best = Loadout(Map.of(used));
        bestCount = n;
        return;
      }
      if (i >= plates.length) return;
      final p = plates[i];
      final pu = _units(p);
      final most = math.min(avail[p]!, left ~/ pu);
      for (var c = most; c >= 0; c--) {
        if (c > 0) used[p] = c;
        go(i + 1, left - c * pu, used, n + c);
        used.remove(p);
      }
    }

    go(0, t, {}, 0);
    return best;
  }

  /// Every way of making [target] kg with the gym's plates, fewest plates first (at most [max]).
  static List<Loadout> decompositions(double target, PlateInventory inv, {required bool twoSided, int max = 12}) {
    final t = _units(target);
    final out = <Loadout>[];
    if (t <= 0) return out;
    final plates = inv.plates;
    void go(int i, int left, Map<double, int> used) {
      if (left == 0) {
        out.add(Loadout(Map.of(used)));
        return;
      }
      if (i >= plates.length) return;
      final p = plates[i];
      final pu = _units(p);
      final cap = twoSided ? inv.countOf(p) ~/ 2 : inv.countOf(p);
      final most = math.min(cap, left ~/ pu);
      for (var c = most; c >= 0; c--) {
        if (c > 0) used[p] = c;
        go(i + 1, left - c * pu, used);
        used.remove(p);
      }
    }

    go(0, t, {});
    out.sort((a, b) => a.count.compareTo(b.count));
    return out.take(max).toList();
  }

  /// The weight per side (or on the horn) that makes up a logged [weight].
  static double perSide(double weight, PlateSpec spec) {
    final w = spec.platesWeight(weight);
    return spec.twoSided ? w / 2 : w;
  }

  /// The logged weight for a per-side loadout.
  static double weightOf(Loadout l, PlateSpec spec) =>
      (spec.twoSided ? 2 : 1) * l.weight + (spec.baseIncluded ? spec.base : 0);

  /// The loadout for a logged [weight] from scratch (fewest plates); null when the plates can't make it.
  static Loadout? loadoutFor(double weight, PlateSpec spec, PlateInventory inv) {
    final side = perSide(weight, spec);
    if (side < -1e-9) return null;
    return decompose(side, inv, twoSided: spec.twoSided);
  }

  /// How to get from the plates on the machine ([current], null = empty) to [weight]:
  /// - heavier: add plates to what is on (easy with at most [easyMaxPlates] per side);
  /// - lighter: remove plates from what is on (easy with at most [easyMaxPlates] per side);
  /// - anything else (take some off and put others on, or more plates than that) is awkward and starts from the fewest plates.
  static PlateMove? move(Loadout? current, double weight, PlateSpec spec, PlateInventory inv) {
    final side = perSide(weight, spec);
    if (side < -1e-9) return null;
    final from = current ?? Loadout.empty;
    final fromEmpty = current == null || current.isEmpty;
    final delta = _units(side) - _units(from.weight);
    PlateMove mk(bool easy, Loadout to, Loadout add, Loadout rem) =>
        PlateMove(easy: easy, to: to, add: add, remove: rem, twoSided: spec.twoSided, fromEmpty: fromEmpty && rem.isEmpty);
    if (delta == 0) return mk(true, from, Loadout.empty, Loadout.empty);
    if (delta > 0) {
      final add = decompose(_kg(delta), inv, twoSided: spec.twoSided, onTop: from);
      if (add != null) return mk(add.count <= easyMaxPlates || fromEmpty, from.plus(add), add, Loadout.empty);
    } else {
      final remove = _subLoadout(from, -delta);
      if (remove != null) return mk(remove.count <= easyMaxPlates, from.minus(remove)!, Loadout.empty, remove);
    }
    // Awkward: some plates come off and others go on. Of the ways to make the target, take the one that moves the fewest plates.
    Loadout? bestTarget;
    var bestMoves = 1 << 30;
    for (final t in decompositions(side, inv, twoSided: spec.twoSided, max: 60)) {
      var keep = 0;
      for (final e in from.plates.entries) {
        keep += math.min(e.value, t.plates[e.key] ?? 0);
      }
      final moves = (t.count - keep) + (from.count - keep);
      if (moves < bestMoves) {
        bestMoves = moves;
        bestTarget = t;
      }
    }
    final target = bestTarget;
    if (target == null) return null;
    final keep = <double, int>{};
    for (final e in from.plates.entries) {
      final k = math.min(e.value, target.plates[e.key] ?? 0);
      if (k > 0) keep[e.key] = k;
    }
    final kept = Loadout(keep);
    return mk(false, target, target.minus(kept)!, from.minus(kept)!);
  }

  /// The fewest plates of [from] that sum to [units] (1/100 kg); null when none do.
  static Loadout? _subLoadout(Loadout from, int units) {
    final plates = from.plates.keys.toList()..sort((a, b) => b.compareTo(a));
    Loadout? best;
    var bestCount = 1 << 30;
    void go(int i, int left, Map<double, int> used, int n) {
      if (n >= bestCount) return;
      if (left == 0) {
        best = Loadout(Map.of(used));
        bestCount = n;
        return;
      }
      if (i >= plates.length) return;
      final p = plates[i], pu = _units(p);
      final most = math.min(from.plates[p]!, left ~/ pu);
      for (var c = most; c >= 0; c--) {
        if (c > 0) used[p] = c;
        go(i + 1, left - c * pu, used, n + c);
        used.remove(p);
      }
    }

    go(0, units, {}, 0);
    return best;
  }

  /// Warm-up weights that only ever add plates: each set puts plates on top of the previous one and the last warm-up sits inside the
  /// working loadout. [targets] are the pyramid's weights (ascending, logged kg); the plates come from the working weight's own loadout,
  /// in the order that lands closest to the targets. Null when the working weight can't be made from the plates.
  static List<({double weight, Loadout loadout, PlateMove move})>? addOnlyPath(
      double working, List<double> targets, PlateSpec spec, PlateInventory inv) {
    final side = perSide(working, spec);
    if (side < -1e-9 || targets.isEmpty) return side < -1e-9 ? null : const [];
    // Every way of making the working loadout, and in each every distinct order of its plates; a prefix of an order is a loadout that
    // only added plates so far.
    final decs = decompositions(side, inv, twoSided: spec.twoSided).where((d) => d.count <= 6).toList();
    if (decs.isEmpty) return null;
    // A barbell may start empty; a machine needs at least one plate.
    final minLen = spec.baseIncluded ? 0 : 1;
    List<int>? bestIdx;
    List<double>? bestOrder;
    var bestCost = double.infinity;
    for (final dec in decs) {
      final orders = <List<double>>[];
      final seen = <String>{};
      void perm(List<double> rest, List<double> acc) {
        if (rest.isEmpty) {
          if (seen.add(acc.join(','))) orders.add(List.of(acc));
          return;
        }
        final tried = <double>{};
        for (var i = 0; i < rest.length; i++) {
          if (!tried.add(rest[i])) continue;
          final next = List.of(rest)..removeAt(i);
          perm(next, [...acc, rest[i]]);
        }
      }

      perm(dec.list, []);
      for (final order in orders) {
        // prefix weights as logged kg
        final w = <double>[];
        var acc = 0.0;
        for (var k = 0; k <= order.length; k++) {
          if (k > 0) acc += order[k - 1];
          w.add((spec.twoSided ? 2 : 1) * acc + (spec.baseIncluded ? spec.base : 0));
        }
        // DP: choose strictly increasing prefix lengths (each shorter than the full loadout) for the targets.
        final n = targets.length;
        final maxLen = order.length - 1;
        if (maxLen - minLen + 1 < n) continue;
        final cost = List.generate(n, (_) => List<double>.filled(maxLen + 1, double.infinity));
        final prev = List.generate(n, (_) => List<int>.filled(maxLen + 1, -1));
        for (var k = minLen; k <= maxLen; k++) {
          cost[0][k] = (w[k] - targets[0]).abs();
        }
        for (var i = 1; i < n; i++) {
          for (var k = minLen; k <= maxLen; k++) {
            for (var j = minLen; j < k; j++) {
              final c = cost[i - 1][j] + (w[k] - targets[i]).abs();
              if (c < cost[i][k]) {
                cost[i][k] = c;
                prev[i][k] = j;
              }
            }
          }
        }
        for (var k = minLen; k <= maxLen; k++) {
          if (cost[n - 1][k] < bestCost - 1e-9) {
            bestCost = cost[n - 1][k];
            bestOrder = order;
            final idx = List<int>.filled(n, 0);
            var cur = k;
            for (var i = n - 1; i >= 0; i--) {
              idx[i] = cur;
              cur = prev[i][cur];
            }
            bestIdx = idx;
          }
        }
      }
    }
    if (bestIdx == null || bestOrder == null) return null;
    final out = <({double weight, Loadout loadout, PlateMove move})>[];
    Loadout? before;
    for (final k in bestIdx) {
      final l = Loadout.empty.plus(Loadout(_count(bestOrder.take(k))));
      final mv = PlateMove(
        easy: true,
        to: l,
        add: before == null ? l : l.minus(before)!,
        remove: Loadout.empty,
        twoSided: spec.twoSided,
        fromEmpty: before == null || before.isEmpty,
      );
      out.add((weight: weightOf(l, spec), loadout: l, move: mv));
      before = l;
    }
    return out;
  }

  static Map<double, int> _count(Iterable<double> plates) {
    final m = <double, int>{};
    for (final p in plates) {
      m[p] = (m[p] ?? 0) + 1;
    }
    return m;
  }
}

/// How one exercise's weight changes between sets: plate-based equipment (barbell, Smith, plate machines, a belt) has plates to move;
/// every other kind (pin stack, cable, assisted stack, dumbbells) changes with the pin or another pair, which is always easy.
class LoadModel {
  const LoadModel({required this.plate, required this.inventory});

  /// Null for a pin stack, a cable, an assisted stack or dumbbells.
  final PlateSpec? plate;
  final PlateInventory inventory;

  bool get plateBased => plate != null;

  /// The move from the plates on the machine to [weight] (null when the plates can't make it, or not plate-based).
  PlateMove? move(Loadout? current, double weight) => plate == null ? null : PlateMath.move(current, weight, plate!, inventory);

  /// Whether going to [weight] is easy: always for pins and dumbbells, only-add / only-remove (≤ 2 plates per side) for plates.
  bool easy(Loadout? current, double weight) {
    final spec = plate;
    if (spec == null) return true;
    return PlateMath.move(current, weight, spec, inventory)?.easy ?? false;
  }

  /// The loadouts after each weight of [weights], one after the other, starting from [start] (null = empty): what is on the machine after
  /// every set.
  List<PlateMove?> chain(List<double> weights, {Loadout? start}) {
    final out = <PlateMove?>[];
    var cur = start;
    for (final w in weights) {
      final m = move(cur, w);
      out.add(m);
      if (m != null) cur = m.to;
    }
    return out;
  }
}
