import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../domain/effort_score.dart';
import '../domain/max_hr.dart';
import '../domain/plan_json.dart';
import '../domain/plan_models.dart';
import '../domain/session_analysis.dart';
import '../domain/session_results.dart';
import '../domain/session_score.dart';

/// A finished cardio session as the screens use it: one done with Spotter, or one an earlier version imported from Health.
class ImportedRecord {
  const ImportedRecord(this.row);
  final ImportedSession row;

  int get id => row.id;
  String get type => row.activityType;
  String get title => row.title;
  DateTime get start => row.startedAt;
  DateTime get end => row.endedAt;
  SessionRating? get rating => SessionRating.fromName(row.rating);

  /// Seconds in each zone as measured (empty without heart rate).
  Map<int, double> get zoneSeconds {
    final j = row.zoneSecondsJson;
    if (j == null || j.isEmpty) return const {};
    try {
      return {for (final e in (jsonDecode(j) as Map<String, Object?>).entries) int.parse(e.key): (e.value! as num).toDouble()};
    } catch (_) {
      return const {};
    }
  }

  /// How hard it was, 1–10, as Health gets it.
  int? get effort => cardioEffort(zoneSeconds: zoneSeconds, steps: [for (final s in planned?.steps ?? const <SessionStep>[]) (seconds: s.seconds, zone: s.zone)], seconds: row.durationSec);

  /// Done with Spotter, on the phone or the watch.
  bool get isOwn => row.origin == 'watch' || row.origin == 'phone';

  /// The session as it was planned (null for one outside a plan).
  PlannedSession? get planned {
    final j = row.plannedJson;
    if (j == null) return null;
    try {
      return plannedSessionFromJson(jsonDecode(j) as Map<String, Object?>);
    } catch (_) {
      return null;
    }
  }

  /// The stored heart-rate points, spread evenly over the session.
  List<HrSample> get heart {
    final p = [for (final x in (row.heartPoints ?? '').split(',')) ?int.tryParse(x)];
    if (p.length < 2) return const [];
    final span = end.difference(start).inMilliseconds;
    return [for (final (i, bpm) in p.indexed) if (bpm > 0) HrSample(start.add(Duration(milliseconds: (span * i / (p.length - 1)).round())), bpm.toDouble())];
  }

  int? get mainZone {
    final z = zoneSeconds;
    if (z.isEmpty) return null;
    return z.entries.reduce((a, b) => b.value > a.value ? b : a).key;
  }

  double? get mainZoneSec => mainZone == null ? null : zoneSeconds[mainZone];

  /// The stored analysis (what [analyzeSession] worked out at import time).
  SessionAnalysis get analysis {
    final z = zoneSeconds;
    final main = mainZone;
    final total = z.values.fold<double>(0, (a, b) => a + b);
    return SessionAnalysis(
      durationSec: row.durationSec,
      zoneSeconds: z,
      mainZone: main,
      mainZonePct: main == null || total <= 0 ? null : z[main]! / total * 100,
      avgHr: row.avgHr,
      maxHr: row.maxHr,
      hrDriftPct: row.hrDriftPct,
      hrRecovery1m: row.hrRecovery1m,
      load: row.load,
    );
  }

  SessionFacts get facts => SessionFacts(id: id, type: type, start: start, durationSec: row.durationSec, load: row.load, mainZone: mainZone, mainZoneSec: mainZoneSec);
}

class ImportedSessionRepository {
  ImportedSessionRepository(this._db);
  final AppDatabase _db;

  /// Stores a finished session, once: null when [row]'s id is there already.
  Future<int?> insert(ImportedSessionsCompanion row) async {
    if (await idOf(row.healthWorkoutId.value) != null) return null;
    return _db.into(_db.importedSessions).insert(row, mode: InsertMode.insertOrIgnore);
  }

  /// The row of the run or Health workout [workoutId].
  Future<int?> idOf(String workoutId) async => (await (_db.select(_db.importedSessions)..where((t) => t.healthWorkoutId.equals(workoutId))).getSingleOrNull())?.id;

  Future<void> update(int id, ImportedSessionsCompanion values) => (_db.update(_db.importedSessions)..where((t) => t.id.equals(id))).write(values);

  Future<ImportedRecord?> byId(int id) async {
    final r = await (_db.select(_db.importedSessions)..where((t) => t.id.equals(id))).getSingleOrNull();
    return r == null ? null : ImportedRecord(r);
  }

  Future<void> setXp(int id, int xp) => (_db.update(_db.importedSessions)..where((t) => t.id.equals(id))).write(ImportedSessionsCompanion(xpEarned: Value(xp)));

  Future<void> setRating(int id, SessionRating r) =>
      (_db.update(_db.importedSessions)..where((t) => t.id.equals(id))).write(ImportedSessionsCompanion(rating: Value(r.name)));

  /// Oldest first.
  Stream<List<ImportedRecord>> watchAll() => (_db.select(_db.importedSessions)..orderBy([(t) => OrderingTerm.asc(t.startedAt)])).watch().map((rows) => [for (final r in rows) ImportedRecord(r)]);

  Future<List<ImportedRecord>> all() async => [for (final r in await (_db.select(_db.importedSessions)..orderBy([(t) => OrderingTerm.asc(t.startedAt)])).get()) ImportedRecord(r)];
}
