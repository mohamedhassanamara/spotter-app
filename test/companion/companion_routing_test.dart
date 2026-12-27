import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/companion/application/spotter_notifications.dart';
import 'package:spotter/features/companion/data/companion_settings.dart';
import 'package:spotter/features/companion/domain/companion.dart';
import 'package:spotter/features/companion/domain/message_library.dart';
import 'package:spotter/features/companion/presentation/home_spotter.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/features/gamification/domain/streaks.dart';

DayStreak _streak(StreakSafety s, {int days = 5}) => DayStreak(days: days, longestDays: days, safety: s, carriedOver: false);

void main() {
  group('settings', () {
    test('character, frequency and mute round-trip through the key/value table', () {
      final s = CompanionSettings.fromMap({
        CompanionSettings.kCharacter: 'robot',
        CompanionSettings.kFrequency: 'chatty',
        CompanionSettings.kMutedSession: '42',
        CompanionSettings.kEnabled: 'false',
      });
      expect(s.character, MascotConcept.robot);
      expect(s.frequency, CompanionFrequency.chatty);
      expect(s.mutedFor(42), isTrue);
      expect(s.mutedFor(43), isFalse, reason: 'the next workout is not muted');
      expect(s.enabled, isFalse);
      expect(CompanionSettings.fromMap({CompanionSettings.kCharacter: 'dumbbell'}).character, MascotConcept.blob, reason: 'unknown → default');
    });
  });

  group('Home', () {
    final evening = DateTime(2026, 12, 14, 20);
    final morning = DateTime(2026, 12, 14, 9);
    test('comeback after a week away, then last chance, trained today, rest day in the evening, else the greeting', () {
      expect(homeEvent(streak: _streak(StreakSafety.lost, days: 0), now: morning, lastWorkout: DateTime(2026, 12, 1)), CompanionEvent.comeback);
      expect(homeEvent(streak: _streak(StreakSafety.lastChance), now: morning, lastWorkout: DateTime(2026, 12, 12)), CompanionEvent.streakLastChance);
      expect(homeEvent(streak: _streak(StreakSafety.trainedToday), now: evening, lastWorkout: morning), CompanionEvent.afterStreak);
      expect(homeEvent(streak: _streak(StreakSafety.safe), now: evening, lastWorkout: DateTime(2026, 12, 13)), CompanionEvent.restDay);
      expect(homeEvent(streak: _streak(StreakSafety.safe), now: morning, lastWorkout: DateTime(2026, 12, 13)), CompanionEvent.homeGreeting);
      expect(homeEvent(streak: null, now: morning), CompanionEvent.homeGreeting);
    });
  });

  group('notifications in Spotter\'s voice', () {
    final lib = MessageLibrary.parse(File('assets/companion/messages.json').readAsStringSync());
    test('the same line all day, placeholders filled', () {
      final day = DateTime(2026, 12, 14, 18);
      final a = spotterNotificationLine(lib, CompanionEvent.streakLastChance, day, {'streak': '12'});
      final b = spotterNotificationLine(lib, CompanionEvent.streakLastChance, day, {'streak': '12'});
      expect(a, isNotNull);
      expect(a, b);
      expect(a, isNot(contains('{')));
      expect(spotterNotificationLine(lib, CompanionEvent.restDay, day, {'streak': '12'}), isNotNull);
    });
  });

  test('Home always has a line of the day, even for a new user (no readiness, no streak)', () {
    final lib = MessageLibrary.parse(File('assets/companion/messages.json').readAsStringSync());
    final day = DateTime(2026, 12, 14, 9);
    for (final e in [CompanionEvent.homeGreeting, CompanionEvent.restDay, CompanionEvent.comeback, CompanionEvent.streakLastChance]) {
      final a = spotterDailyLine(lib, e, day, {'routine': 'Push', 'days': '9', 'streak': '3'});
      expect(a, isNotNull, reason: e.name);
      expect(spotterDailyLine(lib, e, day.add(const Duration(hours: 5)), {'routine': 'Push', 'days': '9', 'streak': '3'})?.id, a!.id, reason: 'same all day');
    }
    expect(spotterDailyLine(lib, CompanionEvent.homeGreeting, day, {'routine': 'Push'}), isNotNull);
  });
}
