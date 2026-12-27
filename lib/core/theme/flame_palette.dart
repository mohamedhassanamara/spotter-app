import 'package:flutter/material.dart';

/// The colors of the streak fire, the same in every theme (fire is fire): from the cool rim to the hot core.
abstract final class FlamePalette {
  static const ember = Color(0xFFB3200A);
  static const deep = Color(0xFFE8380D);
  static const mid = Color(0xFFFF7A1A);
  static const hot = Color(0xFFFFC233);
  static const core = Color(0xFFFFF3C4);

  /// What the fire throws on the things around it.
  static const light = Color(0xFFFF8A2B);

  /// Life of an ember, young to dead.
  static const embers = [core, hot, mid, deep, ember];
}
