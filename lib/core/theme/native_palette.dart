import 'dart:ui';

import 'active_theme.dart';
import 'theme_pack.dart';

/// The colors the native surfaces (widgets, Watch) draw in: the theme in use. ARGB numbers.
Map<String, Object> nativePalette() {
  final pack = ActiveTheme.pack;
  final c = pack.colors;
  int on(Color color, Color back) => readableOn(color, back, min: 3).toARGB32();
  return {
    'accent': on(c.primary, c.surface),
    'onAccent': c.onPrimary.toARGB32(),
    'warm': on(c.warning, c.surface),
    'streak': on(c.streak, c.surface),
    'background': c.background.withValues(alpha: 1).toARGB32(),
    'panel': c.surface.withValues(alpha: 1).toARGB32(),
    'track': c.surfaceTop.withValues(alpha: 1).toARGB32(),
    'text': c.textPrimary.toARGB32(),
    'secondary': readableOn(c.textSecondary, c.surface).toARGB32(),
    'dark': !pack.isLight,
  };
}
