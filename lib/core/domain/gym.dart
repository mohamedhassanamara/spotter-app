import 'units.dart';
import 'dart:convert';
import 'dart:math' as math;

import '../../features/library/domain/v2/library_meta.dart' show isSmithExercise;
import 'equipment.dart';
import 'load_types.dart';
import 'plates.dart';

/// A machine's or cable's weight stack: the first plate and the step between plates, plus optional add-on weights (a magnetic 1.25
/// or 2.5 kg plate on top of the stack) that make the steps finer.
class StackSpec {
  const StackSpec({required this.start, required this.step, this.addOns = const []});
  final double start;
  final double step;

  /// Add-on weights that can be added to any stack position, ascending (any combination of them).
  final List<double> addOns;

  /// Every extra weight the add-ons can make on top of a stack position (0 first).
  List<double> get addOnSums {
    var sums = <double>{0};
    for (final a in addOns) {
      sums = {...sums, for (final x in sums) GymEquipment.q(x + a)};
    }
    return sums.toList()..sort();
  }

  Map<String, Object> toJson() => {'start': start, 'step': step, if (addOns.isNotEmpty) 'add_ons': addOns};
  static StackSpec fromJson(Map<String, dynamic> j) => StackSpec(
        start: (j['start'] as num).toDouble(),
        step: (j['step'] as num).toDouble(),
        addOns: [for (final a in (j['add_ons'] as List<dynamic>? ?? const [])) (a as num).toDouble()]..sort(),
      );

  StackSpec copyWith({double? start, double? step, List<double>? addOns}) =>
      StackSpec(start: start ?? this.start, step: step ?? this.step, addOns: addOns ?? this.addOns);

  @override
  bool operator ==(Object other) => other is StackSpec && other.start == start && other.step == step && _listEq(other.addOns, addOns);

  @override
  int get hashCode => Object.hash(start, step, Object.hashAll(addOns));

  static bool _listEq(List<double> a, List<double> b) => a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);
}

/// Settings → My gym equipment: the weights that physically exist. Suggestions only ever land on
/// these (plus any weight you've actually logged on that exercise, which exists by definition).
class GymEquipment {
  const GymEquipment({
    this.dumbbells = defaultDumbbells,
    double smallestPlate = defaultSmallestPlate,
    this.plateInventory,
    this.smithBar = 15,
    this.plateSpecs = const {},
    this.barWeight = 20,
    this.stack = const StackSpec(start: 5, step: 5),
    this.perExercise = const {},
    this.typeOverrides = const {},
    this.maxLoads = const {},
  }) : _smallest = smallestPlate;

  /// Dumbbell weights available (per hand), ascending.
  final List<double> dumbbells;

  final double _smallest;

  /// The plates you have and how many of each; null = the default plates from [smallestPlate] up.
  final PlateInventory? plateInventory;

  /// The plates in effect (the inventory, or the default plates from the old single "smallest plate" setting).
  PlateInventory get plates => plateInventory ?? PlateInventory.fromSmallest(_smallest);

  /// Smallest plate in your gym. A one-sided plate machine moves in steps of this, a two-sided one (and a
  /// barbell) in steps of 2 × this (a pair).
  double get smallestPlate => plateInventory?.smallest ?? _smallest;

  /// The Smith machine's bar (counterbalanced); only matters when its weight is part of what you log.
  final double smithBar;

  /// Plate-loaded setup per exercise, by hand (exercise menu → Weight steps): one horn or two, the sled's weight, whether it counts.
  final Map<String, PlateSpec> plateSpecs;
  final double barWeight;

  /// Default machine / cable stack.
  final StackSpec stack;

  /// Stack overrides by exercise id (exercise menu → Weight steps).
  final Map<String, StackSpec> perExercise;

  /// Load type chosen by hand for an exercise (exercise menu → Weight steps); wins over the classification.
  final Map<String, LoadType> typeOverrides;

  /// Heaviest load of an exercise (exercise menu → Weight steps → Max load): a machine's top plate.
  /// Absent = unlimited. Suggestions, drop sets and the keypad's + never go above it.
  final Map<String, double> maxLoads;

  static const double defaultSmallestPlate = 2.5;

  static const List<double> defaultDumbbells = [
    2.5, 5, 7.5, 10, 12.5, 15, 17.5, 20, 22.5, 25, 27.5, 30, 32.5, 35, 37.5, 40, 42.5, 45, 47.5, 50, //
  ];

  static const defaults = GymEquipment();

  /// A usual gym in the pounds world: 45 lb bar, plates down to 2.5 lb, dumbbells and stacks in fives and tens. Stored in kg like everything.
  static final GymEquipment poundDefaults = GymEquipment(
    dumbbells: [for (var p = 5; p <= 120; p += 5) p * Units.kgPerLb],
    smallestPlate: 2.5 * Units.kgPerLb,
    plateInventory: PlateInventory({for (final e in {45.0: 10, 35.0: 4, 25.0: 6, 10.0: 8, 5.0: 6, 2.5: 4}.entries) e.key * Units.kgPerLb: e.value}),
    smithBar: 25 * Units.kgPerLb,
    barWeight: 45 * Units.kgPerLb,
    stack: const StackSpec(start: 10 * Units.kgPerLb, step: 10 * Units.kgPerLb),
  );

  /// Added load and odd equipment move by this.
  static double get _smallStep => Units.lb ? 5 * Units.kgPerLb : 2.5;

  /// The same bar, plates, dumbbells and stack (what is set per exercise is not compared).
  bool sameGymAs(GymEquipment o) =>
      barWeight == o.barWeight && smithBar == o.smithBar && stack == o.stack && plates == o.plates && StackSpec._listEq(dumbbells, o.dumbbells);

  /// This gym with [o]'s bar, plates, dumbbells and stack; what was set per exercise stays.
  GymEquipment withGymOf(GymEquipment o) => GymEquipment(
        dumbbells: o.dumbbells,
        smallestPlate: o._smallest,
        plateInventory: o.plateInventory,
        smithBar: o.smithBar,
        barWeight: o.barWeight,
        stack: o.stack,
        plateSpecs: plateSpecs,
        perExercise: perExercise,
        typeOverrides: typeOverrides,
        maxLoads: maxLoads,
      );

  /// A pair of the smallest plates: the step of a barbell and of two-sided plate machines.
  double get barbellStep => smallestPlate * 2;

  GymEquipment copyWith({
    List<double>? dumbbells,
    double? smallestPlate,
    PlateInventory? plates,
    double? smithBar,
    Map<String, PlateSpec>? plateSpecs,
    StackSpec? stack,
    Map<String, StackSpec>? perExercise,
    Map<String, LoadType>? typeOverrides,
    Map<String, double>? maxLoads,
  }) =>
      GymEquipment(
        dumbbells: dumbbells ?? this.dumbbells,
        smallestPlate: smallestPlate ?? _smallest,
        // Setting a smallest plate by hand drops the inventory (it is derived again); setting plates keeps them.
        plateInventory: plates ?? (smallestPlate != null ? null : plateInventory),
        smithBar: smithBar ?? this.smithBar,
        plateSpecs: plateSpecs ?? this.plateSpecs,
        barWeight: barWeight,
        stack: stack ?? this.stack,
        perExercise: perExercise ?? this.perExercise,
        typeOverrides: typeOverrides ?? this.typeOverrides,
        maxLoads: maxLoads ?? this.maxLoads,
      );

  /// The load type in effect for one exercise: your override, else [classified].
  LoadType typeFor(String exerciseId, LoadType classified) => typeOverrides[exerciseId] ?? classified;

  /// The step between loads for [type] (the stack's own step for stacks); null for lists (dumbbells…).
  double? stepFor(String exerciseId, LoadType type) => switch (type) {
        LoadType.plateOneSide => smallestPlate,
        LoadType.plateBothSides || LoadType.barbell => barbellStep,
        LoadType.stack || LoadType.assisted => stackFor(exerciseId).step,
        LoadType.bodyweight || LoadType.other => _smallStep,
        LoadType.dumbbell || LoadType.kettlebell => null,
      };

  StackSpec stackFor(String exerciseId) => perExercise[exerciseId] ?? stack;

  /// The load type in effect for one exercise: your override, else [type], else what [kind] and [assisted] imply.
  LoadType resolveType(String exerciseId, {EquipmentKind? kind, LoadType? type, bool assisted = false}) =>
      typeOverrides[exerciseId] ??
      type ??
      (assisted
          ? LoadType.assisted
          : switch (kind) {
              EquipmentKind.barbell => LoadType.barbell,
              EquipmentKind.dumbbell => LoadType.dumbbell,
              EquipmentKind.kettlebell => LoadType.kettlebell,
              EquipmentKind.bodyweight => LoadType.bodyweight,
              EquipmentKind.machineCable => LoadType.stack,
              _ => LoadType.other,
            });

  /// How a plate-loaded exercise is loaded, or null when it isn't plate-based (stack, cable, dumbbell, assisted stack: moving the
  /// pin or grabbing another pair is always easy). Your per-exercise setup wins; otherwise:
  /// - barbell: plates on both sides, the bar is part of the logged number;
  /// - plate-loaded both sides (Smith, leg press, hack squat, sleds): both sides, plates only (the "How to log" convention), the Smith bar kept for reference;
  /// - plate-loaded one side (T-bar, pendulum, belt squat): one horn, plates only;
  /// - bodyweight with added load (belt, vest): plates on one chain.
  PlateSpec? plateSpecFor(String exerciseId, LoadType type) {
    final own = plateSpecs[exerciseId];
    if (own != null) return own;
    return switch (type) {
      LoadType.barbell => PlateSpec(twoSided: true, base: barWeight, baseIncluded: true),
      LoadType.plateBothSides => PlateSpec(twoSided: true, base: isSmithExercise(exerciseId) ? smithBar : 0),
      LoadType.plateOneSide => const PlateSpec(twoSided: false),
      LoadType.bodyweight => const PlateSpec(twoSided: false),
      _ => null,
    };
  }

  double _countedBase(String exerciseId, LoadType type) {
    final spec = plateSpecFor(exerciseId, type);
    return spec != null && spec.baseIncluded ? spec.base : 0;
  }

  /// How changing the weight between sets works for one exercise (see [LoadModel]).
  LoadModel modelFor(String exerciseId, LoadType type) => LoadModel(plate: plateSpecFor(exerciseId, type), inventory: plates);

  /// The loads that exist for one exercise. [logged] are weights you've lifted on it (they exist
  /// in your gym even if the settings don't list them, e.g. a 72 kg stack position).
  WeightGrid gridFor({
    required String exerciseId,
    EquipmentKind? kind,
    LoadType? type,
    bool assisted = false,
    Iterable<double> logged = const [],
  }) {
    final loadType = resolveType(exerciseId, kind: kind, type: type, assisted: assisted);
    final values = <double>{};
    void stepped(double start, double step, double top) {
      if (step <= 0) return;
      for (var w = start; w <= top + 1e-9; w += step) {
        values.add(_q(w));
      }
    }

    switch (loadType) {
      case LoadType.assisted:
        // Assistance is negative load: 0 and every stack position below it.
        final st = stackFor(exerciseId);
        values.add(0);
        for (var w = st.start; w <= 150; w += st.step) {
          for (final a in st.addOnSums) {
            values.add(_q(-(w + a)));
          }
        }
      case LoadType.dumbbell:
        values.addAll(dumbbells);
      case LoadType.barbell:
        stepped(barWeight, barbellStep, math.min(400, barWeight + 2 * plates.loadable(twoSided: true)));
      case LoadType.plateBothSides:
        // When the bar / sled counts in the logged number (your setting), every weight starts from it.
        final b = _countedBase(exerciseId, loadType);
        stepped(b == 0 ? barbellStep : b, barbellStep, b + math.min(600, 2 * plates.loadable(twoSided: true)));
      case LoadType.plateOneSide:
        final b = _countedBase(exerciseId, loadType);
        stepped(b == 0 ? smallestPlate : b, smallestPlate, b + math.min(400, plates.loadable(twoSided: false)));
      case LoadType.stack:
        final st = stackFor(exerciseId);
        final base = <double>{};
        for (var w = st.start; w <= 300 + 1e-9; w += st.step) {
          base.add(_q(w));
        }
        // Add-on weights (a magnetic 1.25 kg plate on the stack) make every stack position finer.
        for (final b in base) {
          for (final a in st.addOnSums) {
            values.add(_q(b + a));
          }
        }
      case LoadType.kettlebell:
        values.addAll(Units.lb ? [for (final p in const [5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 53, 60, 62, 70, 80, 88, 97, 106]) _q(p * Units.kgPerLb)] : const [4, 6, 8, 10, 12, 14, 16, 20, 24, 28, 32, 36, 40, 48]);
      case LoadType.bodyweight:
        values.add(0);
        stepped(_smallStep, _smallStep, 100); // added load: plates / a dumbbell between the legs
      case LoadType.other:
        values.add(0);
        stepped(_smallStep, _smallStep, 300);
    }
    // A weight you have logged exists by definition, unless you told the app how this exercise is loaded (Weight steps…): then your
    // starting weight, step and type are the truth, and weights logged under an earlier setting must not keep the old grid alive.
    if (!typeOverrides.containsKey(exerciseId) && !perExercise.containsKey(exerciseId)) {
      for (final w in logged) {
        values.add(_q(w));
      }
    }
    final max = maxLoads[exerciseId];
    if (max == null) return WeightGrid(values);
    // Nothing above the cap; if everything is above it (a cap under the lightest load) the cap itself exists.
    final capped = values.where((v) => v <= max + 1e-9).toSet();
    if (capped.isEmpty) capped.add(max);
    return WeightGrid(capped, maxLoad: max);
  }

  /// Weights near zero rounding noise (Liftoff's pound conversions) are kept to 0.05 kg.
  static double _q(double w) => (w * 20).roundToDouble() / 20;

  /// [_q] for other files.
  static double q(double w) => _q(w);

  // Settings encoding.
  static const key = 'gym_equipment';

  String encode() => jsonEncode({
        'dumbbells': dumbbells,
        'smallest_plate': smallestPlate,
        'plates': plates.toJson(),
        'smith_bar': smithBar,
        if (plateSpecs.isNotEmpty) 'plate_specs': {for (final e in plateSpecs.entries) e.key: e.value.toJson()},
        'bar': barWeight,
        'stack': stack.toJson(),
        'per_exercise': {for (final e in perExercise.entries) e.key: e.value.toJson()},
        'type_overrides': {for (final e in typeOverrides.entries) e.key: e.value.name},
        if (maxLoads.isNotEmpty) 'max_loads': maxLoads,
      });

  static GymEquipment decode(String? raw) {
    if (raw == null || raw.isEmpty) return defaults;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    // Settings saved before the plate inventory only knew a smallest plate (default 2.5 kg): keep exactly that gym.
    final legacySmallest = (j['smallest_plate'] as num?)?.toDouble() ?? 2.5;
    return GymEquipment(
      dumbbells: [for (final d in (j['dumbbells'] as List<dynamic>? ?? defaultDumbbells)) (d as num).toDouble()]..sort(),
      smallestPlate: legacySmallest,
      plateInventory: j['plates'] == null ? PlateInventory.fromSmallest(legacySmallest) : PlateInventory.fromJson(j['plates'] as Map<String, dynamic>),
      smithBar: (j['smith_bar'] as num?)?.toDouble() ?? 15,
      plateSpecs: {
        for (final e in ((j['plate_specs'] as Map<String, dynamic>?) ?? const {}).entries) e.key: PlateSpec.fromJson(e.value as Map<String, dynamic>),
      },
      barWeight: (j['bar'] as num?)?.toDouble() ?? 20,
      stack: j['stack'] == null ? const StackSpec(start: 5, step: 5) : StackSpec.fromJson(j['stack'] as Map<String, dynamic>),
      perExercise: {
        for (final e in ((j['per_exercise'] as Map<String, dynamic>?) ?? const {}).entries) e.key: StackSpec.fromJson(e.value as Map<String, dynamic>),
      },
      typeOverrides: Map.fromEntries([
        for (final e in ((j['type_overrides'] as Map<String, dynamic>?) ?? const {}).entries) ?_typeEntry(e),
      ]),
      maxLoads: {for (final e in ((j['max_loads'] as Map<String, dynamic>?) ?? const {}).entries) e.key: (e.value as num).toDouble()},
    );
  }

  static MapEntry<String, LoadType>? _typeEntry(MapEntry<String, dynamic> e) {
    final t = LoadType.fromName(e.value as String?);
    return t == null ? null : MapEntry(e.key, t);
  }

  /// "2.5–50 kg (20)" for the settings row.
  static String describeDumbbells(List<double> d) {
    if (d.isEmpty) return 'none';
    final steps = {for (var i = 1; i < d.length; i++) formatKg(d[i] - d[i - 1])};
    final range = '${formatKg(d.first)}–${formatKg(d.last)} $unitLabel';
    return steps.length == 1 ? '$range, ${steps.first} $unitLabel steps' : '$range (${d.length} pairs)';
  }


  /// Parses "2.5-50/2.5" (range with step) or "2.5, 5, 7.5, 10" (list) into dumbbell weights.
  static List<double>? parseDumbbells(String text) {
    final t = text.trim();
    final range = RegExp(r'^(\d+(?:\.\d+)?)\s*[-–]\s*(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)$').firstMatch(t);
    if (range != null) {
      final a = double.parse(range.group(1)!), b = double.parse(range.group(2)!), s = double.parse(range.group(3)!);
      if (s <= 0 || b < a) return null;
      return [for (var w = a; w <= b + 1e-9; w += s) _q(Units.stored(w))];
    }
    final parts = t.split(RegExp(r'[,\s]+')).where((p) => p.isNotEmpty).toList();
    final out = <double>[];
    for (final p in parts) {
      final v = double.tryParse(p);
      if (v == null || v <= 0) return null;
      out.add(_q(Units.stored(v)));
    }
    return out.isEmpty ? null : (out.toSet().toList()..sort());
  }
}

/// The ordered set of loads that exist for one exercise.
class WeightGrid {
  WeightGrid(Iterable<double> values, {this.maxLoad}) : values = (values.toSet().toList()..sort());

  final List<double> values;

  /// The exercise's max load, when it has one (the grid stops there).
  final double? maxLoad;

  /// True when [w] is at (or above) the max load.
  bool atMax(double w) => maxLoad != null && w >= maxLoad! - _eps;

  static const double _eps = 0.01;

  bool contains(double w) => values.any((v) => (v - w).abs() < _eps);

  /// Heaviest available load ≤ [w] (the lightest one if [w] is below all).
  double snapDown(double w) {
    double? best;
    for (final v in values) {
      if (v <= w + _eps) best = v;
    }
    return best ?? values.first;
  }

  /// Lightest available load ≥ [w] (the heaviest one if [w] is above all).
  double snapUp(double w) {
    for (final v in values) {
      if (v >= w - _eps) return v;
    }
    return values.last;
  }

  /// Nearest available load; ties go down.
  double snap(double w) {
    final d = snapDown(w), u = snapUp(w);
    return (w - d) <= (u - w) ? d : u;
  }

  /// Next heavier load, or null at the top.
  double? next(double w) {
    for (final v in values) {
      if (v > w + _eps) return v;
    }
    return null;
  }

  /// Next lighter load, or null at the bottom.
  double? previous(double w) {
    double? best;
    for (final v in values) {
      if (v < w - _eps) best = v;
    }
    return best;
  }

  /// Relative jump from [w] to the next load, on the effective load (bodyweight added for
  /// bodyweight-loaded and assisted lifts). Null at the top.
  double? nextJump(double w, {double bodyweight = 0}) {
    final n = next(w);
    if (n == null) return null;
    final base = math.max(1.0, w + bodyweight);
    return (n - w) / base;
  }
}
