import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../gamification/domain/achievements.dart';
import '../../gamification/domain/streaks.dart';
import '../../gamification/data/gamification_repository.dart';
import '../domain/cardio_rewards.dart';
import '../domain/engine_rank.dart';
import 'cardio_engine_providers.dart';
import 'cardio_history_providers.dart';
import 'cardio_plan_repository.dart';
import 'cardio_providers.dart';
import 'cardio_session_repository.dart';

/// Strength Platinum or above and Engine Blaze or above.
final hybridAthleteProvider = Provider.autoDispose<bool>((ref) {
  final strength = ref.watch(ranksProvider).value?.overall?.tier.index ?? -1;
  final engine = ref.watch(engineRankProvider);
  return strength >= 4 && engine != null && engine.tier.index >= EngineTier.blaze.index;
});

/// The cardio side of the lifetime achievement stats.
class CardioAchievementStats {
  const CardioAchievementStats({this.runMinutes = 0, this.bestKm = 0, this.zone2Hours = 0, this.vo2Gain = 0, this.phases = 0, this.goals = 0});
  final double runMinutes, bestKm, zone2Hours, vo2Gain;
  final int phases, goals;
}

final cardioAchievementStatsProvider = FutureProvider<CardioAchievementStats>((ref) async {
  final rows = ref.watch(finishedCardioRecordsProvider).value ?? const <CardioRecord>[];
  final now = ref.watch(clockProvider)();
  var run = 0.0, km = 0.0, z2 = 0.0;
  var goals = 0;
  for (final r in rows) {
    final c = r.row.completionPct ?? 100;
    run = run > longestContinuousRunMinutes(r.planned, c) ? run : longestContinuousRunMinutes(r.planned, c);
    final d = (r.row.distanceM ?? 0) / 1000;
    if (d > km) km = d;
    if (r.row.isGoalEvent) {
      goals++;
      final g = goalEventKm(r.planned.title);
      if (g != null && g > km && c >= 90) km = g;
    }
    final actual = r.zoneSeconds;
    z2 += (actual.isNotEmpty ? (actual[2] ?? 0) : (r.planned.zoneMinutes[2] ?? 0) * 60 * c / 100) / 3600;
  }
  final plan = ref.watch(cardioPlanProvider);
  // Only for people using the cardio coach: lifting-only users never wait on a Health read here (the rank migration awaits these stats).
  var gain = 0.0;
  if (plan != null || rows.isNotEmpty) {
    try {
      final samples = await ref.watch(cardioHealthSourceProvider).vo2Max(now.subtract(const Duration(days: 730)), now).timeout(const Duration(seconds: 3), onTimeout: () => const []);
      if (samples.length >= 2) gain = samples.last.value - samples.first.value;
    } catch (_) {}
  }
  final phases = plan == null
      ? 0
      : phasesCompleted(phases: plan.phases, plan: plan, doneKeys: ref.watch(completedKeysProvider).keys.toSet(), today: dateOnly(now));
  return CardioAchievementStats(runMinutes: run, bestKm: km, zone2Hours: z2, vo2Gain: gain < 0 ? 0 : gain, phases: phases, goals: goals);
});

class RewardsOutcome {
  const RewardsOutcome({this.xp = 0, this.achievements = const [], this.rankUp, this.engineBefore, this.engineAfter});
  final int xp;

  /// The Engine as last shown to the user, and now (null without a VO2 max).
  final EngineRank? engineBefore;
  final EngineRank? engineAfter;
  final List<AchievementDef> achievements;

  /// (from, to) when the Engine reached a new tier or level.
  final (EngineRank, EngineRank)? rankUp;
}

/// After a cardio session: XP, new achievements, and the Engine rank-up moment. Safe to call twice (a session is rewarded once).
class CardioRewards {
  CardioRewards(this._ref);
  final Ref _ref;

  Future<RewardsOutcome> process(int id) async {
    final repo = _ref.read(cardioSessionRepositoryProvider);
    final rec = await repo.byId(id);
    if (rec == null || !rec.finished || rec.row.xpEarned > 0) return RewardsOutcome(xp: rec?.row.xpEarned ?? 0);
    final c = (rec.row.completionPct ?? 100) / 100;
    final zones = rec.zoneSeconds.isNotEmpty ? {for (final e in rec.zoneSeconds.entries) e.key: e.value / 60} : {for (final e in rec.planned.zoneMinutes.entries) e.key: e.value * c};
    final xp = cardioXp(zones, goalEvent: rec.row.isGoalEvent && c >= 0.9);
    final now = _ref.read(clockProvider)();
    final gami = _ref.read(gamificationRepositoryProvider);
    if (xp > 0) await gami.addXp(at: now, amount: xp, reason: 'cardio');
    await _ref.read(cardioSessionRepositoryProvider).setXp(id, xp);

    // Achievements (cardio stats join the lifting ones).
    final defs = await GamificationRepository.loadAchievementDefs();
    final stats = await _ref.read(achievementStatsProvider.future);
    final unlocked = await gami.unlockedKeys();
    final fresh = const AchievementEvaluator().newlyUnlocked(defs, stats, unlocked);
    if (fresh.isNotEmpty) await gami.unlock(fresh.map((d) => d.key), now);

    // The Engine: a new tier or level is a moment; a drop is quiet.
    (EngineRank, EngineRank)? up;
    EngineRank? seenRank;
    final rank = _ref.read(engineRankProvider);
    final s = _ref.read(currentCardioSettingsProvider);
    final ctl = _ref.read(cardioSettingsControllerProvider);
    if (rank != null) {
      final seen = s.engineSeenPosition;
      if (seen != null) {
        final before = engineRankFromPercentile(_percentileOf(seen));
        seenRank = before;
        if (rank.ordinal > before.ordinal) up = (before, rank);
      }
      await ctl.setEngineSeen(rank.position);
      if (s.enginePeakPosition == null || rank.position > s.enginePeakPosition!) await ctl.setEnginePeak(rank.position);
    }
    return RewardsOutcome(xp: xp, achievements: fresh, rankUp: up, engineBefore: seenRank ?? rank, engineAfter: rank);
  }

  double _percentileOf(double pos) {
    final t = (pos ~/ 3).clamp(0, 6);
    final lo = EngineRankConfig.bands[t], hi = EngineRankConfig.bands[t + 1];
    return lo + ((pos - t * 3) / 3).clamp(0.0, 1.0) * (hi - lo);
  }
}

final cardioRewardsProvider = Provider((ref) => CardioRewards(ref));

/// The day streak before and after one cardio session: a session that falls on a new day grows it.
({int before, int after}) cardioStreakChange({required Iterable<DateTime> otherStarts, required DateTime sessionStart, required DateTime now, StreakOffset? offset}) {
  const calc = DayStreakCalculator();
  final before = calc.compute(workoutStarts: otherStarts, now: now, offset: offset).days;
  final after = calc.compute(workoutStarts: [...otherStarts, sessionStart], now: now, offset: offset).days;
  return (before: before, after: after);
}
