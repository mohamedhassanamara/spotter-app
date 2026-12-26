import 'package:flutter/painting.dart';

/// Rarity colours (common → mythic), the same in every theme like a game's loot colours. Indexed by `Rarity.index`.
abstract final class RarityPalette {
  static const colors = [
    Color(0xFF9AA6B8), // common: steel
    Color(0xFF5AA9FF), // rare: blue
    Color(0xFFB57BFF), // epic: violet
    Color(0xFFFFB13D), // legendary: gold
    Color(0xFFFF4F8B), // mythic: crimson-magenta
  ];

  /// The mythic sheen: a gradient run along mythic frames.
  static const mythicSheen = [Color(0xFFFF4F8B), Color(0xFFB57BFF), Color(0xFF5AE1FF), Color(0xFFFFD25C), Color(0xFFFF4F8B)];
}

/// The metal of a drawn weight plate, whatever its rubber's color.
abstract final class PlatePalette {
  static const steel = [Color(0xFFE4E0DA), Color(0xFF9B9690), Color(0xFFD6D1CB), Color(0xFF85807A), Color(0xFFE4E0DA), Color(0xFF9B9690), Color(0xFFD6D1CB), Color(0xFF85807A), Color(0xFFE4E0DA)];
  static const bolt = Color(0xFF4A4744), bore = Color(0xFF5B5753);
  static const shade = Color(0xFF000000), light = Color(0xFFFFFFFF);
}
