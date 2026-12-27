import 'package:flutter/painting.dart';

/// The achievement badges' enamels, one per category, from the brightest light to the darkest depth; the same in every theme.
abstract final class AchievementPalette {
  static const consistency = [Color(0xFFFFE0B8), Color(0xFFFF9A45), Color(0xFFD4501A), Color(0xFF5E1B08)];
  static const strength = [Color(0xFFFFC9CC), Color(0xFFF0606E), Color(0xFFAE1F38), Color(0xFF480A18)];
  static const volume = [Color(0xFFCFE4FF), Color(0xFF6BA4F5), Color(0xFF2A5FBE), Color(0xFF0D2456)];
  static const exploration = [Color(0xFFC9FBF4), Color(0xFF4FD0C4), Color(0xFF16837F), Color(0xFF063A3C)];
  static const recovery = [Color(0xFFDDFBD0), Color(0xFF7FD673), Color(0xFF2F8C46), Color(0xFF0D3D20)];
  static const program = [Color(0xFFEBDCFF), Color(0xFFAE85F5), Color(0xFF6A3BC4), Color(0xFF2A1260)];
  static const cardio = [Color(0xFFFFD3EC), Color(0xFFF26DB4), Color(0xFFB0277A), Color(0xFF4A0B34)];

  /// Not earned yet: cold steel, nothing in it.
  static const lockedMetal = [Color(0xFF6A6F7B), Color(0xFF454A56), Color(0xFF2C303A), Color(0xFF191B22)];
  static const lockedEnamel = [Color(0xFF343843), Color(0xFF2A2D37), Color(0xFF20232B), Color(0xFF16181E)];
  static const lockedGlyph = [Color(0xFF7D8390), Color(0xFF5C616D)];
  static const shade = Color(0xFF000000);
  static const shine = Color(0xFFFFFFFF);
}
