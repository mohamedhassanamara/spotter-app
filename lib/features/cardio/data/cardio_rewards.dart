import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/diagnostics/error_log.dart';
import '../../../core/domain/dates.dart';
import '../../gamification/domain/streaks.dart';
import '../../gamification/data/streak_service.dart';
import '../../store/data/credits_repository.dart';
import '../../store/data/store_repository.dart';
import '../../store/domain/credit_rules.dart';
import '../../gamification/domain/achievements.dart';
import '../../gamification/domain/xp.dart' show levelFor;
import '../../gamification/data/gamification_repository.dart';
import '../domain/cardio_rewards.dart';
import '../domain/engine_rank.dart';
import '../domain/schedule.dart';
import 'cardio_engine_providers.dart';
import 'cardio_plan.dart';
import 'cardio_providers.dart';
import 'imported_providers.dart';
import 'imported_session_repository.dart';

/// Strength Platinum or above and Engine Blaze or above.
final hybridAthleteProvider = Provider.autoDispose<bool>((ref) {
  final strength = ref.watch(ranksProvider).value?.overall?.tier.index ?? -1;
  final engine = ref.watch(engineRankProvider);
  return strength >= 4 && engine != null && engine.tier.index >= EngineTier.blaze.index;
});

/// The cardio side of the lifetime achievement stats.
class CardioAchievementStats {
  const CardioAchievementStats({this.zone2Hours = 0, this.vo2Gain = 0, this.importedSessions = 0, this.planSessions = 0, this.planWeeks = 0, this.plansDone = 0});
  final double zone2Hours, vo2Gain;

  /// Every cardio session: done with Spotter, or imported by an earlier version.
  final int importedSessions;

  /// Sessions done of a plan, whole weeks of one, and plans done to the end.
  final int planSessions, planWeeks, plansDone;
}

final cardioAchievementStatsProvider = FutureProvider<CardioAchievementStats>((ref) async {
  final rows = ref.watch(importedSessionsProvider).value ?? const <ImportedRecord>[];
  final now = ref.watch(clockProvider)();
  final z2 = rows.fold<double>(0, (a, r) => a + (r.zoneSeconds[2] ?? 0)) / 3600;
  // Only for people who do cardio: lifting-only users never wait on a Health read here (the rank migration awaits these stats).
  var gain = 0.0;
  if (rows.isNotEmpty) {
    try {
      final samples = await ref.watch(cardioHealthSourceProvider).vo2Max(now.subtract(const Duration(days: 730)), now).timeout(const Duration(seconds: 3), onTimeout: () => const []);
      if (samples.length >= 2) gain = samples.last.value - samples.first.value;
    } catch (_) {}
  }
  final marks = await PlanMarks.read(ref.watch(databaseProvider));
  return CardioAchievementStats(
    zone2Hours: z2,
    vo2Gain: gain < 0 ? 0 : gain,
    importedSessions: rows.where((r) => !cutShort(r)).length,
    planSessions: rows.where((r) => r.row.planKey != null && (r.row.completionPct ?? 0) >= doneFromPct).length,
    planWeeks: marks.weeks.length,
    plansDone: marks.plans.length,
  );
});

/// The weeks and plans done to the end. Kept as facts, because a plan can be replaced later and its weeks are then gone.
class PlanMarks {
  const PlanMarks(this.weeks, this.plans);
  final Set<String> weeks, plans;
  static const setting = 'cardio_plan_marks';

  static Future<PlanMarks> read(AppDatabase db) async {
    try {
      final j = jsonDecode(await db.getSetting(setting) ?? '{}') as Map<String, Object?>;
      Set<String> set(String k) => {...(j[k] as List<Object?>? ?? const []).whereType<String>()};
      return PlanMarks(set('w'), set('p'));
    } catch (_) {
      return const PlanMarks({}, {});
    }
  }

  Future<void> save(AppDatabase db) => db.putSetting(setting, jsonEncode({'w': [...weeks], 'p': [...plans]}));
}

/// What a finished session did for the plan.
class PlanStep {
  const PlanStep({required this.week, required this.weeks, required this.weekDone, required this.weekPlanned, required this.done, required this.planned, this.weekComplete = false, this.planComplete = false});
  final int week, weeks, weekDone, weekPlanned, done, planned;

  /// This session was the last one missing of its week, or it ended the plan.
  final bool weekComplete, planComplete;

  /// A plan counts as done when its last session is, with three in four of all.
  static const enough = 0.75;
}

/// Everything a finished session earned, for the screens after it.
class CardioSummary {
  const CardioSummary({
    required this.id,
    this.xp = 0,
    this.xpBefore = 0,
    this.levelBefore = 1,
    this.levelAfter = 1,
    this.streakBefore = 0,
    this.streakAfter = 0,
    this.achievements = const [],
    this.credits = const [],
    this.plan,
    this.rankUp,
    this.engineAfter,
  });
  final int id, xp, xpBefore, levelBefore, levelAfter, streakBefore, streakAfter;
  final List<AchievementDef> achievements;
  final List<PaidCredit> credits;
  final PlanStep? plan;

  /// (from, to) when the Engine reached a new tier or level.
  final (EngineRank, EngineRank)? rankUp;
  final EngineRank? engineAfter;
}

final lastCardioSummaryProvider = NotifierProvider<LastCardioSummary, CardioSummary?>(LastCardioSummary.new);

class LastCardioSummary extends Notifier<CardioSummary?> {
  @override
  CardioSummary? build() => null;
  void set(CardioSummary? s) => state = s;
}

/// After a session: XP, new achievements, credits, the plan's progress and the Engine rank-up. Safe to call twice (a session is rewarded once).
class CardioRewards {
  CardioRewards(this._ref);
  final Ref _ref;

  Future<PlanStep?> _planStep(ImportedRecord rec) async {
    final db = _ref.read(databaseProvider), spec = await _ref.read(cardioPlanSpecProvider.future), plan = _ref.read(cardioPlanProvider);
    if (spec == null || plan == null || rec.row.planId != spec.id || rec.row.planKey == null) return null;
    final rows = await _ref.read(importedSessionRepositoryProvider).all();
    final all = scheduleSessions(
      plan,
      today: dateOnly(rec.end),
      created: spec.created,
      completed: {for (final r in rows) if (r.row.planId == spec.id && r.row.planKey != null && (r.row.completionPct ?? 0) >= doneFromPct) r.row.planKey!: r.start},
    );
    final mine = all.where((s) => s.session.key == rec.row.planKey).firstOrNull;
    if (mine == null) return null;
    final week = [for (final s in all) if (s.session.week == mine.session.week) s], done = all.where((s) => s.done).length;
    final marks = await PlanMarks.read(db);
    final weekKey = '${spec.id}:${mine.session.week}', full = week.every((s) => s.done);
    final ended = mine.done && mine.session.key == all.last.session.key && done >= all.length * PlanStep.enough;
    final newWeek = full && !marks.weeks.contains(weekKey), newPlan = ended && !marks.plans.contains(spec.id);
    if (newWeek || newPlan) await PlanMarks({...marks.weeks, if (newWeek) weekKey}, {...marks.plans, if (newPlan) spec.id}).save(db);
    return PlanStep(
      week: mine.session.week,
      weeks: plan.weeks.length,
      weekDone: week.where((s) => s.done).length,
      weekPlanned: week.length,
      done: done,
      planned: all.length,
      weekComplete: newWeek,
      planComplete: newPlan,
    );
  }

  /// Null when there is no such session.
  Future<CardioSummary?> process(int id) async {
    final repo = _ref.read(importedSessionRepositoryProvider);
    final rec = await repo.byId(id);
    if (rec == null) return null;
    if (rec.row.xpEarned > 0) return CardioSummary(id: id, xp: rec.row.xpEarned);
    final plan = await _planStep(rec);
    final zones = rec.zoneSeconds.isNotEmpty ? {for (final e in rec.zoneSeconds.entries) e.key: e.value / 60} : assumedZoneMinutes(rec.row.durationSec);
    final xp = cardioXp(zones);
    final now = _ref.read(clockProvider)();
    final gami = _ref.read(gamificationRepositoryProvider);
    final xpBefore = await gami.totalXp();
    if (xp > 0) await gami.addXp(at: now, amount: xp, reason: 'cardio');
    await repo.setXp(id, xp);

    // Achievements (cardio stats join the lifting ones).
    final defs = await GamificationRepository.loadAchievementDefs();
    // Refresh (the imported-session stream just changed under it) and never wait forever: a missed achievement is unlocked by the next one.
    // The listener keeps its autoDispose inputs alive while we wait, and a timeout keeps a stuck chain from holding up the rest.
    final keep = _ref.listen(achievementStatsProvider, (_, _) {});
    AchievementStats? stats;
    try {
      _ref.invalidate(cardioAchievementStatsProvider);
      stats = await _ref.refresh(achievementStatsProvider.future).timeout(const Duration(seconds: 8));
    } catch (_) {
      stats = null;
    } finally {
      keep.close();
    }
    final unlocked = await gami.unlockedKeys();
    final fresh = stats == null ? <AchievementDef>[] : const AchievementEvaluator().newlyUnlocked(defs, stats, unlocked);
    if (fresh.isNotEmpty) await gami.unlock(fresh.map((d) => d.key), now);

    // Credits (the store): the cardio reward (once per session), the weekly target when this
    // session completes the week, and the achievements it unlocked.
    var paid = const <PaidCredit>[];
    var before = 0, after = 0;
    try {
      final db = _ref.read(databaseProvider);
      final store = StoreRepository(db);
      final history = await _ref.read(historyProvider.future);
      final week = weekStart(dateOnly(rec.row.startedAt));
      bool inWeek(DateTime t) => !t.isBefore(week) && t.isBefore(addDays(week, 7));
      final importedRows = await db.select(db.importedSessions).get();
      final imported = [for (final r in importedRows) r.startedAt];
      final day = dateOnly(rec.row.startedAt);
      final month = DateTime(day.year, day.month);
      bool inMonth(DateTime t) => !t.isBefore(month) && t.isBefore(DateTime(day.year, day.month + 1));
      final earns = [
        ...const CreditCalculator().forCardio(
          healthWorkoutId: rec.row.healthWorkoutId,
          title: rec.row.title,
          minutes: rec.row.durationSec ~/ 60,
          workoutsThisWeek: streakWorkoutStarts(history).where(inWeek).length + imported.where(inWeek).length,
          weeklyTargetWorkouts: await store.weeklyTarget(),
          weekKey: dayKey(week),
          cardioMinutesThisWeek: importedRows.where((r) => inWeek(r.startedAt)).fold<int>(0, (a, r) => a + r.durationSec ~/ 60),
          workoutsThisMonth: streakWorkoutStarts(history).where(inMonth).length + imported.where(inMonth).length,
          monthKey: '${day.year}-${day.month.toString().padLeft(2, '0')}',
        ),
        // Level checkpoints and achievements are claimed by hand (Profile), not paid here.
      ];
      paid = await store.credits.award(earns, at: now);
      final streaks = StreakService(db);
      before = (await streaks.compute(history, now, without: id)).days;
      after = (await streaks.compute(history, now)).days;
    } catch (e, st) {
      ErrorLog.instance.recordCaught(e, st);
    }

    // The Engine: a new tier or level is a moment; a drop is quiet.
    (EngineRank, EngineRank)? up;
    final rank = _ref.read(engineRankProvider);
    final s = _ref.read(currentCardioSettingsProvider);
    final ctl = _ref.read(cardioSettingsControllerProvider);
    if (rank != null) {
      final seen = s.engineSeenPosition;
      if (seen != null) {
        final before = engineRankFromPercentile(_percentileOf(seen));
        if (rank.ordinal > before.ordinal) up = (before, rank);
      }
      await ctl.setEngineSeen(rank.position);
      if (s.enginePeakPosition == null || rank.position > s.enginePeakPosition!) await ctl.setEnginePeak(rank.position);
    }
    return CardioSummary(
      id: id,
      xp: xp,
      xpBefore: xpBefore,
      levelBefore: levelFor(xpBefore).level,
      levelAfter: levelFor(xpBefore + xp).level,
      streakBefore: before,
      streakAfter: after,
      achievements: fresh,
      credits: paid,
      plan: plan,
      rankUp: up,
      engineAfter: rank,
    );
  }

  double _percentileOf(double pos) {
    final t = (pos ~/ 3).clamp(0, 6);
    final lo = EngineRankConfig.bands[t], hi = EngineRankConfig.bands[t + 1];
    return lo + ((pos - t * 3) / 3).clamp(0.0, 1.0) * (hi - lo);
  }
}

final cardioRewardsProvider = Provider((ref) => CardioRewards(ref));
