import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/cardio/data/cardio_session_repository.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/cardio_rewards.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/plan_json.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/export/data/export_service.dart';
import 'package:spotter/features/export/domain/export_schema.dart';
import 'package:spotter/features/gamification/data/gamification_repository.dart';
import 'package:spotter/features/gamification/domain/achievements.dart';
import 'package:spotter/features/gamification/domain/streaks.dart';

PlannedSession _s(SessionType t, CardioModality m, List<StepBlock> blocks, {String? title, bool event = false, int week = 1}) =>
    PlannedSession(week: week, dayOffset: 0, weekday: 1, type: t, modality: m, blocks: blocks, why: 'x', title: title, isGoalEvent: event);

List<AchievementDef> _defs() => [
      for (final e in (jsonDecode(File('assets/achievements.json').readAsStringSync()) as Map<String, dynamic>)['achievements'] as List<dynamic>) AchievementDef.fromJson(e as Map<String, dynamic>),
    ];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('cardio XP', () {
    test('minutes × a per-zone rate, with a bonus for the goal event', () {
      expect(cardioXp({2: 30}), 210);
      expect(cardioXp({1: 10, 2: 20, 4: 10}), 10 * 4 + 20 * 7 + 10 * 13);
      expect(cardioXp({2: 30}, goalEvent: true), 210 + goalEventXp);
      expect(cardioXp(const {}), 0);
    });

    test('a typical 30–45 min cardio session earns roughly what a typical lifting session does (10 XP per working set)', () {
      // 5 min warm-up + main + 5 min cool-down, easy (Zone 2) main block.
      int session(int totalMin) => cardioXp({1: 10, 2: totalMin - 10});
      final lifting = [for (final sets in [15, 20, 25]) sets * 10]; // 150 / 200 / 250
      for (final min in [30, 35, 40, 45]) {
        final x = session(min);
        expect(x, inInclusiveRange(lifting.first, lifting.last + 50), reason: '$min min easy = $x XP vs lifting ${lifting.first}–${lifting.last}');
      }
      expect(session(30), greaterThanOrEqualTo(lifting.first));
      expect(session(45) / lifting[1], inInclusiveRange(0.8, 1.6), reason: 'neither is clearly lower');
      // A hard interval session (20 min of Zone 4 work in 40 min) earns more than an easy one of the same length.
      expect(cardioXp({1: 20, 4: 20}), greaterThan(session(40) - 40));
    });
  });

  group('cardio achievements', () {
    test('definitions load and use known types', () async {
      final defs = _defs();
      final cardio = defs.where((d) => d.category == AchievementCategory.cardio).toList();
      expect({for (final d in cardio) d.key}, containsAll(['run_10', 'run_20', 'run_30', 'first_5k', 'zone2_5', 'zone2_25', 'zone2_100', 'vo2_plus2', 'vo2_plus5', 'phase_done', 'goal_done', 'hybrid_athlete']));
      expect(defs.map((d) => d.key).toSet().length, defs.length, reason: 'unique keys');
    });

    test('thresholds: first continuous 10 / 20 / 30 min run, first 5K, Zone 2 hours 5 / 25 / 100, VO2 +2 / +5', () {
      final defs = _defs();
      const eval = AchievementEvaluator();
      Set<String> unlocked(AchievementStats s) => {for (final d in defs) if (eval.isMet(d, s)) d.key};
      final base = const AchievementStats().withCardio();
      expect(unlocked(base).where((k) => const {'run_10', 'run_20', 'run_30', 'first_5k', 'zone2_5', 'vo2_plus2', 'phase_done', 'goal_done', 'hybrid_athlete'}.contains(k)), isEmpty);
      expect(unlocked(const AchievementStats().withCardio(runMinutes: 20)), containsAll(['run_10', 'run_20']));
      expect(unlocked(const AchievementStats().withCardio(runMinutes: 20)), isNot(contains('run_30')));
      expect(unlocked(const AchievementStats().withCardio(bestKm: 5)), contains('first_5k'));
      expect(unlocked(const AchievementStats().withCardio(bestKm: 4.9)), isNot(contains('first_5k')));
      expect(unlocked(const AchievementStats().withCardio(zone2: 26)), containsAll(['zone2_5', 'zone2_25']));
      expect(unlocked(const AchievementStats().withCardio(zone2: 26)), isNot(contains('zone2_100')));
      expect(unlocked(const AchievementStats().withCardio(vo2: 2.5)), contains('vo2_plus2'));
      expect(unlocked(const AchievementStats().withCardio(vo2: 2.5)), isNot(contains('vo2_plus5')));
      expect(unlocked(const AchievementStats().withCardio(phases: 1, goals: 1)), containsAll(['phase_done', 'goal_done']));
      expect(unlocked(const AchievementStats().withCardio(hybrid: true)), contains('hybrid_athlete'));
    });

    test('longest continuous run counts only running machines and nearly-complete sessions', () {
      final run = _s(SessionType.easy, CardioModality.outdoorRun, [const StepBlock([SessionStep(StepKind.steady, 1800, 2, 'steady')])]);
      expect(longestContinuousRunMinutes(run, 100), 30);
      expect(longestContinuousRunMinutes(run, 60), 0, reason: 'not finished');
      final bike = _s(SessionType.steadyMachine, CardioModality.bike, [const StepBlock([SessionStep(StepKind.steady, 1800, 2, 'steady')])]);
      expect(longestContinuousRunMinutes(bike, 100), 0);
      final rw = _s(SessionType.runWalk, CardioModality.treadmill, [const StepBlock([SessionStep(StepKind.work, 600, 2, 'run'), SessionStep(StepKind.recovery, 60, 1, 'walk')], reps: 3)]);
      expect(longestContinuousRunMinutes(rw, 100), 10);
    });

    test('goal event distance from its title', () {
      expect(goalEventKm('Goal event: your 5K'), 5);
      expect(goalEventKm('Goal event: your 10K'), 10);
      expect(goalEventKm('Goal event: your Half marathon'), closeTo(21.0975, 1e-9));
      expect(goalEventKm(null), isNull);
    });

    test('a plan phase counts once its weeks are over and ≥ 80 % of its sessions are done', () {
      final plan = generatePlan(PlanInput(
        questionnaire: const Questionnaire(healthGoals: {HealthGoal.generalHealth}, runAbility: RunAbility.fiveTo15, equipment: Equipment(outdoor: false, bike: true)),
        level: 5,
        start: DateTime(2026, 1, 5),
      ));
      final base = plan.phases.first;
      final keys = {for (final w in plan.weeks.where((w) => w.index <= base.lastWeek)) for (final s in w.sessions) s.key};
      final after = DateTime(2026, 1, 5).add(Duration(days: 7 * base.lastWeek + 1));
      expect(phasesCompleted(phases: plan.phases, plan: plan, doneKeys: keys, today: after), 1);
      expect(phasesCompleted(phases: plan.phases, plan: plan, doneKeys: keys, today: DateTime(2026, 1, 6)), 0, reason: 'the phase is not over yet');
      expect(phasesCompleted(phases: plan.phases, plan: plan, doneKeys: const {}, today: after), 0);
    });
  });

  group('streak', () {
    test('a cardio day counts like a lifting day (same rules)', () {
      final now = DateTime(2026, 11, 9, 20);
      final lifting = [DateTime(2026, 11, 6, 18)];
      final withCardio = [...lifting, DateTime(2026, 11, 8, 7), DateTime(2026, 11, 9, 7)];
      final a = const DayStreakCalculator().compute(workoutStarts: lifting, now: now);
      final b = const DayStreakCalculator().compute(workoutStarts: withCardio, now: now);
      expect(b.days, greaterThan(a.days));
      expect(b.days, 4, reason: 'Fri lifting, Sat rest, Sun and Mon cardio');
    });
  });

  group('cardio_sessions: storage and export', () {
    test('plan JSON round trip keeps every step', () {
      final plan = generatePlan(PlanInput(
        questionnaire: const Questionnaire(healthGoals: {HealthGoal.explosiveness}, equipment: Equipment(outdoor: false, bike: true)),
        level: 5,
        start: DateTime(2026, 1, 5),
        baseReady: true,
      ));
      final s = plan.weeks.expand((w) => w.sessions).firstWhere((x) => x.isSprint);
      final back = plannedSessionFromJson(plannedSessionToJson(s));
      expect(back.type, s.type);
      expect([for (final x in back.steps) (x.kind, x.seconds, x.zone, x.label, x.byEffort, x.gateZone)], [for (final x in s.steps) (x.kind, x.seconds, x.zone, x.label, x.byEffort, x.gateZone)]);
      expect(back.load, s.load);
    });

    test('a finished session is stored, rated, rewarded once and exported in JSON and CSV', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = CardioSessionRepository(db);
      final planned = _s(SessionType.steadyMachine, CardioModality.bike, [
        const StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
        const StepBlock([SessionStep(StepKind.steady, 1200, 2, 'steady')]),
        const StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
      ]);
      final at = DateTime(2026, 11, 9, 7);
      final id = await repo.start(planned: planned, at: at);
      expect((await repo.byId(id))!.finished, isFalse);
      await repo.finish(
        id,
        end: at.add(const Duration(minutes: 30)),
        result: const SessionResult(completionPct: 100, timeInZonePct: 90, aboveZonePct: 3, avgHr: 142, maxHr: 151, hrDriftPct: 2.5, hrRecovery1m: 24, load: 50, zoneSeconds: {1: 600, 2: 1200}),
        actualModality: CardioModality.elliptical,
        rating: SessionRating.justRight,
        levels: const [LevelStretch(level: 7, avgHr: 142, minutes: 15)],
        xp: 130,
      );
      final rec = (await repo.byId(id))!;
      expect(rec.finished, isTrue);
      expect(rec.modality, CardioModality.elliptical);
      expect(rec.rating, SessionRating.justRight);
      expect(rec.zoneSeconds, {1: 600.0, 2: 1200.0});
      expect(rec.levels.single.level, 7);
      expect(rec.planned.minutes, 30);

      final gami = GamificationRepository(db);
      await gami.addXp(at: at, amount: 130, reason: 'cardio');
      expect(await gami.totalXp(), 130);

      final dir = await Directory.systemTemp.createTemp('spotter_cardio_export');
      addTearDown(() => dir.delete(recursive: true));
      final export = ExportService(db);
      final json = jsonDecode(await (await export.writeJson(dir, at)).readAsString()) as Map<String, dynamic>;
      final c = (json['cardio_sessions'] as List<dynamic>).single as Map<String, dynamic>;
      expect(c['type'], 'steadyMachine');
      expect(c['modality'], 'elliptical');
      expect(c['planned_modality'], 'bike');
      expect(c['duration_s'], 1800);
      expect(c['avg_hr_bpm'], 142);
      expect(c['rating'], 'justRight');
      expect(c['zone_seconds'], {'1': 600.0, '2': 1200.0});
      expect(c['started_at'], matches(RegExp(r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[+-]\d{2}:\d{2}$')));
      final csv = (await export.writeCsv(dir, at)).firstWhere((f) => f.path.contains('spotter-cardio-'));
      final lines = (await csv.readAsString()).split('\r\n').where((l) => l.isNotEmpty).toList();
      expect(lines.first, cardioCsvColumns.join(','));
      expect(lines.length, 2);
      expect(lines[1], contains('steadyMachine'));
      expect(lines[1], contains('elliptical'));
    });

    test('an unfinished (active) cardio session is not exported', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await CardioSessionRepository(db).start(
        planned: _s(SessionType.recovery, CardioModality.bike, [const StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')])]),
        at: DateTime(2026, 11, 9, 7),
      );
      final dir = await Directory.systemTemp.createTemp('spotter_cardio_export2');
      addTearDown(() => dir.delete(recursive: true));
      final json = jsonDecode(await (await ExportService(db).writeJson(dir, DateTime(2026, 11, 9))).readAsString()) as Map<String, dynamic>;
      expect(json['cardio_sessions'], isEmpty);
    });
  });
}
