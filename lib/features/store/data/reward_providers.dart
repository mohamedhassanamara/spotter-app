import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../gamification/domain/achievement_tracks.dart';
import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/dates.dart';
import '../../../core/theme/theme_registry.dart';
import '../../gamification/domain/achievements.dart';
import '../../gamification/domain/stats.dart' show findPrs;
import '../../gamification/domain/streaks.dart';
import '../domain/credit_rules.dart';
import '../domain/daily_tasks.dart';
import '../../cardio/data/imported_providers.dart';
import '../domain/rewards.dart';
import '../domain/seasons.dart';
import '../domain/store_catalog.dart';
import 'claims_repository.dart';
import 'daily_task_log.dart';
import 'store_keys.dart';
import 'store_providers.dart';
import 'store_repository.dart';

final claimsRepositoryProvider = Provider((ref) => ClaimsRepository(ref.watch(databaseProvider)));
final claimedProvider = StreamProvider<Set<String>>((ref) => ref.watch(claimsRepositoryProvider).watchClaimed());
final inventoryProvider = StreamProvider<List<InventoryItem>>((ref) => ref.watch(claimsRepositoryProvider).watchInventory());
final _dailyLogProvider = StreamProvider<Map<String, Set<DailyTaskKind>>>((ref) => DailyTaskLog(ref.watch(databaseProvider)).watch());

/// Today's tasks done by today's workouts, read from the history: a workout finished before a rule changed still counts.
final _dailyDoneFromHistoryProvider = FutureProvider<Set<DailyTaskKind>>((ref) async {
  final day = parseDayKey(ref.watch(todayKeyProvider));
  final history = await ref.watch(historyProvider.future);
  final bwIds = await ref.watch(bodyweightLoadedIdsProvider.future);
  final bw = ref.watch(latestBodyWeightProvider).value?.kg ?? 0;
  return dailyTasksDoneOn(history, day, prs: findPrs(history, bodyweightLoaded: bwIds, bodyweight: bw));
});

/// Live earn rows by source id (rewards that paid by themselves before claiming existed count as claimed).
final _paidSourcesProvider = Provider<Set<String>>((ref) {
  final rows = ref.watch(ledgerProvider).value ?? const <CreditLedgerData>[];
  final reversed = {for (final r in rows) if (r.reversesId != null) r.reversesId};
  return {for (final r in rows) if ((r.kind == 'earn' || r.kind == 'grant') && r.sourceEventId != null && !reversed.contains(r.id)) r.sourceEventId!};
});

bool _isClaimed(Ref ref, String key, {String? legacy}) {
  final claimed = ref.watch(claimedProvider).value ?? const <String>{};
  final paid = ref.watch(_paidSourcesProvider);
  return claimed.contains(key) || paid.contains(key) || (legacy != null && paid.contains(legacy));
}

/// The Celestial Spotter (Blessing) is worn.
final _blessedProvider = Provider<bool>((ref) {
  final skin = (ref.watch(equippedCosmeticsProvider).value ?? const {})[CosmeticSlot.skin];
  return StoreCatalog.perkOf(skin) == MascotPerk.blessing;
});

// ───────────────────────────── Daily tasks ─────────────────────────────

class DailyTaskState {
  const DailyTaskState(this.kind, {required this.done, required this.claimed, this.blessed = false});
  final DailyTaskKind kind;
  final bool done, claimed;

  /// The Celestial Spotter is worn: +50%.
  final bool blessed;
  bool get claimable => done && !claimed;
  RewardBundle get reward => blessed ? blessedReward(dailyTaskReward(kind)) : dailyTaskReward(kind);
}

/// Today's three tasks: done once a workout did them, then claimed by hand.
final dailyTasksProvider = Provider<List<DailyTaskState>>((ref) {
  final key = ref.watch(todayKeyProvider);
  final day = parseDayKey(key);
  final done = {...?ref.watch(_dailyLogProvider).value?[key], ...?ref.watch(_dailyDoneFromHistoryProvider).value};
  final blessed = ref.watch(_blessedProvider);
  return [
    for (final k in dailyTasksFor(day))
      () {
        final claimed = _isClaimed(ref, dailyClaimKey(key, k));
        return DailyTaskState(k, done: done.contains(k) || claimed, claimed: claimed, blessed: blessed);
      }(),
  ];
});

// ───────────────────────────── Weekly challenges ─────────────────────────────

class QuestClaimState {
  const QuestClaimState(this.q, {required this.claimed, this.blessed = false});
  final QuestProgress q;
  final bool claimed, blessed;
  QuestDifficulty get difficulty => questDifficulty(q.quest.def);
  RewardBundle get reward => blessed ? blessedReward(difficulty.reward) : difficulty.reward;
  bool get claimable => q.done && !claimed;
}

final questClaimsProvider = Provider<List<QuestClaimState>?>((ref) {
  final list = ref.watch(questsProvider).value;
  if (list == null) return null;
  final blessed = ref.watch(_blessedProvider);
  return [
    for (final q in list)
      QuestClaimState(q, claimed: _isClaimed(ref, questClaimKey(q.quest.row.id), legacy: legacyQuestSource(q.quest.row.id)), blessed: blessed),
  ];
});

// ───────────────────────────── Achievements ─────────────────────────────

class AchievementClaim {
  const AchievementClaim({required this.credits, required this.alreadyPaid, required this.claimed});
  final int credits, alreadyPaid;
  final bool claimed;

  /// What claiming pays now: an achievement that paid the old flat amount tops up to its new one.
  int get due => claimed ? 0 : (credits - alreadyPaid).clamp(0, credits);
}

/// Achievement key → its claim. Unlocked achievements only.
final achievementClaimsProvider = Provider<Map<String, AchievementClaim>>((ref) {
  final list = ref.watch(achievementsProvider).value ?? const <AchievementState>[];
  final claimed = ref.watch(claimedProvider).value ?? const <String>{};
  final rows = ref.watch(ledgerProvider).value ?? const <CreditLedgerData>[];
  final reversed = {for (final r in rows) if (r.reversesId != null) r.reversesId};
  final paid = <String, int>{};
  for (final r in rows) {
    if (r.kind == 'earn' && r.sourceEventId != null && r.sourceEventId!.startsWith('achievement:') && !reversed.contains(r.id)) {
      paid[r.sourceEventId!] = (paid[r.sourceEventId!] ?? 0) + r.amount;
    }
  }
  return {
    for (final a in list)
      if (a.unlockedAt != null)
        a.def.key: () {
          final key = achievementClaimKey(a.def.key);
          final credits = achievementCredits(a.def);
          final already = paid[key] ?? 0;
          return AchievementClaim(credits: credits, alreadyPaid: already, claimed: claimed.contains(key) || already >= credits);
        }(),
  };
});

/// The achievements as the lifter sees them: one per metric, levelling up through its steps.
final achievementTracksProvider = Provider<List<AchievementTrack>?>((ref) {
  final list = ref.watch(achievementsProvider).value;
  return list == null ? null : buildTracks([for (final a in list) TrackStep(a.def, a.unlockedAt, a.progress)]);
});

/// The equipped badges that are (still) earned, in the order they were put on.
final equippedTracksProvider = Provider<List<AchievementTrack>>((ref) {
  final tracks = ref.watch(achievementTracksProvider) ?? const <AchievementTrack>[];
  return [
    for (final id in ref.watch(profileLookProvider).value?.badges ?? const <String>[])
      for (final t in tracks)
        if (t.id == id && t.started) t,
  ];
});

// ───────────────────────────── Level checkpoints ─────────────────────────────

class LevelCheckpoint {
  const LevelCheckpoint(this.level, {required this.reached, required this.claimed});
  final int level;
  final bool reached, claimed;
  RewardBundle get reward => levelReward(level);
  bool get claimable => reached && !claimed;
}

/// Every checkpoint to level 100, and past it up to the current level and the next four.
final levelCheckpointsProvider = Provider<List<LevelCheckpoint>>((ref) {
  final level = ref.watch(levelProvider).level;
  final last = math.max(levelTrackEnd, (level ~/ levelStep + 4) * levelStep);
  return [
    for (var l = levelStep; l <= last; l += levelStep) LevelCheckpoint(l, reached: l <= level, claimed: _isClaimed(ref, levelClaimKey(l))),
  ];
});

// ───────────────────────────── Seasons ─────────────────────────────

class SeasonState {
  const SeasonState({required this.season, required this.days, required this.chests, required this.claimed, required this.ended});
  final Season season;
  final Set<DateTime> days;
  final List<SeasonChest> chests;
  final Set<int> claimed;
  final bool ended;

  int get count => days.length;
  bool reached(SeasonChest c) => count >= c.days;
  bool claimable(SeasonChest c) => ended && reached(c) && !claimed.contains(c.index);
  int get claimableCount => chests.where(claimable).length;
  SeasonChest? get nextChest => chests.where((c) => !reached(c)).firstOrNull;
}

/// Every training start: lifting sessions and imported cardio.
final trainingStartsProvider = Provider<List<DateTime>?>((ref) {
  final history = ref.watch(historyProvider).value;
  if (history == null) return null;
  return [...streakWorkoutStarts(history), ...importedStarts(ref)];
});

SeasonState _seasonState(Ref ref, Season s, List<DateTime> starts, DateTime now) {
  final claimed = ref.watch(claimedProvider).value ?? const <String>{};
  final chests = seasonChests(s);
  return SeasonState(
    season: s,
    days: seasonTrainingDays(s, starts),
    chests: chests,
    claimed: {for (final c in chests) if (claimed.contains(c.claimKey(s))) c.index},
    ended: s.endedBy(now),
  );
}

final currentSeasonProvider = Provider<SeasonState?>((ref) {
  ref.watch(todayKeyProvider);
  final starts = ref.watch(trainingStartsProvider);
  if (starts == null) return null;
  final now = ref.watch(clockProvider)();
  return _seasonState(ref, Season.of(now), starts, now);
});

/// Finished seasons since the first workout, newest first (their chests are claimable).
final pastSeasonsProvider = Provider<List<SeasonState>>((ref) {
  ref.watch(todayKeyProvider);
  final starts = ref.watch(trainingStartsProvider);
  if (starts == null || starts.isEmpty) return const [];
  final now = ref.watch(clockProvider)();
  final first = Season.of(starts.reduce((a, b) => a.isBefore(b) ? a : b));
  final out = <SeasonState>[];
  for (var s = Season.of(now).previous; !(s.year < first.year || (s.year == first.year && s.quarter < first.quarter)); s = s.previous) {
    out.add(_seasonState(ref, s, starts, now));
  }
  return out;
});

// ───────────────────────────── Profile look ─────────────────────────────

class ProfileLook {
  const ProfileLook({this.title, this.cover, this.border, this.name, this.photo, this.badges = const []});
  final String? title, cover, border, name, photo;

  /// Equipped achievement badges (track ids), at most [maxEquippedBadges].
  final List<String> badges;
}

final profileLookProvider = StreamProvider<ProfileLook>((ref) => ref.watch(databaseProvider).watchSettings().map((m) => ProfileLook(
      title: m[StoreKeys.equippedTitle],
      cover: m[StoreKeys.equippedCover],
      border: m[StoreKeys.equippedBorder],
      name: m[StoreKeys.profileName],
      photo: m[StoreKeys.profilePhoto],
      badges: parseBadges(m[StoreKeys.equippedBadges]),
    )));

/// Something to claim anywhere (the red dot on Profile's rewards and quests).
final claimableCountProvider = Provider<int>((ref) {
  final daily = ref.watch(dailyTasksProvider).where((t) => t.claimable).length;
  final quests = (ref.watch(questClaimsProvider) ?? const []).where((q) => q.claimable).length;
  final levels = ref.watch(levelCheckpointsProvider).where((c) => c.claimable).length;
  final ach = ref.watch(achievementClaimsProvider).values.where((a) => a.due > 0).length;
  final seasons = ref.watch(pastSeasonsProvider).fold<int>(0, (a, s) => a + s.claimableCount);
  return daily + quests + levels + ach + seasons;
});

// ───────────────────────────── Actions ─────────────────────────────

/// Claiming, using inventory items, unlocking free items and equipping the profile's look.
class RewardActions {
  RewardActions(this._ref);
  final Ref _ref;

  ClaimsRepository get _claims => _ref.read(claimsRepositoryProvider);
  DateTime get _now => _ref.read(clockProvider)();
  String _name(String id) => StoreCatalog.nameOf(id, ThemeRegistry.all);
  String _describe(RewardBundle r) => r.describe(_name);

  Future<RewardBundle> claimDaily(DailyTaskState t) async {
    final key = dailyClaimKey(_ref.read(todayKeyProvider), t.kind);
    if (!t.claimable) throw const ClaimRefusal('Nothing to claim');
    await _claims.claim(key, t.reward, reason: CreditReason.dailyTask, note: t.kind.title, at: _now, detail: _describe(t.reward));
    return t.reward;
  }

  Future<RewardBundle> claimQuest(QuestClaimState q) async {
    if (!q.claimable) throw const ClaimRefusal('Nothing to claim');
    final row = q.q.quest.row;
    if (row.completedAt == null) await _ref.read(gamificationRepositoryProvider).completeQuest(row.id, _now);
    final r = q.reward;
    await _claims.claim(questClaimKey(row.id), r, reason: CreditReason.challenge, note: q.q.quest.def.title, at: _now, detail: _describe(r));
    return r;
  }

  Future<RewardBundle> claimAchievement(AchievementDef d, AchievementClaim c) async {
    if (c.due <= 0) throw const ClaimRefusal('Already claimed');
    final key = achievementClaimKey(d.key);
    final r = RewardBundle(credits: c.due);
    await _claims.claim(key, r,
        reason: CreditReason.achievement,
        note: c.alreadyPaid > 0 ? '${d.title} · top-up' : d.title,
        at: _now,
        detail: _describe(r),
        creditSource: c.alreadyPaid > 0 ? '$key:topup' : key);
    return r;
  }

  /// Every achievement step waiting, claimed one by one (each with its own row in the wallet), shown as one reward.
  Future<RewardBundle> claimAllAchievements() async {
    final claims = _ref.read(achievementClaimsProvider);
    final list = _ref.read(achievementsProvider).value ?? const <AchievementState>[];
    var total = 0;
    for (final a in list) {
      final c = claims[a.def.key];
      if (c == null || c.due <= 0) continue;
      total += (await claimAchievement(a.def, c)).credits;
    }
    if (total == 0) throw const ClaimRefusal('Already claimed');
    return RewardBundle(credits: total);
  }

  /// Puts a badge on My Card or takes it off. A full card keeps what it has.
  Future<void> toggleBadge(String id) async {
    final now = [for (final t in _ref.read(equippedTracksProvider)) t.id];
    if (now.contains(id)) {
      now.remove(id);
    } else if (now.length < maxEquippedBadges) {
      now.add(id);
    } else {
      return;
    }
    await setProfile(StoreKeys.equippedBadges, now.isEmpty ? null : now.join(','));
  }

  Future<RewardBundle> claimLevel(int level) async {
    if (level > _ref.read(levelProvider).level) throw const ClaimRefusal('Not reached yet');
    final full = levelReward(level);
    // A level paid by the old level-up rule (same source id) gets the rest of the credits, under a top-up source.
    final key = levelClaimKey(level);
    final before = await _claims.paidAmount(key);
    final r = RewardBundle(xp: full.xp, credits: (full.credits - before).clamp(0, full.credits), items: full.items, unlocks: full.unlocks);
    await _claims.claim(key, r,
        reason: CreditReason.levelReward,
        note: before > 0 ? 'Level $level · top-up' : 'Level $level',
        at: _now,
        detail: _describe(r),
        creditSource: before > 0 ? '$key:topup' : key);
    return r;
  }

  /// Every reached, unclaimed checkpoint. Returns what they gave together.
  Future<RewardBundle> claimAllLevels() async {
    var total = const RewardBundle();
    for (final c in _ref.read(levelCheckpointsProvider).where((c) => c.claimable)) {
      total = total + await claimLevel(c.level);
    }
    return total;
  }

  Future<RewardBundle> claimChest(SeasonState s, SeasonChest c) async {
    if (!s.claimable(c)) throw ClaimRefusal(s.ended ? 'Not reached' : 'Opens when the season ends');
    await _claims.claim(c.claimKey(s.season), c.reward,
        reason: CreditReason.seasonChest, note: '${s.season.label} · ${c.name}', at: _now, detail: _describe(c.reward));
    return c.reward;
  }

  Future<void> use(String itemId) => _claims.use(itemId, at: _now);

  /// A free unlock (level and rank met): owned, nothing paid.
  Future<void> unlockFree(StoreItem item) async {
    final level = _ref.read(levelProvider).level;
    final tier = _ref.read(ranksProvider).value?.overall?.tier.index;
    if (!item.freeUnlock) throw const StoreRefusal('Not a free unlock');
    if (!item.meetsRequirement(level: level, overallTier: tier)) throw const StoreRefusal('Requirements not met yet');
    await _ref.read(storeRepositoryProvider).buyUnlock(item, at: _now);
  }

  Future<void> setProfile(String key, String? value) async {
    final db = _ref.read(databaseProvider);
    if (value == null) {
      await db.deleteSetting(key);
    } else {
      await db.putSetting(key, value);
    }
  }
}

final rewardActionsProvider = Provider((ref) => RewardActions(ref));
