/// Settings keys of the store (app_settings).
abstract final class StoreKeys {
  /// The equipped theme's id (`assets/themes/<id>.json`).
  static const equippedTheme = 'store_equipped_theme';

  /// JSON {slot: cosmetic id} of what Spotter wears.
  static const equippedCosmetics = 'store_equipped_cosmetics';

  /// Workouts per week (Monday–Sunday) for the weekly-target credits.
  static const weeklyTarget = 'credits_weekly_target';

  /// When Spotter was last left (ms since epoch): the Tycoon Spotter pays for the hours away.
  static const awaySince = 'store_away_since';

  /// The starter real-life rewards were added once (deleting them all must not bring them back).
  static const rewardsSeeded = 'store_rewards_seeded';

  /// JSON {day, item, pct}: today's deal, drawn once a day (buying something else doesn't move it).
  static const dealOfDay = 'store_deal_of_day';
}
