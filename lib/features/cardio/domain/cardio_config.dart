/// Every tunable constant of the cardio coach in one place. Formulas and sources: docs/DECISIONS.md
/// ("Cardio: analysis, rank and imports").
abstract final class CardioConfig {
  // ── Max HR ──────────────────────────────────────────────────────────────
  /// Tanaka, Monahan & Seals (2001): HRmax = 208 − 0.7 × age.
  static const double tanakaBase = 208;
  static const double tanakaSlope = 0.7;

  /// Observed max HR looks at workouts from this window.
  static const int maxHrWindowDays = 183;

  /// A reading counts only when [sustainSamples] consecutive samples (each at most
  /// [sustainMaxGapSeconds] apart) are all at least that high: the value used is the highest
  /// rolling minimum, so a one-sample optical-sensor spike can never become the max.
  static const int sustainSamples = 5;
  static const int sustainMaxGapSeconds = 45;

  /// Readings outside this range are sensor artifacts.
  static const double plausibleMinHr = 100;
  static const double plausibleMaxHr = 225;

  /// Observed max HR needs at least this many workouts with HR data...
  static const int minWorkoutsForObserved = 3;

  /// ...and must reach this fraction of the Tanaka value, otherwise the user simply never pushed
  /// hard and the estimate is the safer number.
  static const double minObservedFractionOfTanaka = 0.92;

  /// Never trust an observed max more than this far above Tanaka.
  static const double maxAboveTanaka = 20;

  // ── Zones (Karvonen / heart-rate reserve) ───────────────────────────────
  /// Lower bound of Z1..Z5 and the top of Z5, as a fraction of heart-rate reserve.
  static const List<double> zoneBounds = [0.50, 0.60, 0.70, 0.80, 0.90, 1.00];

  /// Resting HR for zones = mean of the last [rhrAverageDays] days; zones are recomputed weekly.
  static const int rhrAverageDays = 7;
  static const int zoneRecalcDays = 7;

  /// Fallback when Health has no resting HR.
  static const double defaultRestingHr = 65;

  // ── Imported sessions ───────────────────────────────────────────────────
  /// Simplified Edwards TRIMP: minutes in zone × zone number (Edwards 1993).
  static const Map<int, int> zoneWeight = {1: 1, 2: 2, 3: 3, 4: 4, 5: 5};

  /// A session is "steady" (drift is measured) when it lasts at least this long and its heart rate varies little after the settling minutes.
  static const int steadyMinSeconds = 20 * 60;
  static const int driftSettleSeconds = 5 * 60;
  static const double steadyMaxVariation = 0.10;

  /// Workouts of this many days back are offered for import.
  static const int importWindowDays = 30;

  /// The indoor bike heart rate runs lower at the same effort: its zones shift down by this many bpm.
  static const double defaultBikeOffsetBpm = 7;

  // ── Starting level ──────────────────────────────────────────────────────
  static const List<int> runAbilityPoints = [0, 2, 4, 7, 10];
  static const List<int> recencyPoints = [3, 2, 1, 0];
  static const Map<String, int> smokingPoints = {'never': 2, 'quitRecently': 1, 'current': 0};
  /// VO2 max percentile bands: <20, 20–40, 40–60, 60–80, 80+.
  static const List<double> vo2PercentileEdges = [20, 40, 60, 80];
  static const List<int> vo2Points = [0, 1, 2, 3, 4];
  /// Resting HR: ≤55, 56–65, 66–75, >75.
  static const List<double> rhrEdges = [55, 65, 75];
  static const List<int> rhrPoints = [3, 2, 1, 0];
  /// Average minutes of cardio per week over the last 8 weeks: 0, <60, 60–150, 150–300, 300+.
  static const List<double> volumeEdges = [0, 60, 150, 300];
  static const List<int> volumePoints = [0, 1, 2, 3, 4];
  static const int volumeWeeks = 8;

  /// Highest level each current run ability may reach (a points total never overrides what the
  /// body can do today): none, <5, 5–15, 15–30, 30+ min.
  static const List<int> runAbilityLevelCap = [2, 3, 5, 8, 10];
}
