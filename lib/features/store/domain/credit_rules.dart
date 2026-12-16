import 'dart:math' as math;

import 'daily_tasks.dart';

/// Every number of the credits economy in one place (docs/store/STORE.md has the table and the simulation behind it).
/// Credits reward showing up and real progress. Never per set, per minute or per kg (no junk-volume incentive), never for following the
/// coach's suggestions, never for ego sets: an ego-flagged workout still earns its finish reward, nothing more.
abstract final class CreditRules {
  /// A lifting workout pays once it has at least this many working sets.
  static const int minWorkingSets = 6;

  /// Finishing a workout (the base reward; the only thing a workout logged afterwards earns).
  static const int workout = 20;

  /// An imported cardio session of at least [cardioMinMinutes].
  static const int cardio = 10;
  static const int cardioMinMinutes = 20;

  /// Reaching the weekly target (workouts Monday–Sunday, lifting and cardio). The target is a setting; this is its default.
  static const int weeklyTarget = 25;
  static const int defaultWeeklyTargetWorkouts = 3;

  /// Each personal record, at most [maxPrsPaid] per workout.
  static const int pr = 5;
  static const int maxPrsPaid = 2;

  /// Rank-ups: a new division, and a new tier (bigger). Scaled by [tierScale] for the tier reached.
  static const int exerciseDivision = 2, exerciseTier = 6;
  static const int muscleDivision = 3, muscleTier = 8;
  static const int overallDivision = 10, overallTier = 30;

  /// Lift and muscle rank-ups paid per workout (the best ones): a session that moves many ranks at once is still one workout.
  /// The overall rank always pays.
  static const int maxRankStepsPaid = 3;

  /// Higher tiers pay more: Iron × 1.0 … Immortal × 3.0.
  static double tierScale(int tierIndex) => 1 + 0.25 * tierIndex;

  /// Streak milestones (days): each pays once per streak run.
  static const Map<int, int> streakMilestones = {7: 20, 14: 30, 30: 60, 60: 90, 100: 150, 180: 200, 365: 365};

  /// A weekly challenge completed.
  static const int challenge = 15;

  /// An achievement unlocked.
  static const int achievement = 25;

  /// The first workout after at least [comebackDays] without one.
  static const int comeback = 25;
  static const int comebackDays = 7;

  /// A new level: [levelUp] each, and [levelBorder] instead on a level that unlocks a new level border (every 5th).
  static const int levelUp = 15;
  static const int levelBorder = 50;

  /// Hitting the weekly target several weeks in a row: [targetRunPerWeek] × weeks in the run (from the 2nd week, at most
  /// [targetRunMaxWeeks] weeks counted), on top of the weekly target itself.
  static const int targetRunPerWeek = 5;
  static const int targetRunMaxWeeks = 10;

  /// [monthlyWorkouts] workouts (lifting and cardio) in one calendar month.
  static const int monthly = 75;
  static const int monthlyWorkouts = 12;

  /// [cardioWeekMinutes] minutes of imported cardio in one week (Monday–Sunday): the guidelines' weekly dose.
  static const int cardioWeek = 30;
  static const int cardioWeekMinutes = 150;

  /// Credits a day can earn from the everyday rules. Tier rank-ups, achievements and streak milestones are one-off big events and
  /// are not counted (see [CreditReason.capped]).
  static const int dailyCap = 60;

  /// The one-time starting grant: per past workout, capped.
  static const int grantPerWorkout = 5;
  static const int grantCap = 300;
  static int startingGrant(int pastWorkouts) => math.min(grantCap, math.max(0, pastWorkouts) * grantPerWorkout);
}

/// Why credits moved. The name is stored in the ledger's `reason`.
enum CreditReason {
  workout('Workout finished', capped: true),
  cardio('Cardio session', capped: true),
  weeklyTarget('Weekly target reached', capped: true),
  pr('Personal record', capped: true),
  rankDivision('Rank up', capped: true),
  rankTier('New tier', capped: false),
  streak('Streak milestone', capped: false),
  challenge('Weekly challenge', capped: true),
  achievement('Achievement', capped: false),
  comeback('Comeback bonus', capped: true),
  levelUp('Level up', capped: false),
  dailyTask('Daily task', capped: true),
  dailyAll('Daily tasks: all three', capped: true),
  targetRun('Target streak', capped: true),
  monthly('Monthly goal', capped: false),
  cardioWeek('Cardio week', capped: true),
  mascotIncome("Spotter's earnings", capped: false),
  startingGrant('Starting balance', capped: false);

  const CreditReason(this.label, {required this.capped});
  final String label;

  /// Counts toward the daily cap (the everyday rules); one-off big events do not.
  final bool capped;

  static CreditReason? tryParse(String s) => CreditReason.values.where((r) => r.name == s).firstOrNull;
}

/// One reward a rule grants: what for, how much, and the source event that makes it pay only once.
class CreditEarn {
  const CreditEarn({required this.reason, required this.amount, required this.sourceEventId, this.note = ''});
  final CreditReason reason;
  final int amount;
  final String sourceEventId;
  final String note;

  @override
  String toString() => '${reason.name}($amount, $sourceEventId)';
}

enum RankScope { exercise, muscle, overall }

/// A rank that moved up in a workout: a new division, or a new tier.
class RankStep {
  const RankStep({required this.scope, required this.id, required this.name, required this.tierIndex, required this.division, required this.newTier, required this.label});
  final RankScope scope;

  /// The exercise id, the muscle name, or 'overall'.
  final String id;
  final String name;
  final int tierIndex;

  /// Division inside the tier (for the source id: a division pays once).
  final int division;

  /// The tier changed (else only the division did).
  final bool newTier;
  final String label;
}

/// What happened in one finished workout, as far as credits care. Built by FinishService from the same values the after-workout
/// screens show, and by the economy simulation from history.
class WorkoutFacts {
  const WorkoutFacts({
    required this.sessionId,
    required this.name,
    required this.workingSets,
    required this.loggedAfterwards,
    this.duplicate = false,
    this.prExerciseIds = const [],
    this.exerciseNames = const {},
    this.rankSteps = const [],
    this.streakRunStart,
    this.streakBefore = 0,
    this.streakAfter = 0,
    this.workoutsThisWeek = 0,
    this.weeklyTargetWorkouts = CreditRules.defaultWeeklyTargetWorkouts,
    this.weekKey = '',
    this.daysSincePrevious,
    this.achievementKeys = const [],
    this.achievementTitles = const {},
    this.challengeIds = const [],
    this.challengeTitles = const {},
    this.levelBefore = 0,
    this.levelAfter = 0,
    this.targetWeeksInARow = 0,
    this.workoutsThisMonth = 0,
    this.monthKey = '',
    this.dayKey = '',
    this.dailyTasksDone = const [],
    this.dailyTaskCount = 3,
  });

  final int sessionId;
  final String name;
  final int workingSets;

  /// Logged later (Log a past workout): the base reward only, no "today" bonuses.
  final bool loggedAfterwards;

  /// Another finished workout already covers the same time: it never pays twice.
  final bool duplicate;
  final List<String> prExerciseIds;

  /// Exercise id → the name the lifter sees (the ledger note of a record shows the name, never the id).
  final Map<String, String> exerciseNames;
  final List<RankStep> rankSteps;

  /// The first day of the current streak run (yyyy-MM-dd), so a milestone pays once per run.
  final String? streakRunStart;
  final int streakBefore, streakAfter;

  /// Workouts this week (Monday–Sunday) including this one, and the target.
  final int workoutsThisWeek, weeklyTargetWorkouts;
  final String weekKey;

  /// Whole days since the previous workout (null for the first ever).
  final int? daysSincePrevious;
  final List<String> achievementKeys;
  final Map<String, String> achievementTitles;
  final List<int> challengeIds;
  final Map<int, String> challengeTitles;

  /// The level before and after this workout's XP (0: unknown, nothing paid).
  final int levelBefore, levelAfter;

  /// Weeks in a row that hit the weekly target, this one included (counted once this workout hits it).
  final int targetWeeksInARow;

  /// Workouts this calendar month including this one, and the month (yyyy-MM).
  final int workoutsThisMonth;
  final String monthKey;

  /// The day the workout started (yyyy-MM-dd) and which of that day's tasks the day's workouts have done (this one included).
  final String dayKey;
  final List<DailyTaskKind> dailyTasksDone;
  final int dailyTaskCount;
}

/// Weeks in a row (Monday–Sunday, ending with the week starting [week]) with at least [target] workouts in [starts].
int targetWeeksInARow(List<DateTime> starts, {required DateTime week, required int target}) {
  var n = 0;
  var w = week;
  while (n < 520) {
    final end = DateTime(w.year, w.month, w.day + 7);
    final count = starts.where((t) => !t.isBefore(w) && t.isBefore(end)).length;
    if (count < target) break;
    n++;
    w = DateTime(w.year, w.month, w.day - 7);
  }
  return n;
}

/// Level-up rewards for going from [before] to [after]: one per level reached, bigger on a level that unlocks a border.
List<CreditEarn> levelUpEarns(int before, int after) => [
      if (before > 0)
        for (var l = before + 1; l <= after; l++)
          CreditEarn(
            reason: CreditReason.levelUp,
            amount: l % 5 == 0 ? CreditRules.levelBorder : CreditRules.levelUp,
            sourceEventId: 'level:$l',
            note: l % 5 == 0 ? 'Level $l · new border' : 'Level $l',
          ),
    ];

/// The earn rules as a pure function: what a finished workout pays, before the daily cap and the once-per-event check.
class CreditCalculator {
  const CreditCalculator();

  List<CreditEarn> forWorkout(WorkoutFacts f) {
    if (f.duplicate || f.workingSets < CreditRules.minWorkingSets) return const [];
    final out = <CreditEarn>[
      CreditEarn(reason: CreditReason.workout, amount: CreditRules.workout, sourceEventId: 'workout:${f.sessionId}', note: f.name),
    ];
    if (f.loggedAfterwards) return out;

    if (f.daysSincePrevious != null && f.daysSincePrevious! >= CreditRules.comebackDays) {
      out.add(CreditEarn(reason: CreditReason.comeback, amount: CreditRules.comeback, sourceEventId: 'comeback:${f.sessionId}', note: '${f.daysSincePrevious} days off'));
    }
    for (final id in f.prExerciseIds.take(CreditRules.maxPrsPaid)) {
      out.add(CreditEarn(reason: CreditReason.pr, amount: CreditRules.pr, sourceEventId: 'pr:${f.sessionId}:$id', note: f.exerciseNames[id] ?? readableExerciseId(id)));
    }
    int rankPay(RankStep r) {
      final (div, tier) = switch (r.scope) {
        RankScope.exercise => (CreditRules.exerciseDivision, CreditRules.exerciseTier),
        RankScope.muscle => (CreditRules.muscleDivision, CreditRules.muscleTier),
        RankScope.overall => (CreditRules.overallDivision, CreditRules.overallTier),
      };
      return ((r.newTier ? tier : div) * CreditRules.tierScale(r.tierIndex)).round();
    }

    final local = [for (final r in f.rankSteps) if (r.scope != RankScope.overall) r]..sort((a, b) => rankPay(b).compareTo(rankPay(a)));
    final paidSteps = [...local.take(CreditRules.maxRankStepsPaid), ...f.rankSteps.where((r) => r.scope == RankScope.overall)];
    for (final r in paidSteps) {
      final amount = rankPay(r);
      out.add(CreditEarn(
        reason: r.newTier ? CreditReason.rankTier : CreditReason.rankDivision,
        amount: amount,
        // Reaching a rank pays once: dropping back and climbing again does not pay it twice.
        sourceEventId: 'rank:${r.scope.name}:${r.id}:${r.tierIndex}:${r.newTier ? 'tier' : r.division}',
        note: '${r.name}: ${r.label}',
      ));
    }
    if (f.streakRunStart != null) {
      for (final m in CreditRules.streakMilestones.entries) {
        if (f.streakBefore < m.key && f.streakAfter >= m.key) {
          out.add(CreditEarn(reason: CreditReason.streak, amount: m.value, sourceEventId: 'streak:${f.streakRunStart}:${m.key}', note: '${m.key}-day streak'));
        }
      }
    }
    if (f.weekKey.isNotEmpty && f.workoutsThisWeek >= f.weeklyTargetWorkouts && f.workoutsThisWeek - 1 < f.weeklyTargetWorkouts) {
      out.add(CreditEarn(reason: CreditReason.weeklyTarget, amount: CreditRules.weeklyTarget, sourceEventId: 'week:${f.weekKey}', note: '${f.weeklyTargetWorkouts} workouts'));
      if (f.targetWeeksInARow >= 2) {
        final weeks = math.min(f.targetWeeksInARow, CreditRules.targetRunMaxWeeks);
        out.add(CreditEarn(reason: CreditReason.targetRun, amount: CreditRules.targetRunPerWeek * weeks, sourceEventId: 'weekrun:${f.weekKey}', note: '${f.targetWeeksInARow} weeks in a row'));
      }
    }
    if (f.monthKey.isNotEmpty && f.workoutsThisMonth >= CreditRules.monthlyWorkouts && f.workoutsThisMonth - 1 < CreditRules.monthlyWorkouts) {
      out.add(CreditEarn(reason: CreditReason.monthly, amount: CreditRules.monthly, sourceEventId: 'month:${f.monthKey}', note: '${CreditRules.monthlyWorkouts} workouts this month'));
    }
    out.addAll(levelUpEarns(f.levelBefore, f.levelAfter));
    // Daily tasks: each once a day, and a bonus when the day's tasks are all done.
    if (f.dayKey.isNotEmpty) {
      for (final k in f.dailyTasksDone) {
        out.add(CreditEarn(reason: CreditReason.dailyTask, amount: k.credits, sourceEventId: k.sourceFor(f.dayKey), note: k.title));
      }
      if (f.dailyTasksDone.length >= f.dailyTaskCount) {
        out.add(CreditEarn(reason: CreditReason.dailyAll, amount: DailyTaskRules.allDoneBonus, sourceEventId: DailyTaskRules.allDoneSource(f.dayKey), note: 'All of today\'s tasks'));
      }
    }
    for (final id in f.challengeIds) {
      out.add(CreditEarn(reason: CreditReason.challenge, amount: CreditRules.challenge, sourceEventId: 'challenge:$id', note: f.challengeTitles[id] ?? ''));
    }
    for (final k in f.achievementKeys) {
      out.add(CreditEarn(reason: CreditReason.achievement, amount: CreditRules.achievement, sourceEventId: 'achievement:$k', note: f.achievementTitles[k] ?? k));
    }
    return out;
  }

  /// An imported cardio session: the base reward when long enough, plus the weekly target when it completes the week.
  List<CreditEarn> forCardio({
    required String healthWorkoutId,
    required String title,
    required int minutes,
    int workoutsThisWeek = 0,
    int weeklyTargetWorkouts = CreditRules.defaultWeeklyTargetWorkouts,
    String weekKey = '',
    int cardioMinutesThisWeek = 0,
    int workoutsThisMonth = 0,
    String monthKey = '',
  }) {
    if (minutes < CreditRules.cardioMinMinutes) return const [];
    return [
      CreditEarn(reason: CreditReason.cardio, amount: CreditRules.cardio, sourceEventId: 'cardio:$healthWorkoutId', note: title),
      // The week's cardio dose reached with this session (minutes this week include it).
      if (weekKey.isNotEmpty && cardioMinutesThisWeek >= CreditRules.cardioWeekMinutes && cardioMinutesThisWeek - minutes < CreditRules.cardioWeekMinutes)
        CreditEarn(reason: CreditReason.cardioWeek, amount: CreditRules.cardioWeek, sourceEventId: 'cardioweek:$weekKey', note: '${CreditRules.cardioWeekMinutes} minutes this week'),
      if (monthKey.isNotEmpty && workoutsThisMonth >= CreditRules.monthlyWorkouts && workoutsThisMonth - 1 < CreditRules.monthlyWorkouts)
        CreditEarn(reason: CreditReason.monthly, amount: CreditRules.monthly, sourceEventId: 'month:$monthKey', note: '${CreditRules.monthlyWorkouts} workouts this month'),
      if (weekKey.isNotEmpty && workoutsThisWeek >= weeklyTargetWorkouts && workoutsThisWeek - 1 < weeklyTargetWorkouts)
        CreditEarn(reason: CreditReason.weeklyTarget, amount: CreditRules.weeklyTarget, sourceEventId: 'week:$weekKey', note: '$weeklyTargetWorkouts workouts'),
    ];
  }
}

/// A readable name for an exercise id when its name is unknown: `sp_assisted_pull_up_machine` → `Assisted pull up machine`,
/// `Seated_Cable_Rows` → `Seated Cable Rows`. Ledger rows written before notes carried names still read well.
String readableExerciseId(String id) {
  var s = id.replaceFirst(RegExp(r'^(sp|custom|user)_'), '').replaceAll(RegExp(r'[_\-]+'), ' ').trim();
  if (s.isEmpty) return id;
  return s[0].toUpperCase() + s.substring(1);
}

/// What a ledger note shows: record notes written as exercise ids (older rows) read as names.
String creditNoteText(String reason, String note) =>
    reason == CreditReason.pr.name && note.isNotEmpty && !note.contains(' ') && note.contains('_') ? readableExerciseId(note) : note;

/// The daily cap: [earns] in order, each capped rule trimmed so the day's capped total stays at [CreditRules.dailyCap].
/// [alreadyToday] is what capped rules have paid today so far. Returns (earn, amount paid) pairs.
List<(CreditEarn, int)> applyDailyCap(List<CreditEarn> earns, {required int alreadyToday, int cap = CreditRules.dailyCap}) {
  var used = alreadyToday;
  return [
    for (final e in earns)
      if (!e.reason.capped)
        (e, e.amount)
      else
        () {
          final pay = math.max(0, math.min(e.amount, cap - used));
          used += pay;
          return (e, pay);
        }(),
  ];
}
