import '../../../core/theme/theme_pack.dart';

/// Where an item sits in the store.
enum StoreSection { themes, spotter, boosts, shields }

enum StoreItemKind { theme, cosmetic, boost, shield }

/// The body part a Spotter cosmetic is worn on (one item per slot).
enum CosmeticSlot { head, neck, wrists, back, top }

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

  bool get consumable => kind == StoreItemKind.boost || kind == StoreItemKind.shield;
  bool inSeason(DateTime now) => season == null || season!.contains(now.month);
}

/// Feature flag for the Spotter cosmetics (the companion's rig must be present: it is on this branch).
abstract final class StoreFlags {
  static const bool spotterCosmetics = true;
}

/// The store's stock. Theme prices: simple palettes about 1–2 weeks of training, premium packs about 1–2 months.
abstract final class StoreCatalog {
  static const simpleThemePrice = 250;
  static const premiumThemePrice = 1000;

  static StoreItem themeItem(ThemePack t) => StoreItem(
        id: 'theme:${t.id}',
        kind: StoreItemKind.theme,
        name: t.name,
        price: t.id == ThemePack.mintDark.id ? 0 : (t.premium ? premiumThemePrice : simpleThemePrice),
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

  static List<StoreItem> all(List<ThemePack> packs) => [...themes(packs), ...cosmetics, ...boosts, shield];

  static StoreItem? byId(String id, List<ThemePack> packs) => all(packs).where((i) => i.id == id).firstOrNull;
}
