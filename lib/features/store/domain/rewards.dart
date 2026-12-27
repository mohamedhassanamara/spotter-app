import 'dart:math' as math;

import '../../gamification/domain/achievements.dart';
import '../../gamification/domain/quests.dart';
import 'daily_tasks.dart';

/// How rare a reward or a store item is: the inventory groups by it and the store colours by it. Mythic is the top: the priciest
/// things, locked behind a level and an overall rank too.
enum Rarity {
  common('Common'),
  rare('Rare'),
  epic('Epic'),
  legendary('Legendary'),
  mythic('Mythic');

  const Rarity(this.label);
  final String label;
}

/// What claiming a reward gives. [items] go into the inventory (boosts, shields, used later); [unlocks] become owned items (titles,
/// covers, borders); [xp] goes on the level; [credits] into the wallet.
class RewardBundle {
  const RewardBundle({this.xp = 0, this.credits = 0, this.items = const [], this.unlocks = const []});
  final int xp, credits;
  final List<String> items;
  final List<String> unlocks;

  bool get isEmpty => xp == 0 && credits == 0 && items.isEmpty && unlocks.isEmpty;

  RewardBundle operator +(RewardBundle o) =>
      RewardBundle(xp: xp + o.xp, credits: credits + o.credits, items: [...items, ...o.items], unlocks: [...unlocks, ...o.unlocks]);

  /// `350 XP · 15 credits · ×2 XP (24 h)`, item names from [nameOf].
  String describe(String Function(String id) nameOf) => [
        if (xp > 0) '$xp XP',
        if (credits > 0) '$credits credits',
        for (final i in items) nameOf(i),
        for (final u in unlocks) nameOf(u),
      ].join(' · ');
}

/// [r] with Blessing's +50% XP and credits (the Celestial Spotter, on daily tasks and weekly challenges).
RewardBundle blessedReward(RewardBundle r) => RewardBundle(xp: (r.xp * 1.5).round(), credits: (r.credits * 1.5).round(), items: r.items, unlocks: r.unlocks);

// ───────────────────────────── Consumables (the inventory) ─────────────────────────────

/// Items the inventory holds until used. The ×3 boost is a reward only: never sold.
enum Consumable {
  boost15('boost:x15_3w', '×1.5 XP · 3 workouts', Rarity.common, multiplier: 1.5, workouts: 3),
  boost2('boost:x2_2w', '×2 XP · 2 workouts', Rarity.rare, multiplier: 2, workouts: 2),
  boost3('boost:x3_2w', '×3 XP · 2 workouts', Rarity.epic, multiplier: 3, workouts: 2),
  shield('shield', 'Streak shield', Rarity.rare);

  const Consumable(this.id, this.label, this.rarity, {this.multiplier, this.workouts});
  final String id, label;
  final Rarity rarity;
  final double? multiplier;

  /// Boosts: how many workouts they last. Every boost counts workouts (the 24-hour boosts were converted in v17).
  final int? workouts;

  bool get isBoost => multiplier != null;

  /// Also finds the retired 24-hour boosts ([legacyBoostIds]) under their workout-based replacements.
  static Consumable? byId(String id) {
    final current = legacyBoostIds[id] ?? id;
    return values.where((c) => c.id == current).firstOrNull;
  }
}

/// The retired 24-hour boosts → the workout-based boosts that replaced them (DB v17 converts held and running ones).
const legacyBoostIds = {'boost:x2_24h': 'boost:x2_2w', 'boost:x3_24h': 'boost:x3_2w'};

// ───────────────────────────── Weekly challenges ─────────────────────────────

enum QuestDifficulty {
  easy(200, 10),
  medium(350, 15),
  hard(600, 25);

  const QuestDifficulty(this.xp, this.credits);
  final int xp, credits;

  RewardBundle get reward => RewardBundle(xp: xp, credits: credits);
}

/// How hard a weekly challenge is: what it pays when claimed.
QuestDifficulty questDifficulty(QuestDef q) => switch (q.key) {
      QuestKey.sessions => q.target >= 4 ? QuestDifficulty.medium : QuestDifficulty.easy,
      QuestKey.trainGroup || QuestKey.logRpe || QuestKey.warmups || QuestKey.quickSession || QuestKey.newExercise || QuestKey.greenDay =>
        QuestDifficulty.easy,
      QuestKey.topOfRange => q.target >= 3 ? QuestDifficulty.hard : QuestDifficulty.medium,
      QuestKey.pr => q.target >= 2 ? QuestDifficulty.hard : QuestDifficulty.medium,
      QuestKey.workingSets => q.target >= 90 ? QuestDifficulty.hard : QuestDifficulty.medium,
      QuestKey.volume => q.target >= 25000 ? QuestDifficulty.hard : QuestDifficulty.medium,
      QuestKey.regions || QuestKey.sleep => QuestDifficulty.medium,
      QuestKey.toFailure => QuestDifficulty.hard,
    };

String questClaimKey(int questId) => 'quest:$questId';

/// Before claiming existed, a completed challenge paid its credits at once under this source: such a challenge counts as claimed.
String legacyQuestSource(int questId) => 'challenge:$questId';

// ───────────────────────────── Daily tasks ─────────────────────────────

/// A daily task pays a little XP and a few credits, claimed on Home. No bonus for doing all three.
RewardBundle dailyTaskReward(DailyTaskKind k) => switch (k.tier) {
      DailyTaskTier.easy => const RewardBundle(xp: 25, credits: 2),
      DailyTaskTier.medium => const RewardBundle(xp: 40, credits: 3),
      DailyTaskTier.stretch => const RewardBundle(xp: 60, credits: 5),
    };

/// The claim key is also the ledger's source id (the same as when tasks paid by themselves), so a task pays once a day either way.
String dailyClaimKey(String dayKey, DailyTaskKind k) => k.sourceFor(dayKey);

// ───────────────────────────── Achievements ─────────────────────────────

/// Credits an achievement pays when claimed, by how hard it is: a family's bronze / silver / gold step, a rank's tier, the one-offs.
int achievementCredits(AchievementDef d) {
  if (d.level != null) {
    return switch (d.level!) {
      AchievementLevel.bronze => 25,
      AchievementLevel.silver => 60,
      AchievementLevel.gold => 150,
    };
  }
  final t = d.threshold.round();
  return switch (d.type) {
    AchievementType.bestExerciseTier => 10 + 15 * t,
    AchievementType.overallTier => 25 + 30 * t,
    AchievementType.regionsAtTier => d.param != null && d.param! > 0 ? 80 : 40,
    AchievementType.musclesRanked => t >= 20 ? 120 : 50,
    AchievementType.maxSessionVolumeKg => 50,
    AchievementType.vo2Gain => t >= 5 ? 120 : 50,
    AchievementType.hybridAthlete => 200,
    AchievementType.plansDone => 150,
    _ => 15, // the firsts: first workout, first record, first cardio session
  };
}

Rarity achievementRarity(AchievementDef d) {
  final c = achievementCredits(d);
  return c >= 150 ? Rarity.legendary : c >= 80 ? Rarity.epic : c >= 40 ? Rarity.rare : Rarity.common;
}

String achievementClaimKey(String key) => 'achievement:$key';

// ───────────────────────────── Level checkpoints ─────────────────────────────

/// A reward every [levelStep] levels, claimed on Profile (Level rewards).
const levelStep = 5;

/// Titles earned at some checkpoints.
const levelTitles = {
  25: 'title:dedicated',
  50: 'title:veteran',
  75: 'title:elite',
  100: 'title:legend',
};

/// The last checkpoint with its own reward; after it every 5 levels repeats [levelRepeatReward].
const levelTrackEnd = 100;

/// Every checkpoint past level 100: a big one, the same each time.
const levelRepeatReward = RewardBundle(credits: 400, items: ['boost:x3_2w', 'shield']);

String levelClaimKey(int level) => 'level:$level';

/// The checkpoint reward at [level] (a multiple of 5). Up to 100 they differ: credits that grow with the level, XP boosts (×3 from
/// level 60), streak shields, and a title at 25, 50, 75 and 100. After 100, every checkpoint gives [levelRepeatReward].
RewardBundle levelReward(int level) {
  assert(level % levelStep == 0 && level > 0);
  if (level > levelTrackEnd) return levelRepeatReward;
  final title = levelTitles[level];
  if (level % 25 == 0) {
    return RewardBundle(
      credits: 100 + level * 2,
      items: [if (level % 50 == 0) Consumable.shield.id, if (level >= 50) Consumable.boost2.id],
      unlocks: [if (title != null) title],
    );
  }
  return switch ((level ~/ levelStep) % 3) {
    1 => RewardBundle(credits: 25 + level * 2),
    2 => RewardBundle(items: [level >= 60 ? Consumable.boost3.id : Consumable.boost2.id]),
    _ => RewardBundle(credits: 10 + level, items: [Consumable.boost15.id, if (level >= 30) Consumable.shield.id]),
  };
}

/// Checkpoints reached by [level]: 5, 10, … up to it.
List<int> levelCheckpointsUpTo(int level) => [for (var l = levelStep; l <= level; l += levelStep) l];

// ───────────────────────────── Streak bonus XP ─────────────────────────────

/// Bonus XP for finishing a workout on a streak: grows with the streak, once a day (the first qualifying workout of the day).
/// Nothing under a 2-day streak; at most 300.
int streakBonusXp(int streakDays) => streakDays < 2 ? 0 : math.min(300, 20 + streakDays * 3);

/// The XP row's reason: one per day.
String streakBonusReason(String dayKey) => 'streak:$dayKey';
