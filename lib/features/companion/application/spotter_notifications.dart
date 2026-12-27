import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../gamification/domain/streaks.dart';
import '../domain/companion.dart';
import '../domain/message_library.dart';
import 'companion_controller.dart';

/// A line for a notification: the same line all day (seeded by the date), so rescheduling doesn't reshuffle it.
String? spotterNotificationLine(MessageLibrary? library, CompanionEvent e, DateTime day, Map<String, String> values) =>
    spotterDailyLine(library, e, day, values)?.text;

/// The line of the day for [e]: the same all day (Home and notifications), a different one tomorrow.
CompanionLine? spotterDailyLine(MessageLibrary? library, CompanionEvent e, DateTime day, Map<String, String> values,
    {CompanionSituation situation = const CompanionSituation()}) {
  if (library == null) return null;
  final seed = day.year * 10000 + day.month * 100 + day.day + e.index * 7;
  return library.pick(e, toneFor(e, situation), values: values, random: math.Random(seed));
}

/// The streak's last-chance reminder, in Spotter's voice when Spotter is on.
final spotterStreakReminderProvider = Provider<({DateTime at, String body})?>((ref) {
  final plan = ref.watch(streakReminderProvider);
  if (plan == null) return null;
  if (!ref.watch(currentCompanionSettingsProvider).enabled) return plan;
  final streak = ref.watch(dayStreakProvider);
  final line = spotterNotificationLine(ref.watch(messageLibraryProvider).value, CompanionEvent.streakLastChance, plan.at, {'streak': '${streak?.days ?? ''}'});
  return (at: plan.at, body: line ?? plan.body);
});

/// Hour of the rest-day note: late enough not to land before an evening workout.
const int restDayNoteHour = 21;

/// A rest-day note from Spotter at 21:00 on a day without a workout that keeps the streak safe (trained yesterday, or one
/// rest day behind). Null when Spotter is off, today was trained, the streak is at risk (the last-chance reminder speaks
/// then) or 21:00 has passed.
final spotterRestDayNoteProvider = Provider<({DateTime at, String body})?>((ref) {
  if (!ref.watch(currentCompanionSettingsProvider).enabled) return null;
  final streak = ref.watch(dayStreakProvider);
  if (streak == null || streak.days == 0) return null;
  if (streak.safety != StreakSafety.safe && streak.safety != StreakSafety.oneRestDay) return null;
  final now = ref.watch(clockProvider)();
  final today = dateOnly(now);
  final at = DateTime(today.year, today.month, today.day, restDayNoteHour);
  if (!at.isAfter(now)) return null;
  final line = spotterNotificationLine(ref.watch(messageLibraryProvider).value, CompanionEvent.restDay, today, {'streak': '${streak.days}'});
  return line == null ? null : (at: at, body: line);
});
