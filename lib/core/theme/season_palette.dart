import 'package:flutter/painting.dart';

/// Each season's colours, the same in every theme: [deep] washes the season's cards, [main] fills its progress, [light] tips it.
/// Indexed by quarter − 1 (Frost, Bloom, Blaze, Harvest).
abstract final class SeasonPalette {
  static const deep = [Color(0xFF0E2E52), Color(0xFF41163F), Color(0xFF4E1808), Color(0xFF432607)];
  static const main = [Color(0xFF6FC8FF), Color(0xFFFF7EB6), Color(0xFFFF7A2F), Color(0xFFF0A63C)];
  static const light = [Color(0xFFD8F3FF), Color(0xFFC6F59A), Color(0xFFFFD45C), Color(0xFFFFE3A3)];
}

/// The chest drawing's fixed inks: the iron of the bands, the lock's brass, the dark inside of an open chest, its shadow.
abstract final class ChestPalette {
  static const iron = Color(0xFF2A2F3A);
  static const ironLight = Color(0xFF59616F);
  static const brass = Color(0xFFFFD36B);
  static const brassDark = Color(0xFFB7832A);
  static const inside = Color(0xFF120E0A);
  static const shadow = Color(0x66000000);
  static const shine = Color(0xFFFFFFFF);

  /// The chests' metals along the track: bronze, silver, gold, diamond.
  static const metals = [Color(0xFFCF8A4E), Color(0xFFC9D3E2), Color(0xFFFFC23D), Color(0xFF7FE3FF)];
}
