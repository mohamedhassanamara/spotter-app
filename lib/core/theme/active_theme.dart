import 'package:flutter/foundation.dart';

import 'theme_pack.dart';

/// The theme the app is drawn in right now. [AppColors] and the shared components read [pack]; SpotterApp listens to [notifier]
/// and redraws the whole tree when it changes (equipping a theme, or a store preview that borrows one for a moment).
///
/// A legendary theme ([ThemePack.gradient]) is shown at the point of its gradient its drive is at: [setDrive] moves it (sets done in the
/// workout, the hour, the streak). The value is rounded to 1/24 so the app redraws only when the colors visibly change.
abstract final class ActiveTheme {
  static final ValueNotifier<ThemePack> notifier = ValueNotifier(ThemePack.mintDark);

  static ThemePack get pack => notifier.value;

  /// The theme the lifter equipped (what [endPreview] goes back to), before its gradient is applied.
  static ThemePack _equipped = ThemePack.mintDark;
  static ThemePack get equipped => _equipped;

  /// The theme on screen before its gradient is applied (the equipped one, or the one previewed).
  static ThemePack _shown = ThemePack.mintDark;

  static final Map<DynamicDrive, double> _drives = {};

  /// A fixed point of the gradient (the store preview plays the gradient through); null follows the drive.
  static double? _pinned;

  static double driveValue(DynamicDrive d) => _drives[d] ?? 0;

  static void equip(ThemePack p) {
    _equipped = p;
    _show(p);
  }

  /// Draws the app in [p] until [endPreview] (the store's live preview). [at] pins a legendary theme's gradient at that point.
  static void preview(ThemePack p, {double? at}) {
    _pinned = at;
    _show(p);
  }

  static void endPreview() {
    _pinned = null;
    _show(_equipped);
  }

  static bool get previewing => _shown.id != _equipped.id || _pinned != null;

  /// Where [d] is now (0..1). Redraws when the theme on screen follows [d].
  static void setDrive(DynamicDrive d, double value) {
    final v = (value.clamp(0.0, 1.0) * 24).round() / 24;
    if (_drives[d] == v) return;
    _drives[d] = v;
    if (_shown.gradient?.drive == d && _pinned == null) _show(_shown);
  }

  static void _show(ThemePack p) {
    _shown = p;
    final d = p.gradient;
    notifier.value = d == null ? p : p.at(_pinned ?? driveValue(d.drive));
  }

  /// Tests: back to the default.
  @visibleForTesting
  static void reset() {
    _drives.clear();
    _pinned = null;
    equip(ThemePack.mintDark);
  }
}
