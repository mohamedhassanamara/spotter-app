import 'weight_step.dart';

/// The unit weights are shown and typed in. Everything is stored and calculated in kg; only text and input fields pass through here.
///
/// A plain static, like the active theme: sentences about weights are written deep in the training rules, far from any widget. It is set from
/// the settings before the first frame, and changing it rebuilds the app (see `SpotterApp`).
abstract final class Units {
  static WeightUnit weight = WeightUnit.kg;
  static bool get lb => weight == WeightUnit.lb;

  /// Presets of the step picker, in kg.
  static List<double> get steps => lb ? const [1 * kgPerLb, 2.5 * kgPerLb, 5 * kgPerLb, 10 * kgPerLb, 20 * kgPerLb] : stepPresets;

  static const kgPerLb = 0.45359237;

  /// kg → the number on screen. Pounds land on the half pound: finer than any plate, coarser than the conversion noise.
  static double shown(double kg) => lb ? (kg / kgPerLb * 2).roundToDouble() / 2 : kg;

  /// The number typed → kg. Pounds land on the 0.05 kg raster of the weight grid, so a typed 135 is the grid's 135.
  static double stored(double typed) => lb ? (typed * kgPerLb * 20).roundToDouble() / 20 : typed;
}

/// "kg" or "lb".
String get unitLabel => Units.weight.label;

/// Loads as the lifter reads them. Multiples of 0.25 kg (plates, micro-plates) show exactly; anything else (pound conversions from the
/// Liftoff import, stored at full precision) is rounded to the nearest 0.5 kg for display. In pounds: the nearest half pound.
String formatKg(double kg) {
  if (Units.lb) {
    kg = Units.shown(kg);
  } else {
    final quarters = kg * 4;
    if ((quarters - quarters.roundToDouble()).abs() > 1e-6) kg = (kg * 2).roundToDouble() / 2;
  }
  if (kg == kg.roundToDouble()) return kg.toStringAsFixed(0);
  final s = kg.toStringAsFixed(2);
  return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

/// One decimal, for estimates and body weight ("102.4").
String formatKg1(double kg) => (Units.lb ? kg / Units.kgPerLb : kg).toStringAsFixed(1);
