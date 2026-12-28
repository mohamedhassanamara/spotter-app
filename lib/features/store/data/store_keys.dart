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

  /// The profile's title, cover and special border (item ids; absent: none).
  static const equippedTitle = 'profile_title';
  static const equippedCover = 'profile_cover';
  static const equippedBorder = 'profile_border';

  /// The app icon set on the Home Screen (an item id; absent: the rank plate).
  static const appIcon = 'app_icon';

  /// My Card: the name shown on it and the photo picked from the gallery (a file in the app's documents).
  static const profileName = 'profile_name';
  static const profilePhoto = 'profile_photo';

  /// The achievement badges on My Card: up to three track ids, comma separated (`sessions,prs`).
  static const equippedBadges = 'profile_badges';

  /// The Monday of the week the Phoenix Spotter last gave a shield.
  static const phoenixWeek = 'store_phoenix_week';
}
