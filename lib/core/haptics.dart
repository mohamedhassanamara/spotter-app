import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/services.dart';

/// The haptic vocabulary of the app: every vibration goes through here, so the same kind of moment always feels the same.
/// (test/lint/haptics_vocabulary_test.dart keeps `HapticFeedback` out of the rest of the code.)
///
/// From lightest to strongest:
///  * [select]: a value or selection changed (stepper, segment, chip, a muscle on the body map, a small rank tick).
///  * [tap]: a meaningful press (primary button, tab, keypad key).
///  * [success]: something was completed (a set ticked, a stamp landing, a word of praise).
///  * [milestone]: a moment that matters (rank up, rest over, the streak ticking up).
/// Patterns (several beats, for the moments worth remembering):
///  * [exerciseDone]: the last set of an exercise: a firm beat and a soft echo.
///  * [celebrate]: a personal record or a level-up: two strong beats.
///  * [rankUp]: three rising ticks while the badge charges, then the landing.
///  * [warning]: a destructive action committed (a swipe that deletes): two quick medium beats.
///  * [countdown]: one tick for each of the last seconds of a rest.
abstract final class Haptics {
  /// `flutter test` (host) fails on timers left pending, so patterns play their first beat only there.
  static final bool _host = Platform.environment.containsKey('FLUTTER_TEST');

  static void select() => HapticFeedback.selectionClick();
  static void tap() => HapticFeedback.lightImpact();
  static void success() => HapticFeedback.mediumImpact();
  static void milestone() => HapticFeedback.heavyImpact();
  static void countdown() => HapticFeedback.selectionClick();

  static void exerciseDone() => _pattern([(0, success), (130, tap)]);
  static void celebrate() => _pattern([(0, milestone), (120, milestone)]);
  static void warning() => _pattern([(0, success), (90, success)]);

  /// [lead] is how long the charge lasts before the landing beat.
  static void rankUp({Duration lead = const Duration(milliseconds: 600)}) {
    final ms = lead.inMilliseconds;
    _pattern([(0, select), (ms ~/ 3, select), (ms * 2 ~/ 3, tap), (ms, milestone)]);
  }

  static void _pattern(List<(int, void Function())> beats) {
    for (final (delay, beat) in beats) {
      if (delay == 0) {
        beat();
      } else if (!_host) {
        Timer(Duration(milliseconds: delay), beat);
      }
    }
  }
}
