import 'dart:convert';

/// A workout Spotter scheduled to the Watch's Workout app through WorkoutKit (the fallback when the Spotter Watch app is not installed).
class ScheduledWorkout {
  const ScheduledWorkout({required this.planId, required this.sessionKey, required this.day});
  final String planId;

  /// The planned session this was made for (`PlannedSession.key`).
  final String sessionKey;

  /// yyyy-MM-dd of the day it was scheduled for.
  final String day;

  Map<String, Object?> toJson() => {'planId': planId, 'sessionKey': sessionKey, 'day': day};
  static ScheduledWorkout? fromJson(Object? j) {
    if (j is! Map) return null;
    final p = j['planId'], k = j['sessionKey'], d = j['day'];
    return p is String && k is String && d is String ? ScheduledWorkout(planId: p, sessionKey: k, day: d) : null;
  }
}

/// The rules for what WorkoutKit leaves in the Watch's Workout app:
///  - never schedule the same session for the same day twice;
///  - when a session is finished or cancelled, its scheduled workout is removed;
///  - at launch, everything scheduled for another day than today, or for a session that is already done, is removed.
/// The ledger is the record of what was scheduled (the native side only schedules and removes by id).
class WorkoutKitLedger {
  WorkoutKitLedger([Iterable<ScheduledWorkout> entries = const []]) : entries = List.of(entries);

  final List<ScheduledWorkout> entries;

  static String dayKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Whether [sessionKey] still needs scheduling for [day] (false when it is already there).
  bool shouldSchedule(String sessionKey, String day) => !entries.any((e) => e.sessionKey == sessionKey && e.day == day);

  void add(ScheduledWorkout w) {
    entries.removeWhere((e) => e.sessionKey == w.sessionKey && e.day == w.day);
    entries.add(w);
  }

  /// The plan ids to remove now that [sessionKey] is finished or cancelled; they leave the ledger.
  List<String> takeForSession(String sessionKey) {
    final gone = [for (final e in entries) if (e.sessionKey == sessionKey) e.planId];
    entries.removeWhere((e) => e.sessionKey == sessionKey);
    return gone;
  }

  /// The plan ids that are stale at launch: for another day than [today], or for a session in [doneKeys]; they leave the ledger.
  List<String> takeStale(String today, {Set<String> doneKeys = const {}}) {
    final stale = [for (final e in entries) if (e.day != today || doneKeys.contains(e.sessionKey)) e];
    entries.removeWhere(stale.contains);
    return [for (final e in stale) e.planId];
  }

  String encode() => jsonEncode([for (final e in entries) e.toJson()]);

  static WorkoutKitLedger decode(String? s) {
    if (s == null || s.isEmpty) return WorkoutKitLedger();
    try {
      final list = jsonDecode(s);
      if (list is! List) return WorkoutKitLedger();
      return WorkoutKitLedger([for (final j in list) ?ScheduledWorkout.fromJson(j)]);
    } catch (_) {
      return WorkoutKitLedger();
    }
  }
}
