import 'package:flutter/painting.dart';

/// The drawn objects on Profile's shortcuts (shop stall, backpack, gift): each from its light to its shade.
abstract final class HubPalette {
  static const purple = [Color(0xFFDCC6FF), Color(0xFF9D6BF2), Color(0xFF5A2DB0), Color(0xFF241046)];
  static const cream = [Color(0xFFFFFFFF), Color(0xFFE9E3F6), Color(0xFFB4A9CC)];
  static const orange = [Color(0xFFFFD0A0), Color(0xFFFF8F3D), Color(0xFFC2521A), Color(0xFF4A1C08)];
  static const red = [Color(0xFFFFB3B8), Color(0xFFF2566A), Color(0xFFAE1F3C), Color(0xFF420A18)];
  static const gold = [Color(0xFFFFF3C4), Color(0xFFFFC94D), Color(0xFFC07F14), Color(0xFF5A3604)];
  static const dark = Color(0xFF14101E);
  static const shadow = Color(0x59000000);
}
