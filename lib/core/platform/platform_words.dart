import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';

/// The words that differ between iPhone and Android: where health data lives, the watch, the phone.
/// iOS keeps the exact wording it always had; Android names Health Connect instead of Apple Health.
abstract final class PlatformWords {
  /// Tests set this to render the Android wording on any host.
  @visibleForTesting
  static bool? debugAndroid;

  static bool get isAndroid => debugAndroid ?? (!kIsWeb && Platform.isAndroid);

  /// "Apple Health" / "Health Connect".
  static String get health => isAndroid ? 'Health Connect' : 'Apple Health';

  /// The app where access is changed: "the Health app" / "Health Connect".
  static String get healthApp => isAndroid ? 'Health Connect' : 'the Health app';

  /// "Apple Watch" / "watch".
  static String get watch => isAndroid ? 'watch' : 'Apple Watch';

  /// "Watch" / "watch", as in "on your Watch".
  static String get watchShort => isAndroid ? 'watch' : 'Watch';

  /// "your Apple Watch" / "your watch or fitness tracker".
  static String get yourWatch => isAndroid ? 'your watch or fitness tracker' : 'your Apple Watch';

  /// "iPhone" / "phone".
  static String get device => isAndroid ? 'phone' : 'iPhone';

  /// Where to turn access back on after denying it.
  static String get reenableAccess => isAndroid
      ? 'Settings → Apps → Health Connect → App permissions → Spotter'
      : 'Health app → profile picture → Privacy → Apps → Spotter';
}
