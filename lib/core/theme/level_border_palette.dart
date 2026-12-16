import 'package:flutter/painting.dart';

/// The metals and gems of the level borders (artwork: the same in every theme, like the rank tier colors).
/// Each border has a main color, a light and a dark shade (for the bevel), and an accent (gems, flames).
abstract final class LevelBorderPalette {
  static const rookie = (main: Color(0xFF6B7280), light: Color(0xFF9CA3AF), dark: Color(0xFF3F444D), accent: Color(0xFFB8BEC8));
  static const bronze = (main: Color(0xFFB87333), light: Color(0xFFE0A06A), dark: Color(0xFF7A4A1E), accent: Color(0xFFF2C29A));
  static const iron = (main: Color(0xFF8A939E), light: Color(0xFFC3CAD3), dark: Color(0xFF4E555E), accent: Color(0xFFDCE2E8));
  static const silver = (main: Color(0xFFC9D1DA), light: Color(0xFFF4F7FA), dark: Color(0xFF7E8894), accent: Color(0xFFFFFFFF));
  static const gold = (main: Color(0xFFF2C14E), light: Color(0xFFFFE7A0), dark: Color(0xFFB8862A), accent: Color(0xFFFFF4CF));
  static const jade = (main: Color(0xFF2FBF8F), light: Color(0xFF8FF0CC), dark: Color(0xFF16775A), accent: Color(0xFFF2C14E));
  static const platinum = (main: Color(0xFFB4E0E8), light: Color(0xFFEFFFFF), dark: Color(0xFF6A9AA6), accent: Color(0xFF7FE7FF));
  static const ruby = (main: Color(0xFFE0315B), light: Color(0xFFFF8FA8), dark: Color(0xFF8C1430), accent: Color(0xFFF2C14E));
  static const sapphire = (main: Color(0xFF3A6BFF), light: Color(0xFF9DB6FF), dark: Color(0xFF1A3399), accent: Color(0xFFE6ECFF));
  static const amethyst = (main: Color(0xFFA24DFF), light: Color(0xFFD6A8FF), dark: Color(0xFF5A1FA6), accent: Color(0xFFFFD25C));
  static const diamond = (main: Color(0xFF8FE9FF), light: Color(0xFFFFFFFF), dark: Color(0xFF3AA6C8), accent: Color(0xFFE8FBFF));
  static const master = (main: Color(0xFF8A3CFF), light: Color(0xFFC59BFF), dark: Color(0xFF3E138A), accent: Color(0xFFFF4FD8));
  static const grandmaster = (main: Color(0xFFFF4A3D), light: Color(0xFFFFB199), dark: Color(0xFF8A1410), accent: Color(0xFFFFD25C));
  static const legend = (main: Color(0xFFFFD25C), light: Color(0xFFFFFFFF), dark: Color(0xFFB8862A), accent: Color(0xFF7EF29A));

  /// The rainbow the Legend border turns through.
  static const prism = [Color(0xFFFF4F7A), Color(0xFFFFB347), Color(0xFFFFF15C), Color(0xFF6CFF8A), Color(0xFF4FD8FF), Color(0xFF8A6BFF), Color(0xFFFF4F7A)];
}
