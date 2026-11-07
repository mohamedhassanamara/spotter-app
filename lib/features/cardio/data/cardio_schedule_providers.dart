import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/dates.dart';
import '../../../core/providers.dart';
import '../domain/schedule.dart';
import 'cardio_plan_repository.dart';

/// Every planned session on its real date.
final scheduledSessionsProvider = Provider<List<ScheduledSession>>((ref) {
  final plan = ref.watch(cardioPlanProvider);
  return plan == null ? const [] : nominalSchedule(plan);
});

/// Lifting days the app expects in the coming days (Phase 3).
final predictedLiftsProvider = Provider<List<PredictedLift>>((ref) => const []);

/// The session scheduled for today, if any.
final todaySessionProvider = Provider<ScheduledSession?>((ref) {
  final today = dateOnly(ref.watch(clockProvider)());
  for (final s in ref.watch(scheduledSessionsProvider)) {
    if (s.date == today) return s;
  }
  return null;
});

/// Today and the next six days.
final weekAheadProvider = Provider<List<ScheduledSession>>((ref) {
  final today = dateOnly(ref.watch(clockProvider)());
  final end = today.add(const Duration(days: 7));
  return [
    for (final s in ref.watch(scheduledSessionsProvider))
      if (!s.date.isBefore(today) && s.date.isBefore(end)) s,
  ]..sort((a, b) => a.date.compareTo(b.date));
});
