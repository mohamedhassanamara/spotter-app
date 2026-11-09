import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../domain/intensity_options.dart';
import '../domain/modality.dart';
import '../domain/plan_json.dart';
import '../domain/plan_models.dart';
import '../domain/session_results.dart';

/// A stored cardio session with its planned session decoded.
class CardioRecord {
  const CardioRecord(this.row, this.planned, {this.intensity, this.rangeBias = 0});
  final CardioSession row;
  final PlannedSession planned;

  /// The intensity option chosen before the session (stored with it).
  final Intensity? intensity;

  /// Where in the target zone the Watch alerts sat (Push harder on steady sessions).
  final double rangeBias;

  CardioModality get modality => CardioModality.fromName(row.actualModality ?? row.modality) ?? planned.modality;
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

  List<LevelStretch> get levels {
    final j = row.levelsJson;
    if (j == null) return const [];
    try {
      return [for (final x in (jsonDecode(j) as List<Object?>).cast<Map<String, Object?>>()) LevelStretch.fromJson(x)];
    } catch (_) {
      return const [];
    }
  }
  bool get finished => row.status == 'finished';
}

/// A level held on a machine for a stretch of the session (level learning).
class LevelStretch {
  const LevelStretch({required this.level, required this.avgHr, required this.minutes, this.speed, this.incline});
  final double level;
  final double avgHr;
  final double minutes;
  final double? speed;
  final double? incline;

  Map<String, Object?> toJson() => {'level': level, 'avgHr': avgHr, 'min': minutes, if (speed != null) 'speed': speed, if (incline != null) 'incline': incline};
  factory LevelStretch.fromJson(Map<String, Object?> j) => LevelStretch(
        level: (j['level']! as num).toDouble(),
        avgHr: (j['avgHr']! as num).toDouble(),
        minutes: (j['min']! as num).toDouble(),
        speed: (j['speed'] as num?)?.toDouble(),
        incline: (j['incline'] as num?)?.toDouble(),
      );
}

class CardioSessionRepository {
  CardioSessionRepository(this._db);
  final AppDatabase _db;

  CardioRecord _record(CardioSession r) {
    final j = jsonDecode(r.stepsJson) as Map<String, Object?>;
    return CardioRecord(r, plannedSessionFromJson(j), intensity: Intensity.fromName(j['intensity'] as String?), rangeBias: (j['bias'] as num?)?.toDouble() ?? 0);
  }

  Future<int> start({required PlannedSession planned, required DateTime at, String source = 'phone', String? planKey, Intensity? intensity, double rangeBias = 0}) {
    return _db.into(_db.cardioSessions).insert(CardioSessionsCompanion.insert(
          startedAt: at,
          type: planned.type.name,
          modality: planned.modality.name,
          planKey: Value(planKey ?? planned.key),
          week: Value(planned.week),
          ladderStep: Value(planned.ladderStep),
          stepsJson: Value(jsonEncode({...plannedSessionToJson(planned), if (intensity != null) 'intensity': intensity.name, if (rangeBias > 0) 'bias': rangeBias})),
          plannedSeconds: Value(planned.seconds),
          plannedLoad: Value(planned.load),
          isGoalEvent: Value(planned.isGoalEvent),
          source: Value(source),
        ));
  }

  Future<void> finish(
    int id, {
    required DateTime end,
    required SessionResult result,
    CardioModality? actualModality,
    SessionRating? rating,
    String? healthWorkoutId,
    String? source,
    List<LevelStretch> levels = const [],
    double? distanceM,
    int xp = 0,
    DateTime? startedAt,
  }) =>
      (_db.update(_db.cardioSessions)..where((t) => t.id.equals(id))).write(CardioSessionsCompanion(
        startedAt: startedAt == null ? const Value.absent() : Value(startedAt),
        endedAt: Value(end),
        status: const Value('finished'),
        actualModality: Value(actualModality?.name),
        completionPct: Value(result.completionPct),
        timeInZonePct: Value(result.timeInZonePct),
        aboveZonePct: Value(result.aboveZonePct),
        avgHr: Value(result.avgHr),
        maxHr: Value(result.maxHr),
        hrDriftPct: Value(result.hrDriftPct),
        hrRecovery1m: Value(result.hrRecovery1m),
        load: Value(result.load),
        zoneSecondsJson: Value(jsonEncode({for (final e in result.zoneSeconds.entries) '${e.key}': e.value})),
        levelsJson: Value(levels.isEmpty ? null : jsonEncode([for (final l in levels) l.toJson()])),
        rating: Value(rating?.name),
        healthWorkoutId: Value(healthWorkoutId),
        source: source == null ? const Value.absent() : Value(source),
        distanceM: Value(distanceM),
        xpEarned: Value(xp),
      ));

  Future<void> setXp(int id, int xp) => (_db.update(_db.cardioSessions)..where((t) => t.id.equals(id))).write(CardioSessionsCompanion(xpEarned: Value(xp)));

  Future<void> setRating(int id, SessionRating r) =>
      (_db.update(_db.cardioSessions)..where((t) => t.id.equals(id))).write(CardioSessionsCompanion(rating: Value(r.name)));

  Future<void> discard(int id) => (_db.delete(_db.cardioSessions)..where((t) => t.id.equals(id))).go();

  /// Unfinished sessions for the plan session [key].
  Future<List<CardioRecord>> activeForKey(String key) async =>
      [for (final r in await (_db.select(_db.cardioSessions)..where((t) => t.status.equals('active') & t.planKey.equals(key))).get()) _record(r)];

  /// Unfinished sessions that were sent before [day] (the day ended without them).
  Future<List<CardioRecord>> activeBefore(DateTime day) async =>
      [for (final r in await (_db.select(_db.cardioSessions)..where((t) => t.status.equals('active') & t.startedAt.isSmallerThanValue(day))).get()) _record(r)];

  /// Health workout ids already behind a cardio session.
  Future<Set<String>> linkedHealthIds() async =>
      {for (final r in await (_db.select(_db.cardioSessions)..where((t) => t.healthWorkoutId.isNotNull())).get()) ?r.healthWorkoutId};

  /// Plan keys of the sessions that are finished.
  Future<Set<String>> finishedKeys() async =>
      {for (final r in await (_db.select(_db.cardioSessions)..where((t) => t.status.equals('finished'))).get()) ?r.planKey};

  Future<CardioRecord?> byId(int id) async {
    final r = await (_db.select(_db.cardioSessions)..where((t) => t.id.equals(id))).getSingleOrNull();
    return r == null ? null : _record(r);
  }

  Stream<List<CardioRecord>> watchFinished() => (_db.select(_db.cardioSessions)
        ..where((t) => t.status.equals('finished'))
        ..orderBy([(t) => OrderingTerm.asc(t.startedAt)]))
      .watch()
      .map((rows) => [for (final r in rows) _record(r)]);

  Stream<CardioRecord?> watchActive() => (_db.select(_db.cardioSessions)
        ..where((t) => t.status.equals('active'))
        ..orderBy([(t) => OrderingTerm.desc(t.startedAt)])
        ..limit(1))
      .watchSingleOrNull()
      .map((r) => r == null ? null : _record(r));
}
