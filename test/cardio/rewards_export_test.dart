import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/cardio/data/imported_session_repository.dart';
import 'package:spotter/features/cardio/domain/cardio_rewards.dart';
import 'package:spotter/features/cardio/domain/session_analysis.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/export/data/export_service.dart';
import 'package:spotter/features/export/domain/export_schema.dart';
import 'package:spotter/features/gamification/data/gamification_repository.dart';
import 'package:spotter/features/gamification/domain/achievements.dart';
import '../support/fake_cardio.dart';

List<AchievementDef> _defs() => [
      for (final e in (jsonDecode(File('assets/achievements.json').readAsStringSync()) as Map<String, dynamic>)['achievements'] as List<dynamic>) AchievementDef.fromJson(e as Map<String, dynamic>),
    ];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('cardio XP', () {
    test('minutes × a per-zone rate', () {
      expect(cardioXp({2: 30}), 210);
      expect(cardioXp({1: 10, 2: 20, 4: 10}), 10 * 4 + 20 * 7 + 10 * 13);
      expect(cardioXp(const {}), 0);
    });

    test('no heart rate: rewarded as Zone 2', () {
      expect(cardioXp(assumedZoneMinutes(30 * 60)), 210);
    });
  });

  group('cardio achievements', () {
    test('those of the plan, of sessions, of Zone 2 and of VO2 max are there, with unique keys', () {
      final defs = _defs();
      final keys = {for (final d in defs.where((d) => d.category == AchievementCategory.cardio)) d.key};
      expect(keys, {'first_import', 'imports_10', 'imports_25', 'imports_100', 'zone2_5', 'zone2_25', 'zone2_100', 'vo2_plus2', 'vo2_plus5', 'hybrid_athlete',
        'plan_sessions_10', 'plan_sessions_30', 'plan_sessions_75', 'plan_week_1', 'plan_weeks_4', 'plan_weeks_8', 'plan_weeks_16', 'plan_done'});
      expect(defs.map((d) => d.key).toSet().length, defs.length);
    });

    test('thresholds: first import, 10 / 25 / 100 sessions, Zone 2 hours 5 / 25 / 100, VO2 +2 / +5, Hybrid Athlete', () {
      final defs = _defs();
      const eval = AchievementEvaluator();
      Set<String> unlocked(AchievementStats s) => {for (final d in defs) if (eval.isMet(d, s)) d.key};
      const cardio = {'first_import', 'imports_10', 'imports_25', 'imports_100', 'zone2_5', 'zone2_25', 'zone2_100', 'vo2_plus2', 'vo2_plus5', 'hybrid_athlete'};
      expect(unlocked(const AchievementStats().withCardio()).where(cardio.contains), isEmpty);
      expect(unlocked(const AchievementStats().withCardio(imported: 1)), contains('first_import'));
      expect(unlocked(const AchievementStats().withCardio(imported: 26)), containsAll(['imports_10', 'imports_25']));
      expect(unlocked(const AchievementStats().withCardio(imported: 26)), isNot(contains('imports_100')));
      expect(unlocked(const AchievementStats().withCardio(zone2: 26)), containsAll(['zone2_5', 'zone2_25']));
      expect(unlocked(const AchievementStats().withCardio(zone2: 26)), isNot(contains('zone2_100')));
      expect(unlocked(const AchievementStats().withCardio(vo2: 2.5)), contains('vo2_plus2'));
      expect(unlocked(const AchievementStats().withCardio(vo2: 2.5)), isNot(contains('vo2_plus5')));
      expect(unlocked(const AchievementStats().withCardio(hybrid: true)), contains('hybrid_athlete'));
    });
  });

  group('imported sessions: storage and export', () {
    SessionAnalysis analysis() => const SessionAnalysis(
          durationSec: 1800,
          zoneSeconds: {1: 600, 2: 1200},
          mainZone: 2,
          mainZonePct: 66.7,
          avgHr: 142,
          maxHr: 151,
          hrDriftPct: 2.5,
          hrRecovery1m: 24,
          load: 50,
        );

    test('one row per Health UUID; stored, rated, exported in JSON and CSV', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = ImportedSessionRepository(db);
      final at = DateTime(2026, 11, 9, 7);
      final id = await repo.insertImported(healthWorkoutId: 'uuid-1', activityType: 'cycling', title: 'Cycling', start: at, end: at.add(const Duration(minutes: 30)), analysis: analysis(), importedAt: at, kcal: 310);
      expect(id, isNotNull);
      expect(await repo.insertImported(healthWorkoutId: 'uuid-1', activityType: 'cycling', title: 'Cycling', start: at, end: at.add(const Duration(minutes: 30)), analysis: analysis(), importedAt: at), isNull, reason: 'idempotent');
      await repo.setRating(id!, SessionRating.justRight);
      final rec = (await repo.byId(id))!;
      expect(rec.rating, SessionRating.justRight);
      expect(rec.zoneSeconds, {1: 600.0, 2: 1200.0});
      expect(rec.mainZone, 2);
      expect(rec.analysis.mainZonePct, closeTo(66.7, 0.1));

      final gami = GamificationRepository(db);
      await gami.addXp(at: at, amount: 130, reason: 'cardio');
      expect(await gami.totalXp(), 130);

      final dir = await Directory.systemTemp.createTemp('spotter_cardio_export');
      addTearDown(() => dir.delete(recursive: true));
      final export = ExportService(db);
      final json = jsonDecode(await (await export.writeJson(dir, at)).readAsString()) as Map<String, dynamic>;
      final c = (json['cardio_sessions'] as List<dynamic>).single as Map<String, dynamic>;
      expect(c['health_workout_id'], 'uuid-1');
      expect(c['activity_type'], 'cycling');
      expect(c['duration_s'], 1800);
      expect(c['avg_hr_bpm'], 142);
      expect(c['kcal'], 310);
      expect(c['rating'], 'justRight');
      expect(c['zone_seconds'], {'1': 600.0, '2': 1200.0});
      expect(c['started_at'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[+-]\d{2}:\d{2}$')));
      final csv = (await export.writeCsv(dir, at)).firstWhere((f) => f.path.contains('spotter-cardio-'));
      final lines = (await csv.readAsString()).split('\r\n').where((l) => l.isNotEmpty).toList();
      expect(lines.first, cardioCsvColumns.join(','));
      expect(lines.length, 2);
      expect(lines[1], contains('uuid-1'));
    });
  });
}
