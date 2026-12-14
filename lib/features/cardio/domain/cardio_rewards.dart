/// XP for cardio: easy minutes count a little, hard minutes more. Calibrated against lifting (10 XP per working set, a typical
/// session 15–25 sets = 150–250 XP): a 30 min easy session earns 180 and a 45 min one 285, a hard 40 min session more.
const Map<int, int> cardioXpPerMinute = {1: 4, 2: 7, 3: 10, 4: 13, 5: 16};

int cardioXp(Map<int, double> zoneMinutes) {
  var xp = 0.0;
  for (final e in zoneMinutes.entries) {
    xp += e.value * (cardioXpPerMinute[e.key] ?? 0);
  }
  return xp.round();
}

/// A session with no heart rate is rewarded as if it had been spent in Zone 2.
Map<int, double> assumedZoneMinutes(int durationSec) => {2: durationSec / 60};
