import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../domain/session_analysis.dart';
import '../domain/session_results.dart';
import '../domain/session_score.dart';

/// An imported session as the screens use it.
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

  /// Inserts a session for the Health workout [healthWorkoutId]. Null (and nothing changes) when that workout was imported before: one import
  /// per HKWorkout UUID, ever.
  Future<int?> insert({
    required String healthWorkoutId,
    required String activityType,
    required String title,
    required DateTime start,
    required DateTime end,
    required SessionAnalysis analysis,
    required DateTime importedAt,
    double? kcal,
    double? distanceM,
    double? fallbackAvgHr,
  }) async {
    final exists = await (_db.select(_db.importedSessions)..where((t) => t.healthWorkoutId.equals(healthWorkoutId))).getSingleOrNull();
    if (exists != null) return null;
    try {
      return await _db.into(_db.importedSessions).insert(
          ImportedSessionsCompanion.insert(
            healthWorkoutId: healthWorkoutId,
            activityType: activityType,
            title: title,
            startedAt: start,
            endedAt: end,
            durationSec: analysis.durationSec,
            importedAt: importedAt,
            avgHr: Value(analysis.avgHr ?? fallbackAvgHr),
            maxHr: Value(analysis.maxHr),
            kcal: Value(kcal),
            distanceM: Value(distanceM),
            zoneSecondsJson: Value(analysis.hasHeartRate ? jsonEncode({for (final e in analysis.zoneSeconds.entries) '${e.key}': e.value}) : null),
            hrDriftPct: Value(analysis.hrDriftPct),
            hrRecovery1m: Value(analysis.hrRecovery1m),
            load: Value(analysis.load),
          ),
        );
    } catch (_) {
      // The unique UUID key caught a race: it was imported a moment ago.
      return null;
    }
  }

  Future<Set<String>> importedHealthIds() async => {for (final r in await _db.select(_db.importedSessions).get()) r.healthWorkoutId};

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
