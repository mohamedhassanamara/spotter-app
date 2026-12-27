import 'cardio_goal.dart';

/// Constants of the plan generator. Rationale for each: docs/DECISIONS.md.
abstract final class PlanConfig {
  static const int warmupMin = 5;
  static const int cooldownMin = 5;

  /// Simplified Edwards TRIMP: minutes in zone × weight.
  static const Map<int, int> zoneWeight = {1: 1, 2: 2, 3: 3, 4: 4, 5: 5};

  /// Every 4th week is an easy week at about 70 % of the load.
  static const int easyWeekEvery = 4;
  static const double easyWeekFactor = 0.70;

  /// Weekly load may rise by at most 10 %, or by [lowVolumeAllowance] load points when that is
  /// larger (only matters under 150 points a week, where 10 % is less than one session step).
  static const double loadGrowthCap = 0.10;
  static const double lowVolumeAllowance = 15;

  /// No session may be more than this many steps above last week's top step.
  static const int maxLadderStepsPerWeek = 1;

  /// Heavier than this (kg) the first four weeks avoid running (joint load).
  static const double heavyBodyKg = 100;

  /// Health goals: hard work unlocks after this many weeks of Zone 2.
  static const int healthHardUnlockWeek = 5;
  static const int healthCycleWeeks = 12;

  /// Distance goals.
  static const Map<RaceGoal, int> peakLongRunMin = {
    RaceGoal.r3k: 30,
    RaceGoal.r5k: 45,
    RaceGoal.r10k: 70,
    RaceGoal.half: 110,
    RaceGoal.marathon: 165,
  };
  static const Map<RaceGoal, List<double>> taperFactors = {
    RaceGoal.r3k: [0.6],
    RaceGoal.r5k: [0.6],
    RaceGoal.r10k: [0.6],
    RaceGoal.half: [0.75, 0.55],
    RaceGoal.marathon: [0.8, 0.6, 0.45],
  };
  static const int peakWeeks = 2;

  /// A distance goal needs the user to reach this ladder step (the running they must be able to
  /// do before the goal's own build starts): 3K = 20 min of run-walk (step 5), 5K = 30 min of
  /// run-walk (step 7), longer goals = continuous running (step 9).
  static const Map<RaceGoal, int> goalReadyStep = {
    RaceGoal.r3k: 5,
    RaceGoal.r5k: 7,
    RaceGoal.r10k: 9,
    RaceGoal.half: 9,
    RaceGoal.marathon: 9,
  };

  /// Minimum weeks = weeks to reach [goalReadyStep] (simulated by the generator under the load
  /// rule) + these build / peak / taper weeks. The shortest plan assumes the user adapts well
  /// every week; the longest assumes the nominal progression.
  static const Map<RaceGoal, int> buildWeeksAfterReady = {
    RaceGoal.r3k: 2,
    RaceGoal.r5k: 3,
    RaceGoal.r10k: 8,
    RaceGoal.half: 14,
    RaceGoal.marathon: 22,
  };

  /// Level bands: 1–2, 3–5, 6–8, 9–10.
  static int levelBand(int level) => level <= 2 ? 0 : level <= 5 ? 1 : level <= 8 ? 2 : 3;

  /// Health goals: weekly Zone 2 minutes the plan builds toward (the larger of the chosen goals).
  static const Map<HealthGoal, int> weeklyTargetMin = {
    HealthGoal.generalHealth: 150,
    HealthGoal.vo2Max: 150,
    HealthGoal.aerobicBase: 200,
    HealthGoal.weightLoss: 225,
    HealthGoal.stamina: 240,
    HealthGoal.explosiveness: 150,
  };
  static const int maxSessionMainMin = 75;

  /// Starting main minutes of a steady session by level band.
  static const List<int> startSteadyMin = [15, 20, 25, 30];

  /// Quality ladders: (reps, work minutes, recovery minutes).
  static const List<(int, int, int)> tempoLadder = [(2, 6, 3), (2, 8, 3), (3, 8, 3), (2, 12, 3), (1, 20, 0), (1, 25, 0)];
  static const List<(int, int, int)> intervalLadder = [(4, 2, 2), (5, 2, 2), (5, 3, 3), (6, 3, 3), (4, 4, 3), (5, 4, 3)];
  /// Sprint progression, one lever at a time: more sprints → longer sprints → shorter rest.
  /// (reps, sprint seconds, rest seconds)
  static const List<(int, int, int)> sprintLadder = [
    (6, 10, 180), (7, 10, 180), (8, 10, 180), (10, 10, 180), (10, 15, 180), (10, 20, 180), (10, 20, 150), (10, 20, 120), (10, 20, 90),
  ];

  /// Sprints unlock after this many weeks of Zone 2 base (or at once when the Engine is Flame or higher).
  static const int sprintUnlockWeek = 5;

  /// Stamina plans stretch the weekly long session further.
  static const double staminaLongFactor = 2.0;
  static const int staminaMaxMainMin = 90;

  static const List<(int, int, int)> pushEaseLadder = [(4, 2, 2), (5, 2, 2), (4, 3, 2), (5, 3, 2), (4, 4, 2), (5, 4, 2)];
}
