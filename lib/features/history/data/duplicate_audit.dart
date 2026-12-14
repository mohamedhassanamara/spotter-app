import '../../../core/db/database.dart';

/// A finished lifting workout as the audit sees it.
class WorkoutSpan {
  const WorkoutSpan({required this.id, required this.name, required this.start, required this.end, required this.source, this.fromHealth = false, this.xp = 0});
  final int id;
  final String name;
  final DateTime start;
  final DateTime end;

  /// app | liftoff | logged | watch
  final String source;

  /// Created from, or linked to, an Apple Health workout (by the removed Health linking).
  final bool fromHealth;
  final int xp;
}

class DuplicateAudit {
  const DuplicateAudit({required this.overlapping, required this.fromHealth});

  /// Groups of workouts on the same calendar day whose times overlap.
  final List<List<WorkoutSpan>> overlapping;

  /// Workouts that were created from or linked to a Health workout.
  final List<WorkoutSpan> fromHealth;

  bool get isEmpty => overlapping.isEmpty && fromHealth.isEmpty;
}

bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Workouts that look like the same session recorded twice: same calendar day and overlapping times, or created from Health. Nothing is deleted.
DuplicateAudit auditWorkouts(List<WorkoutSpan> all) {
  final sorted = [...all]..sort((a, b) => a.start.compareTo(b.start));
  final groups = <List<WorkoutSpan>>[];
  final used = <int>{};
  for (var i = 0; i < sorted.length; i++) {
    if (used.contains(sorted[i].id)) continue;
    final group = <WorkoutSpan>[sorted[i]];
    for (var j = i + 1; j < sorted.length; j++) {
      final b = sorted[j];
      if (used.contains(b.id)) continue;
      if (group.any((a) => _sameDay(a.start, b.start) && a.start.isBefore(b.end) && b.start.isBefore(a.end))) group.add(b);
    }
    if (group.length > 1) {
      used.addAll(group.map((g) => g.id));
      groups.add(group);
    }
  }
  return DuplicateAudit(overlapping: groups, fromHealth: [for (final w in sorted) if (w.fromHealth) w]);
}

/// Reads the finished sessions of [db] and audits them.
Future<DuplicateAudit> auditDatabase(AppDatabase db) async {
  final rows = await (db.select(db.sessions)..where((t) => t.status.equals('finished'))).get();
  final settings = {for (final r in await db.select(db.appSettings).get()) r.key};
  return auditWorkouts([
    for (final r in rows)
      WorkoutSpan(
        id: r.id,
        name: r.name,
        start: r.startedAt,
        end: r.endedAt ?? r.startedAt,
        source: r.source,
        fromHealth: r.source == 'watch' || settings.contains('session_health:${r.id}'),
        xp: r.xpEarned,
      ),
  ]);
}
