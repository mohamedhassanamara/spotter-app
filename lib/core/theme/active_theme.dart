import 'package:flutter/foundation.dart';

import 'theme_pack.dart';

/// The theme the app is drawn in right now. [AppColors] and the shared components read [pack]; SpotterApp listens to [notifier]
/// and redraws the whole tree when it changes (equipping a theme, or a store preview that borrows one for a moment).
abstract final class ActiveTheme {
  static final ValueNotifier<ThemePack> notifier = ValueNotifier(ThemePack.mintDark);

  static ThemePack get pack => notifier.value;

  /// The theme the lifter equipped (what [endPreview] goes back to).
  static ThemePack _equipped = ThemePack.mintDark;
  static ThemePack get equipped => _equipped;

  static void equip(ThemePack p) {
    _equipped = p;
    notifier.value = p;
  }

  /// Draws the app in [p] until [endPreview] (the store's live preview).
  static void preview(ThemePack p) => notifier.value = p;

  static void endPreview() => notifier.value = _equipped;

  static bool get previewing => !identical(notifier.value, _equipped);
}
