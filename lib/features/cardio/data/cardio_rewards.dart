import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/diagnostics/error_log.dart';
import '../../../core/domain/dates.dart';
import '../../gamification/domain/streaks.dart';
import '../../store/data/store_repository.dart';
import '../../store/domain/credit_rules.dart';
import '../../gamification/domain/achievements.dart';
import '../../gamification/domain/xp.dart';
import '../../gamification/data/gamification_repository.dart';
import '../domain/cardio_rewards.dart';
import '../domain/engine_rank.dart';
import 'cardio_engine_providers.dart';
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
  const CardioAchievementStats({this.zone2Hours = 0, this.vo2Gain = 0, this.importedSessions = 0});
  final double zone2Hours, vo2Gain;
  final int importedSessions;
}

final cardioAchievementStatsProvider = FutureProvider<CardioAchievementStats>((ref) async {
  final rows = ref.watch(importedSessionsProvider).value ?? const <ImportedRecord>[];
  final now = ref.watch(clockProvider)();
  final z2 = rows.fold<double>(0, (a, r) => a + (r.zoneSeconds[2] ?? 0)) / 3600;
  // Only for people who import: lifting-only users never wait on a Health read here (the rank migration awaits these stats).
  var gain = 0.0;
  if (rows.isNotEmpty) {
    try {
      final samples = await ref.watch(cardioHealthSourceProvider).vo2Max(now.subtract(const Duration(days: 730)), now).timeout(const Duration(seconds: 3), onTimeout: () => const []);
      if (samples.length >= 2) gain = samples.last.value - samples.first.value;
    } catch (_) {}
  }
  return CardioAchievementStats(zone2Hours: z2, vo2Gain: gain < 0 ? 0 : gain, importedSessions: rows.length);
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

/// After an import: XP, new achievements, and the Engine rank-up moment. Safe to call twice (a session is rewarded once).
class CardioRewards {
  CardioRewards(this._ref);
  final Ref _ref;

  Future<RewardsOutcome> process(int id) async {
    final repo = _ref.read(importedSessionRepositoryProvider);
    final rec = await repo.byId(id);
    if (rec == null || rec.row.xpEarned > 0) return RewardsOutcome(xp: rec?.row.xpEarned ?? 0);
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
    // The listener keeps its autoDispose inputs alive while we wait, and a timeout keeps a stuck chain from blocking the import.
    final keep = _ref.listen(achievementStatsProvider, (_, _) {});
    AchievementStats? stats;
    try {
      stats = await _ref.refresh(achievementStatsProvider.future).timeout(const Duration(seconds: 8));
    } catch (_) {
      stats = null;
    } finally {
      keep.close();
    }
    final unlocked = await gami.unlockedKeys();
    final fresh = stats == null ? <AchievementDef>[] : const AchievementEvaluator().newlyUnlocked(defs, stats, unlocked);
    if (fresh.isNotEmpty) await gami.unlock(fresh.map((d) => d.key), now);

    // Credits (the store): the cardio reward (once per Health workout, re-imports never pay again), the weekly target when this
    // session completes the week, and the achievements it unlocked.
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
        ...levelUpEarns(levelFor(xpBefore).level, levelFor(xpBefore + xp).level),
        for (final a in fresh) CreditEarn(reason: CreditReason.achievement, amount: CreditRules.achievement, sourceEventId: 'achievement:${a.key}', note: a.title),
      ];
      await store.credits.award(earns, at: now);
    } catch (e, st) {
      ErrorLog.instance.recordCaught(e, st);
    }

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
