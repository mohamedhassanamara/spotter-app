/// Settings keys of the store (app_settings).
abstract final class StoreKeys {
  /// The equipped theme's id (`assets/themes/<id>.json`).
  static const equippedTheme = 'store_equipped_theme';

  /// JSON {slot: cosmetic id} of what Spotter wears.
  static const equippedCosmetics = 'store_equipped_cosmetics';

  /// Workouts per week (Monday–Sunday) for the weekly-target credits.
  static const weeklyTarget = 'credits_weekly_target';

  /// The starter real-life rewards were added once (deleting them all must not bring them back).
  static const rewardsSeeded = 'store_rewards_seeded';
}
