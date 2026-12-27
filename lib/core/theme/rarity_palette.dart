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
