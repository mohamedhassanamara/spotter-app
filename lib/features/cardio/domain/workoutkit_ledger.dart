import 'dart:convert';

/// A workout Spotter scheduled to the Watch's Workout app through WorkoutKit.
class ScheduledWorkout {
  const ScheduledWorkout({required this.planId, required this.sessionKey, required this.day, this.recordId, this.modality = '', this.startedAtMs, this.intensity = ''});
  final String planId;

  /// The planned session this was made for (`PlannedSession.key`).
  final String sessionKey;

  /// yyyy-MM-dd of the day it was scheduled for.
  final String day;

  /// The stored session (cardio_sessions.id) once the person went on, and what it is (machine name, scheduled-at time, option).
  final int? recordId;
  final String modality;
  final int? startedAtMs;
  final String intensity;

  ScheduledWorkout withRecord(int id, DateTime startedAt) =>
      ScheduledWorkout(planId: planId, sessionKey: sessionKey, day: day, recordId: id, modality: modality, startedAtMs: startedAt.millisecondsSinceEpoch, intensity: intensity);

  Map<String, Object?> toJson() => {'planId': planId, 'sessionKey': sessionKey, 'day': day, if (recordId != null) 'record': recordId, 'modality': modality, if (startedAtMs != null) 'at': startedAtMs, 'intensity': intensity};
  static ScheduledWorkout? fromJson(Object? j) {
    if (j is! Map) return null;
    final p = j['planId'], k = j['sessionKey'], d = j['day'];
    if (p is! String || k is! String || d is! String) return null;
    return ScheduledWorkout(planId: p, sessionKey: k, day: d, recordId: (j['record'] as num?)?.toInt(), modality: j['modality'] as String? ?? '', startedAtMs: (j['at'] as num?)?.toInt(), intensity: j['intensity'] as String? ?? '');
  }
}

/// The rules for what WorkoutKit leaves in the Watch's Workout app:
///  - one scheduled workout per planned session: scheduling it again (same session, another intensity or machine) replaces the old one;
///  - when a session is finished, discarded or its Apple Workout appeared in Health, its scheduled workout is removed;
///  - at every launch everything stale goes: another day than today, a session already done, duplicates, and anything the ledger does not know.
/// The ledger is Spotter's record of what it scheduled (the native side only schedules and removes by id).
class WorkoutKitLedger {
  WorkoutKitLedger([Iterable<ScheduledWorkout> entries = const []]) : entries = List.of(entries);

  final List<ScheduledWorkout> entries;

  static String dayKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  /// Records [w] and returns the plan ids it replaces (same session, any day): they must be removed from the Watch.
  List<String> replace(ScheduledWorkout w) {
    final old = [for (final e in entries) if (e.sessionKey == w.sessionKey) e.planId];
    entries.removeWhere((e) => e.sessionKey == w.sessionKey);
    entries.add(w);
    return old;
  }

  ScheduledWorkout? forSession(String sessionKey) => entries.where((e) => e.sessionKey == sessionKey).firstOrNull;
  ScheduledWorkout? forRecord(int id) => entries.where((e) => e.recordId == id).firstOrNull;

  /// The plan ids to remove now that [sessionKey] is finished or cancelled; they leave the ledger.
  List<String> takeForSession(String sessionKey) {
    final gone = [for (final e in entries) if (e.sessionKey == sessionKey) e.planId];
    entries.removeWhere((e) => e.sessionKey == sessionKey);
    return gone;
  }

  /// The plan ids that are stale at launch; they leave the ledger. Stale: for another day than [today], for a session in [doneKeys],
  /// or a duplicate of a newer entry for the same session.
  List<String> takeStale(String today, {Set<String> doneKeys = const {}}) {
    final stale = <ScheduledWorkout>[];
    final seen = <String>{};
    for (final e in entries.reversed) {
      if (e.day != today || doneKeys.contains(e.sessionKey) || !seen.add(e.sessionKey)) stale.add(e);
    }
    entries.removeWhere(stale.contains);
    return [for (final e in stale) e.planId];
  }

  /// Ids on the Watch that the ledger does not know (left over from a crash or an older version): Spotter's own, so they go too.
  List<String> unknown(Iterable<String> scheduledIds) {
    final known = {for (final e in entries) e.planId};
    return [for (final id in scheduledIds) if (!known.contains(id)) id];
  }

  /// Entries whose workout is no longer on the Watch (the person deleted it by hand): dropped without a word.
  void forget(Iterable<String> missingIds) {
    final m = missingIds.toSet();
    entries.removeWhere((e) => m.contains(e.planId));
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
