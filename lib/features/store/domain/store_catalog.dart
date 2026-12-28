import 'dart:math' as math;

import '../../../core/theme/theme_pack.dart';
import 'credit_rules.dart';
import 'rewards.dart';
import 'seasons.dart';

/// Where an item sits in the store.
enum StoreSection { themes, spotter, mascots, boosts, shields, titles, covers, borders, icons }

enum StoreItemKind { theme, cosmetic, mascot, boost, shield, title, cover, border, icon }

/// The body part a Spotter cosmetic is worn on (one item per slot).
/// [skin] holds the special Spotter (one at a time; any character).
/// Where Spotter wears a piece. Every piece of gear has a spot of its own, so all of them can be worn at once and none covers
/// another; [top] is a premium pack's tank, [skin] a special Spotter.
enum CosmeticSlot { head, ears, neck, shoulder, wrists, hand, grip, waist, knees, feet, top, skin }

/// Something the store sells for credits. Prices are in docs/store/STORE.md with the weeks each one takes.
class StoreItem {
  const StoreItem({
    required this.id,
    required this.kind,
    required this.name,
    required this.price,
    required this.description,
    this.emoji = '',
    this.themeId,
    this.slot,
    this.multiplier,
    this.boostWorkouts,
    this.minOverallTier,
    this.season,
    this.bundledWith,
    this.perk,
    this.listPrice,
    this.dealPercent,
    this.minLevel,
    this.rarity,
    this.rewardOnly = false,
  });

  final String id;
  final StoreItemKind kind;
  final String name;
  final int price;
  final String description;
  final String emoji;

  /// Themes: the theme file's id.
  final String? themeId;

  /// Cosmetics: where Spotter wears it.
  final CosmeticSlot? slot;

  /// Boosts: the XP multiplier and how many workouts it runs.
  final double? multiplier;
  final int? boostWorkouts;

  /// Only for lifters whose overall rank has reached this tier (the cape, the free unlocks, the mythic items).
  final int? minOverallTier;

  /// Only from this level on (the free unlocks, the mythic items).
  final int? minLevel;

  /// Overrides the rarity worked out from the kind and the price.
  final Rarity? rarity;

  /// Never sold: comes from a reward (a level checkpoint, a season chest). Shown in the inventory only.
  final bool rewardOnly;

  /// Free, but only for lifters who reach [minLevel] and [minOverallTier]: claimed, not bought.
  bool get freeUnlock => price == 0 && listPrice == null && (minLevel != null || minOverallTier != null) && !rewardOnly;

  bool get hasRequirement => minLevel != null || minOverallTier != null;

  /// The lifter at [level] with an overall rank of tier [overallTier] (null: unranked) may have it.
  bool meetsRequirement({required int level, required int? overallTier}) =>
      (minLevel == null || level >= minLevel!) && (minOverallTier == null || (overallTier != null && overallTier >= minOverallTier!));

  Rarity get tierRarity =>
      rarity ??
      (price >= 4000
          ? Rarity.mythic
          : price >= 1500
              ? Rarity.legendary
              : price >= 600
                  ? Rarity.epic
                  : price >= 250
                      ? Rarity.rare
                      : Rarity.common);

  bool get mythic => tierRarity == Rarity.mythic;

  /// Seasonal items are sold only in these months (1–12).
  final Set<int>? season;

  /// A cosmetic that comes with a premium theme pack (not sold on its own).
  final String? bundledWith;

  /// A special Spotter's power while it is equipped.
  final MascotPerk? perk;

  /// On deal: the full price ([price] is what it costs today). Null at full price.
  final int? listPrice;

  /// Percent off when on deal (the deal's step; [price] is rounded to 5 credits).
  final int? dealPercent;
  int get percentOff => dealPercent ?? 0;

  /// This item at [newPrice], [percent] off, for today (the deal of the day).
  StoreItem discounted(int newPrice, int percent) => StoreItem(
        id: id, kind: kind, name: name, price: newPrice, description: description, emoji: emoji, themeId: themeId, slot: slot,
        multiplier: multiplier, boostWorkouts: boostWorkouts, minOverallTier: minOverallTier, season: season,
        bundledWith: bundledWith, perk: perk, listPrice: listPrice ?? price, dealPercent: percent, minLevel: minLevel, rarity: tierRarity,
        rewardOnly: rewardOnly,
      );

  bool get consumable => kind == StoreItemKind.boost || kind == StoreItemKind.shield;
  bool inSeason(DateTime now) => season == null || season!.contains(now.month);
}

/// What a special Spotter does while equipped. Numbers in [MascotPerks].
/// What a special Spotter does while worn. Each pulls a different lever (credits, XP, streaks), and they climb with the price: the
/// gated Titan beats the cheaper ones, the mythic Dragon and Celestial do the most.
enum MascotPerk {
  lucky('Lucky', 'One workout in four turns up a pouch of gold: +10 to +40 credits.'),
  stargazer('Stargazer', '+10% XP on every workout.'),
  rebirth('Rebirth', 'A free streak shield every week while you hold fewer than 2: a missed day never ends your streak.'),
  tycoon('Tycoon', 'Earns credits while you are away: 1 per hour, up to 8 a day, collected when you open Spotter.'),
  valor('Valor', 'Records and rank-ups pay 50% more credits, and every record adds 40 XP.'),
  thunder('Thunder', '+15% XP, and records and rank-ups pay 50% more credits.'),
  dragonfire('Dragonfire', '+20% XP on every workout, and finishing a workout pays double credits.'),
  blessing('Blessing', '+15% XP, double streak bonus XP, and daily tasks and weekly challenges give 50% more XP and credits.');

  const MascotPerk(this.label, this.blurb);
  final String label, blurb;
}

/// The numbers behind the perks.
abstract final class MascotPerks {
  static const double luckyChance = 0.25;
  static const int luckyMin = 10, luckyMax = 40;
  static const double stargazer = 0.10;
  static const int tycoonPerHour = 1;
  static const int tycoonPerDay = 8;
  static const double valorCredits = 1.5;
  static const int valorXpPerRecord = 40;
  static const double thunder = 0.15;
  static const double dragonfire = 0.20;
  static const int dragonfireFinish = 2;
  static const double blessing = 0.15;
  static const double blessingClaims = 1.5;
}

/// A piece of Spotter gear's small bonus while it is worn: a little XP or a few credits a workout. Pieces stack (one per slot), but the
/// total is capped ([GearBonus.maxXpPct], [GearBonus.maxCredits]) so gear always stays well under a special Spotter's perk.
class GearBonus {
  const GearBonus({this.xpPct = 0, this.credits = 0});
  final int xpPct;
  final int credits;

  static const maxXpPct = 6;
  static const maxCredits = 6;
  static const none = GearBonus();

  bool get isEmpty => xpPct == 0 && credits == 0;
  String get label => [if (xpPct > 0) '+$xpPct% XP', if (credits > 0) '+$credits credit${credits == 1 ? '' : 's'}'].join(' · ');

  /// What the worn pieces [ids] add up to, within the caps.
  static GearBonus total(Iterable<String> ids) {
    var xp = 0, cr = 0;
    for (final id in ids) {
      final b = StoreCatalog.gear[id];
      if (b == null) continue;
      xp += b.xpPct;
      cr += b.credits;
    }
    return GearBonus(xpPct: math.min(xp, maxXpPct), credits: math.min(cr, maxCredits));
  }
}

/// The XP worn gear [ids] adds to a workout that earned [xpBase].
int gearBonusXp(Iterable<String> ids, int xpBase) => xpBase <= 0 ? 0 : (xpBase * GearBonus.total(ids).xpPct / 100).round();

/// Worn gear's credits: added to a workout that pays something ([earns] empty stays empty), once per workout.
List<CreditEarn> applyGearCredits(Iterable<String> ids, List<CreditEarn> earns, {required int sessionId}) {
  final cr = GearBonus.total(ids).credits;
  if (earns.isEmpty || cr <= 0) return earns;
  return [...earns, CreditEarn(reason: CreditReason.perk, amount: cr, sourceEventId: 'gear:$sessionId', note: 'Spotter gear')];
}

/// The XP a perk adds to a workout that earned [xpBase] with [prCount] records: Stargazer +10%, Valor 40 a record, Dragonfire +20%,
/// Blessing +15%.
int perkBonusXp(MascotPerk? perk, int xpBase, {int prCount = 0}) {
  if (xpBase <= 0) return 0;
  return switch (perk) {
    MascotPerk.stargazer => (xpBase * MascotPerks.stargazer).round(),
    MascotPerk.valor => prCount * MascotPerks.valorXpPerRecord,
    MascotPerk.thunder => (xpBase * MascotPerks.thunder).round(),
    MascotPerk.dragonfire => (xpBase * MascotPerks.dragonfire).round(),
    MascotPerk.blessing => (xpBase * MascotPerks.blessing).round(),
    _ => 0,
  };
}

/// A perk's effect on a workout's credits: Lucky's pouch (decided by [sessionId], so the same workout always rolls the same), Valor's
/// +50% on records and rank-ups, Dragonfire's double finish reward. [earns] empty (a workout that pays nothing) stays empty.
List<CreditEarn> applyPerkCredits(MascotPerk? perk, List<CreditEarn> earns, {required int sessionId}) {
  if (earns.isEmpty) return earns;
  CreditEarn scaled(CreditEarn e, double f, String why) =>
      CreditEarn(reason: e.reason, amount: (e.amount * f).round(), sourceEventId: e.sourceEventId, note: '${e.note} · $why');
  switch (perk) {
    case MascotPerk.lucky:
      final r = math.Random(sessionId * 7919 + 17);
      if (r.nextDouble() >= MascotPerks.luckyChance) return earns;
      final amount = MascotPerks.luckyMin + r.nextInt(MascotPerks.luckyMax - MascotPerks.luckyMin + 1);
      return [...earns, CreditEarn(reason: CreditReason.perk, amount: amount, sourceEventId: 'lucky:$sessionId', note: 'Lucky · a pouch of gold')];
    case MascotPerk.valor:
    case MascotPerk.thunder:
      return [
        for (final e in earns)
          if (e.reason == CreditReason.pr || e.reason == CreditReason.rankDivision || e.reason == CreditReason.rankTier)
            scaled(e, MascotPerks.valorCredits, '${perk!.label} +50%')
          else
            e,
      ];
    case MascotPerk.dragonfire:
      return [
        for (final e in earns) e.reason == CreditReason.workout ? scaled(e, MascotPerks.dragonfireFinish.toDouble(), 'Dragonfire ×2') : e,
      ];
    default:
      return earns;
  }
}

/// Feature flag for the Spotter cosmetics (the companion's rig must be present: it is on this branch).
abstract final class StoreFlags {
  static const bool spotterCosmetics = true;
}

/// The store's stock. Theme prices: simple palettes about 1–2 weeks of training, premium packs about 1–2 months.
abstract final class StoreCatalog {
  static const simpleThemePrice = 300;
  static const premiumThemePrice = 1200;

  /// Legendary themes: colors that move (with the workout, the hour, the streak). Several months of training.
  static const legendaryThemePrice = 2500;

  /// Mythic themes: the priciest, and locked behind a level and an overall rank as well ([themeUnlocks]).
  static const mythicThemePrice = 6000;

  /// Themes that need a level and an overall rank (tier index: 2 Silver, 3 Gold, 4 Platinum, 5 Diamond, 6 Champion). [free]: claimed, not bought.
  static const themeUnlocks = <String, ({int level, int tier, bool free})>{
    'steel_champion': (level: 30, tier: 4, free: true),
    'apex': (level: 50, tier: 5, free: true),
    'eclipse': (level: 40, tier: 4, free: false),
    'celestial': (level: 60, tier: 5, free: false),
    'inferno': (level: 10, tier: 2, free: false),
    'chroma': (level: 20, tier: 3, free: false),
  };

  static int themePrice(ThemePack t) => t.id == ThemePack.mintDark.id || (themeUnlocks[t.id]?.free ?? false)
      ? 0
      : switch (t.tier) {
          ThemeTier.simple => simpleThemePrice,
          ThemeTier.premium => premiumThemePrice,
          ThemeTier.legendary => legendaryThemePrice,
          ThemeTier.mythic => mythicThemePrice,
        };

  static StoreItem themeItem(ThemePack t) {
    final u = themeUnlocks[t.id];
    return StoreItem(
      id: 'theme:${t.id}',
      kind: StoreItemKind.theme,
      name: t.name,
      price: themePrice(t),
      description: t.tagline,
      themeId: t.id,
      minLevel: u?.level,
      minOverallTier: u?.tier,
      rarity: switch (t.tier) {
        ThemeTier.mythic => Rarity.mythic,
        ThemeTier.legendary => Rarity.legendary,
        ThemeTier.premium => u == null ? Rarity.epic : Rarity.legendary,
        ThemeTier.simple => t.id == ThemePack.mintDark.id ? Rarity.common : Rarity.rare,
      },
    );
  }

  /// Each piece's small bonus while worn (see [GearBonus]).
  static const gear = <String, GearBonus>{
    'cos:headband_classic': GearBonus(xpPct: 1),
    'cos:earbuds': GearBonus(credits: 1),
    'cos:medal': GearBonus(xpPct: 2),
    'cos:towel': GearBonus(xpPct: 1),
    'cos:sweatbands': GearBonus(xpPct: 1),
    'cos:shaker': GearBonus(credits: 2),
    'cos:dumbbell': GearBonus(xpPct: 3, credits: 2),
    'cos:belt': GearBonus(credits: 2),
    'cos:knee_sleeves': GearBonus(xpPct: 1),
    'cos:sneakers': GearBonus(credits: 1),
    'top_neon': GearBonus(xpPct: 1),
    'top_gold': GearBonus(credits: 1),
    'top_iron': GearBonus(xpPct: 1),
  };

  /// Pieces no longer sold (they covered each other and the special Spotters): owners got their price back ([retiredGear]).
  static const retiredGear = <String, int>{
    'cos:cap': 200,
    'cos:chain': 350,
    'cos:cape': 750,
    'cos:santa_hat': 180,
    'cos:beanie': 160,
    'cos:storm_crown': 3000,
  };

  /// Spotter's gear: gym and health kit, one piece per spot, all wearable together.
  static const cosmetics = [
    StoreItem(id: 'cos:headband_classic', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.head, name: 'Classic headband', price: 150, emoji: '🎽', description: 'White terry, two coral stripes. Old-school.'),
    StoreItem(id: 'cos:sweatbands', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.wrists, name: 'Sweatbands', price: 120, emoji: '💪', description: 'A pair for the wrists.'),
    StoreItem(id: 'cos:towel', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.shoulder, name: 'Gym towel', price: 140, emoji: '🧺', description: 'Over the shoulder, between sets.'),
    StoreItem(id: 'cos:shaker', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.hand, name: 'Protein shaker', price: 200, emoji: '🥤', description: 'Post-workout shake, in hand.'),
    StoreItem(id: 'cos:earbuds', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.ears, name: 'Earbuds', price: 220, emoji: '🎧', description: 'The playlist that gets you through the last set.'),
    StoreItem(id: 'cos:knee_sleeves', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.knees, name: 'Knee sleeves', price: 260, emoji: '🦵', description: 'Warm knees for heavy squats.'),
    StoreItem(id: 'cos:sneakers', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.feet, name: 'Running shoes', price: 300, emoji: '👟', description: 'Light trainers for the cardio days.'),
    StoreItem(id: 'cos:belt', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.waist, name: 'Lifting belt', price: 350, emoji: '🥋', description: 'Leather, a steel buckle. Brace.'),
    // Free for the strong: claimed at level 25 with an overall Gold rank.
    StoreItem(
      id: 'cos:medal',
      kind: StoreItemKind.cosmetic,
      slot: CosmeticSlot.neck,
      name: 'Gold medal',
      price: 0,
      emoji: '🥇',
      minLevel: 25,
      minOverallTier: 3,
      rarity: Rarity.epic,
      description: 'A winner\'s medal on a ribbon. Earned, never sold: level 25 and overall Gold.',
    ),
    // Mythic: the priciest piece, for high levels and high ranks.
    StoreItem(
      id: 'cos:dumbbell',
      kind: StoreItemKind.cosmetic,
      slot: CosmeticSlot.grip,
      name: 'Golden dumbbell',
      price: 3000,
      emoji: '🏋️',
      minLevel: 50,
      minOverallTier: 5,
      rarity: Rarity.mythic,
      description: 'Solid gold, glinting, always in hand. Mythic: level 50 and overall Diamond.',
    ),
    // Tops that come with the premium packs.
    StoreItem(id: 'top_neon', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.top, name: 'Neon Arena tank', price: 0, emoji: '⚡', description: 'Comes with Neon Arena.', bundledWith: 'neon_arena'),
    StoreItem(id: 'top_gold', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.top, name: 'Gold Standard tank', price: 0, emoji: '🏆', description: 'Comes with Gold Standard.', bundledWith: 'gold_standard'),
    StoreItem(id: 'top_iron', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.top, name: 'Midnight Iron tank', price: 0, emoji: '⛓️', description: 'Comes with Midnight Iron.', bundledWith: 'midnight_iron'),
  ];

  /// Special Spotters: a new look for any character, with an aura and a perk. The priciest things in the store.
  static const mascots = [
    StoreItem(
      id: 'mascot:gilded',
      kind: StoreItemKind.mascot,
      slot: CosmeticSlot.skin,
      name: 'Gilded Spotter',
      price: 2000,
      emoji: '✨',
      perk: MascotPerk.lucky,
      description: 'Solid gold, trailing sparkles. Feeling lucky?',
    ),
    StoreItem(
      id: 'mascot:cosmic',
      kind: StoreItemKind.mascot,
      slot: CosmeticSlot.skin,
      name: 'Cosmic Spotter',
      price: 2200,
      emoji: '🌌',
      perk: MascotPerk.stargazer,
      description: 'Deep-space violet in a cloud of twinkling stars.',
    ),
    StoreItem(
      id: 'mascot:phoenix',
      kind: StoreItemKind.mascot,
      slot: CosmeticSlot.skin,
      name: 'Phoenix Spotter',
      price: 2800,
      emoji: '🔥',
      perk: MascotPerk.rebirth,
      description: 'Wreathed in flame, embers rising. Comes back stronger.',
    ),
    StoreItem(
      id: 'mascot:tycoon',
      kind: StoreItemKind.mascot,
      slot: CosmeticSlot.skin,
      name: 'Tycoon Spotter',
      price: 3500,
      emoji: '🪙',
      perk: MascotPerk.tycoon,
      description: 'Obsidian and gold, coins in orbit. Makes money while you rest.',
    ),
    // For the strong: sold only from level 40 with an overall Platinum rank.
    StoreItem(
      id: 'mascot:titan',
      kind: StoreItemKind.mascot,
      slot: CosmeticSlot.skin,
      name: 'Titan Spotter',
      price: 3000,
      emoji: '🛡️',
      perk: MascotPerk.valor,
      minLevel: 40,
      minOverallTier: 4,
      rarity: Rarity.legendary,
      description: 'Bronze armour and a crested helm. Only for level 40 and overall Platinum.',
    ),
    // The hardest free one: level 60 with an overall Olympian rank.
    StoreItem(
      id: 'mascot:olympian',
      kind: StoreItemKind.mascot,
      slot: CosmeticSlot.skin,
      name: 'Olympian Spotter',
      price: 0,
      emoji: '⚡',
      perk: MascotPerk.thunder,
      minLevel: 60,
      minOverallTier: 7,
      rarity: Rarity.legendary,
      description: 'A laurel crown, white and gold robes, lightning at its feet. Earned, never sold: level 60 and overall Olympian.',
    ),
    // Mythic: the most expensive, and only for high levels and high ranks.
    StoreItem(
      id: 'mascot:dragon',
      kind: StoreItemKind.mascot,
      slot: CosmeticSlot.skin,
      name: 'Dragon Spotter',
      price: 6000,
      emoji: '🐉',
      perk: MascotPerk.dragonfire,
      minLevel: 50,
      minOverallTier: 5,
      rarity: Rarity.mythic,
      description: 'Horns, jade scales and wings, wreathed in dragonfire. Mythic: level 50 and overall Diamond.',
    ),
    StoreItem(
      id: 'mascot:celestial',
      kind: StoreItemKind.mascot,
      slot: CosmeticSlot.skin,
      name: 'Celestial Spotter',
      price: 7500,
      emoji: '😇',
      perk: MascotPerk.blessing,
      minLevel: 75,
      minOverallTier: 6,
      rarity: Rarity.mythic,
      description: 'A halo, white and gold robes, wings of light. Mythic: level 75 and overall Champion.',
    ),
  ];

  // ───── Profile: titles, covers, special borders ─────

  static const titles = [
    StoreItem(id: 'title:gym_rat', kind: StoreItemKind.title, name: 'Gym Rat', price: 100, description: 'Lives at the gym.'),
    StoreItem(id: 'title:iron_addict', kind: StoreItemKind.title, name: 'Iron Addict', price: 200, description: 'One more set. Always.'),
    StoreItem(id: 'title:rep_machine', kind: StoreItemKind.title, name: 'Rep Machine', price: 250, description: 'Reps for days.'),
    StoreItem(id: 'title:primed_lifter', kind: StoreItemKind.title, name: 'Primed Lifter', price: 300, description: 'Warmed up and ready.'),
    StoreItem(id: 'title:beast_mode', kind: StoreItemKind.title, name: 'Beast Mode', price: 600, description: 'Switched on.'),
    StoreItem(id: 'title:plate_crusher', kind: StoreItemKind.title, name: 'Plate Crusher', price: 800, description: 'Plates fear you.'),
    StoreItem(id: 'title:the_unbroken', kind: StoreItemKind.title, name: 'The Unbroken', price: 1500, description: 'Never misses a week.'),
    StoreItem(
      id: 'title:heavy_hitter',
      kind: StoreItemKind.title,
      name: 'Heavy Hitter',
      price: 1200,
      minLevel: 20,
      minOverallTier: 3,
      rarity: Rarity.epic,
      description: 'Only for lifters at level 20 with an overall Gold rank.',
    ),
    StoreItem(
      id: 'title:diamond_will',
      kind: StoreItemKind.title,
      name: 'Diamond Will',
      price: 0,
      minLevel: 30,
      minOverallTier: 5,
      rarity: Rarity.legendary,
      description: 'Free for lifters at level 30 with an overall Diamond rank.',
    ),
    StoreItem(
      id: 'title:titan_of_iron',
      kind: StoreItemKind.title,
      name: 'Titan of Iron',
      price: 4000,
      minLevel: 40,
      minOverallTier: 6,
      rarity: Rarity.mythic,
      description: 'Mythic: level 40 and overall Champion.',
    ),
  ];

  /// Titles that only rewards give (level checkpoints); a season's top chest gives its own ([seasonTitleId]).
  static const rewardTitles = [
    StoreItem(id: 'title:dedicated', kind: StoreItemKind.title, name: 'Dedicated', price: 0, rewardOnly: true, rarity: Rarity.rare, description: 'Level 25.'),
    StoreItem(id: 'title:veteran', kind: StoreItemKind.title, name: 'Veteran', price: 0, rewardOnly: true, rarity: Rarity.epic, description: 'Level 50.'),
    StoreItem(id: 'title:elite', kind: StoreItemKind.title, name: 'Elite', price: 0, rewardOnly: true, rarity: Rarity.epic, description: 'Level 75.'),
    StoreItem(id: 'title:legend', kind: StoreItemKind.title, name: 'Legend', price: 0, rewardOnly: true, rarity: Rarity.legendary, description: 'Level 100.'),
  ];

  static const covers = [
    StoreItem(id: 'cover:dawn_peaks', kind: StoreItemKind.cover, name: 'Dawn Peaks', price: 250, description: 'Mountains at first light.'),
    StoreItem(id: 'cover:ocean_sunset', kind: StoreItemKind.cover, name: 'Ocean Sunset', price: 400, description: 'The sun goes down on the sea.'),
    StoreItem(id: 'cover:winter_night', kind: StoreItemKind.cover, name: 'Winter Night', price: 500, description: 'Snowy pines under a full moon.'),
    StoreItem(id: 'cover:city_neon', kind: StoreItemKind.cover, name: 'Neon City', price: 700, description: 'The skyline after dark.'),
    StoreItem(id: 'cover:volcano', kind: StoreItemKind.cover, name: 'Volcano', price: 1000, description: 'Lava glow, embers rising.'),
    StoreItem(
      id: 'cover:galaxy',
      kind: StoreItemKind.cover,
      name: 'Galaxy',
      price: 1600,
      minLevel: 30,
      minOverallTier: 4,
      rarity: Rarity.legendary,
      description: 'Nebulae and twinkling stars. Only from level 30 with an overall Platinum rank.',
    ),
    StoreItem(
      id: 'cover:olympus',
      kind: StoreItemKind.cover,
      name: 'Olympus',
      price: 0,
      minLevel: 50,
      minOverallTier: 5,
      rarity: Rarity.legendary,
      description: 'A golden temple above the clouds. Free at level 50 with an overall Diamond rank.',
    ),
    StoreItem(
      id: 'cover:eclipse',
      kind: StoreItemKind.cover,
      name: 'Eclipse',
      price: 4000,
      minLevel: 40,
      minOverallTier: 4,
      rarity: Rarity.mythic,
      description: 'A total eclipse, its corona shimmering. Mythic: level 40 and overall Platinum.',
    ),
  ];

  static const borders = [
    StoreItem(id: 'border:circuit', kind: StoreItemKind.border, name: 'Circuit', price: 700, description: 'Neon traces, pulsing nodes.'),
    StoreItem(id: 'border:fire', kind: StoreItemKind.border, name: 'Fire', price: 900, description: 'Flames lick the ring.'),
    StoreItem(id: 'border:frost', kind: StoreItemKind.border, name: 'Frost', price: 900, description: 'An icy ring of crystal shards.'),
    StoreItem(
      id: 'border:solaris',
      kind: StoreItemKind.border,
      name: 'Solaris',
      price: 1500,
      minLevel: 25,
      minOverallTier: 3,
      rarity: Rarity.legendary,
      description: 'A ring of turning sun rays. Only from level 25 with an overall Gold rank.',
    ),
    StoreItem(id: 'border:star_shine', kind: StoreItemKind.border, name: 'Star Shine', price: 2500, description: 'Gold, with sparkles in orbit.'),
    StoreItem(
      id: 'border:laurel',
      kind: StoreItemKind.border,
      name: 'Laurel',
      price: 0,
      minLevel: 30,
      minOverallTier: 3,
      rarity: Rarity.epic,
      description: 'A gold laurel wreath. Free at level 30 with an overall Gold rank.',
    ),
    StoreItem(
      id: 'border:champion',
      kind: StoreItemKind.border,
      name: 'Champion',
      price: 0,
      minLevel: 60,
      minOverallTier: 6,
      rarity: Rarity.legendary,
      description: 'Crown and wings. Free at level 60 with an overall Champion rank.',
    ),
    StoreItem(
      id: 'border:void',
      kind: StoreItemKind.border,
      name: 'Void',
      price: 4500,
      minLevel: 50,
      minOverallTier: 5,
      rarity: Rarity.mythic,
      description: 'A black hole\'s swirl. Mythic: level 50 and overall Diamond.',
    ),
  ];

  /// The app's icon on the Home Screen. Spotter's own and the rank plate are everyone's; the bar and the dumbbell are bought. All but
  /// Spotter's own follow the overall rank (see app_icon.dart).
  static const iconSpotter = 'icon:spotter', iconPlate = 'icon:plate', iconBar = 'icon:bar', iconDumbbell = 'icon:dumbbell';
  static const appIcons = [
    StoreItem(id: iconPlate, kind: StoreItemKind.icon, name: 'Rank plate', price: 0, description: 'Your rank\'s emblem on a weight plate. It changes when your overall rank does.'),
    StoreItem(id: iconBar, kind: StoreItemKind.icon, name: 'Your bar', price: 1200, description: 'Every rank you reach loads another plate: one at Iron, nine at Immortal.'),
    StoreItem(id: iconDumbbell, kind: StoreItemKind.icon, name: 'Rank dumbbell', price: 1600, description: 'Your rank\'s crystals for heads. It gets bigger with every rank.'),
    StoreItem(id: iconSpotter, kind: StoreItemKind.icon, name: 'Spotter', price: 0, description: 'Spotter\'s own icon. It shows no rank and never changes.'),
  ];

  /// A title's item, including the season titles (made from their id).
  static StoreItem? titleById(String id) {
    final t = [...titles, ...rewardTitles].where((i) => i.id == id).firstOrNull;
    if (t != null) return t;
    final season = seasonTitleName(id);
    return season == null
        ? null
        : StoreItem(id: id, kind: StoreItemKind.title, name: season, price: 0, rewardOnly: true, rarity: Rarity.legendary, description: 'The top chest of a season.');
  }

  static const boosts = [
    StoreItem(
      id: 'boost:x15_3w',
      kind: StoreItemKind.boost,
      name: '×1.5 XP · 3 workouts',
      price: 100,
      emoji: '⚡',
      multiplier: 1.5,
      boostWorkouts: 3,
      description: 'Your next 3 workouts earn 1.5× XP. XP and level only: never ranks, credits or streaks.',
    ),
    StoreItem(
      id: 'boost:x2_2w',
      kind: StoreItemKind.boost,
      name: '×2 XP · 2 workouts',
      price: 140,
      emoji: '🔥',
      multiplier: 2,
      boostWorkouts: 2,
      description: 'Your next 2 workouts earn double XP. XP and level only: never ranks, credits or streaks.',
    ),
  ];

  static const shield = StoreItem(
    id: 'shield',
    kind: StoreItemKind.shield,
    name: 'Streak shield',
    price: 175,
    emoji: '🛡️',
    description: 'Covers one missed day that would end your streak. Used by itself when needed. Hold up to 2.',
  );

  static const maxShields = 2;

  /// Real-life rewards to start with (editable, deletable).
  static const starterRewards = [
    (name: 'Cheat meal', emoji: '🍔', price: 300, cooldownDays: 7),
    (name: 'Movie night', emoji: '🎬', price: 250, cooldownDays: null),
    (name: 'New gym shirt', emoji: '👕', price: 1000, cooldownDays: 30),
  ];

  static List<StoreItem> themes(List<ThemePack> packs) => [for (final p in packs) themeItem(p)];

  static List<StoreItem> all(List<ThemePack> packs) =>
      [...themes(packs), ...cosmetics, ...mascots, ...boosts, shield, ...titles, ...rewardTitles, ...covers, ...borders, ...appIcons];

  static MascotPerk? perkOf(String? skinId) => mascots.where((m) => m.id == skinId).firstOrNull?.perk;

  static StoreItem? byId(String id, List<ThemePack> packs) {
    final current = legacyBoostIds[id] ?? id; // a retired 24-hour boost: its workout-based replacement
    return all(packs).where((i) => i.id == current).firstOrNull ?? titleById(id);
  }

  /// A readable name for any reward or item id: consumables, titles (season ones too), covers, borders, the rest of the store.
  static String nameOf(String id, List<ThemePack> packs) => Consumable.byId(id)?.label ?? byId(id, packs)?.name ?? id;
}
