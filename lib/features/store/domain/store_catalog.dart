import 'dart:math' as math;

import '../../../core/theme/theme_pack.dart';
import 'credit_rules.dart';

/// Where an item sits in the store.
enum StoreSection { themes, spotter, mascots, boosts, shields }

enum StoreItemKind { theme, cosmetic, mascot, boost, shield }

/// The body part a Spotter cosmetic is worn on (one item per slot).
/// [skin] holds the special Spotter (one at a time; any character).
enum CosmeticSlot { head, neck, wrists, back, top, skin }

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
    this.boostHours,
    this.minOverallTier,
    this.season,
    this.bundledWith,
    this.perk,
    this.listPrice,
    this.dealPercent,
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

  /// Boosts: the XP multiplier and how long it runs (a number of workouts or hours).
  final double? multiplier;
  final int? boostWorkouts, boostHours;

  /// Only for lifters whose overall rank has reached this tier (the cape).
  final int? minOverallTier;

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
        multiplier: multiplier, boostWorkouts: boostWorkouts, boostHours: boostHours, minOverallTier: minOverallTier, season: season,
        bundledWith: bundledWith, perk: perk, listPrice: listPrice ?? price, dealPercent: percent,
      );

  bool get consumable => kind == StoreItemKind.boost || kind == StoreItemKind.shield;
  bool inSeason(DateTime now) => season == null || season!.contains(now.month);
}

/// What a special Spotter does while equipped. Numbers in [MascotPerks].
enum MascotPerk {
  lucky('Lucky', 'Each workout has a 1 in 4 chance of bonus XP: +25% to +100% of the workout\'s XP.'),
  stargazer('Stargazer', '+10% XP on every workout.'),
  rebirth('Rebirth', 'Streak milestones and comeback bonuses pay 50% more credits.'),
  tycoon('Tycoon', 'Earns credits while you are away: 1 per hour, up to 8 a day, collected when you open Spotter.');

  const MascotPerk(this.label, this.blurb);
  final String label, blurb;
}

/// The numbers behind the perks.
abstract final class MascotPerks {
  static const double luckyChance = 0.25;
  static const double luckyMin = 0.25, luckyMax = 1.0;
  static const double stargazer = 0.10;
  static const double rebirth = 1.5;
  static const int tycoonPerHour = 1;
  static const int tycoonPerDay = 8;
}

/// The XP a perk adds to a workout that earned [xpBase]: Stargazer always +10%; Lucky, 1 time in 4, +25–100%. Decided by [seed] (the
/// session id), so evaluating the same workout again gives the same answer.
int perkBonusXp(MascotPerk? perk, int xpBase, {required int seed}) {
  if (xpBase <= 0) return 0;
  switch (perk) {
    case MascotPerk.stargazer:
      return (xpBase * MascotPerks.stargazer).round();
    case MascotPerk.lucky:
      final r = math.Random(seed * 7919 + 17);
      if (r.nextDouble() >= MascotPerks.luckyChance) return 0;
      final f = MascotPerks.luckyMin + r.nextDouble() * (MascotPerks.luckyMax - MascotPerks.luckyMin);
      return (xpBase * f).round();
    default:
      return 0;
  }
}

/// Rebirth (the Phoenix): streak milestones and comebacks pay 50% more.
List<CreditEarn> applyRebirth(MascotPerk? perk, List<CreditEarn> earns) => perk != MascotPerk.rebirth
    ? earns
    : [
        for (final e in earns)
          if (e.reason == CreditReason.streak || e.reason == CreditReason.comeback)
            CreditEarn(reason: e.reason, amount: (e.amount * MascotPerks.rebirth).round(), sourceEventId: e.sourceEventId, note: '${e.note} · Rebirth +50%')
          else
            e,
      ];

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

  static int themePrice(ThemePack t) => t.id == ThemePack.mintDark.id
      ? 0
      : switch (t.tier) {
          ThemeTier.simple => simpleThemePrice,
          ThemeTier.premium => premiumThemePrice,
          ThemeTier.legendary => legendaryThemePrice,
        };

  static StoreItem themeItem(ThemePack t) => StoreItem(
        id: 'theme:${t.id}',
        kind: StoreItemKind.theme,
        name: t.name,
        price: themePrice(t),
        description: t.tagline,
        themeId: t.id,
      );

  static const cosmetics = [
    StoreItem(id: 'cos:headband_classic', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.head, name: 'Classic headband', price: 150, emoji: '🎽', description: 'Coral terry headband. Old-school.'),
    StoreItem(id: 'cos:cap', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.head, name: 'Gym cap', price: 200, emoji: '🧢', description: 'A cap, brim forward.'),
    StoreItem(id: 'cos:sweatbands', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.wrists, name: 'Sweatbands', price: 120, emoji: '💪', description: 'A pair for the wrists.'),
    StoreItem(id: 'cos:chain', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.neck, name: 'Gold chain', price: 350, emoji: '📿', description: 'Swaps the whistle for some shine.'),
    StoreItem(
      id: 'cos:cape',
      kind: StoreItemKind.cosmetic,
      slot: CosmeticSlot.back,
      name: 'Champion cape',
      price: 750,
      emoji: '🦸',
      description: 'For high ranks only: overall Diamond or above.',
      minOverallTier: 5,
    ),
    StoreItem(id: 'cos:santa_hat', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.head, name: 'Santa hat', price: 180, emoji: '🎅', description: 'Seasonal: December only.', season: {12}),
    StoreItem(id: 'cos:beanie', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.head, name: 'Winter beanie', price: 160, emoji: '🧶', description: 'Seasonal: November to February.', season: {11, 12, 1, 2}),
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
  ];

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
      id: 'boost:x2_24h',
      kind: StoreItemKind.boost,
      name: '×2 XP · 24 hours',
      price: 140,
      emoji: '🔥',
      multiplier: 2,
      boostHours: 24,
      description: 'Double XP for 24 hours from now. XP and level only: never ranks, credits or streaks.',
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

  static List<StoreItem> all(List<ThemePack> packs) => [...themes(packs), ...cosmetics, ...mascots, ...boosts, shield];

  static MascotPerk? perkOf(String? skinId) => mascots.where((m) => m.id == skinId).firstOrNull?.perk;

  static StoreItem? byId(String id, List<ThemePack> packs) => all(packs).where((i) => i.id == id).firstOrNull;
}
