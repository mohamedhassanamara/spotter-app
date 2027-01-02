/// Pure training models shared by the coach, ranks and gamification logic.
library;

/// RPE assumed when the lifter didn't log one, for a set outside a program slot. A set of a program slot that was logged without
/// effort counts at the slot's prescribed effort instead ([LoggedSet.slotRir]: failure for an F slot).
const double defaultRpe = 9.0;

/// RPE at or above which an override set counts as an ego set.
const double egoRpeThreshold = 9.5;

/// Estimated 1RM: Epley on effective reps, `weight × (1 + (reps + RIR) / 30)` with RIR = 10 − RPE.
double estimateOneRm(double weight, int reps, double? rpe) {
  if (reps <= 0 || weight <= 0) return 0;
  final rir = 10 - (rpe ?? defaultRpe);
  return weight * (1 + (reps + rir) / 30);
}

class RepRange {
  const RepRange(this.min, this.max) : assert(min <= max);
  final int min;
  final int max;

  /// How far [reps] is outside this range, relative to the nearest end (0 inside): 20 reps against 4–6 is 2.3, 5 reps against 20 is 0.75.
  double distanceTo(int reps) {
    if (reps < min) return (min - reps) / (min < 1 ? 1 : min);
    if (reps > max) return (reps - max) / (max < 1 ? 1 : max);
    return 0;
  }

  /// A set with no stored range of its own belongs to a slot only when its reps are within this distance of it.
  static const double slotTolerance = 0.5;

  static const compound = RepRange(6, 10);
  static const isolation = RepRange(10, 15);

  @override
  String toString() => min == max ? '$min' : '$min–$max';

  @override
  bool operator ==(Object other) => other is RepRange && other.min == min && other.max == max;

  @override
  int get hashCode => Object.hash(min, max);
}

/// One logged set. Weight is the external load in kg (added load for bodyweight lifts).
class LoggedSet {
  const LoggedSet({
    required this.weight,
    required this.reps,
    this.rpe,
    this.isWarmup = false,
    this.isOverride = false,
    this.suggestedWeight,
    this.completed = true,
    this.isDrop = false,
    this.isMyo = false,
    this.isHold = false,
    this.partials = false,
    this.targetMin,
    this.targetMax,
    this.targetRir,
    this.slotRir,
    this.fullWeight,
    this.fullReps,
    this.fullRir,
  });

  final double weight;
  final int reps;
  final double? rpe;
  final bool isWarmup;
  final bool isOverride;
  final double? suggestedWeight;
  final bool completed;

  /// A drop set: counts for volume, never for e1RM, ranks, PRs or progression.
  final bool isDrop;

  /// A myo-rep cycle after the last set: counts for volume like a drop set.
  final bool isMyo;

  /// A weighted static hold; [reps] holds the seconds, so it adds no volume.
  final bool isHold;

  /// "+ partials" (section 7): partial reps after the last full rep. Informational; reps are full reps.
  final bool partials;

  /// Drop, myo or hold: a technique follow-up, never a working set for e1RM, ranks, PRs or progression.
  bool get isFollowUp => isDrop || isMyo || isHold;

  /// weight × reps (0 for a static hold).
  double get tonnage => isHold ? 0 : weight * reps;

  /// The prescribed rep range of this set, when known.
  final int? targetMin;
  final int? targetMax;

  /// Reps in reserve prescribed for this set (0 = to failure), when known.
  final int? targetRir;

  /// The reps in reserve prescribed by the program slot this set belongs to (its own stored value; null outside a program slot).
  /// It is what a set logged without effort counts as.
  final int? slotRir;

  /// Last time's set, when a Yellow or Red day planned this one lighter (or ending earlier); null on any other set.
  final double? fullWeight;
  final int? fullReps;

  /// The reps in reserve the set is normally prescribed (on a lighter day [slotRir] is today's).
  final int? fullRir;

  /// Done as the lighter set it was planned as. Lifting last time's weight after all is a normal set again.
  bool get isLighter {
    final w = fullWeight;
    if (w == null) return false;
    if (weight < w - 0.01) return true;
    final plannedLighter = suggestedWeight != null && suggestedWeight! < w - 0.01;
    return !plannedLighter && reps < (fullReps ?? 0);
  }

  /// The set it stands for: what it would have been on a normal day, for progression.
  LoggedSet get asFull => !isLighter
      ? this
      : LoggedSet(weight: fullWeight!, reps: fullReps ?? reps, suggestedWeight: fullWeight, completed: completed, targetMin: targetMin, targetMax: targetMax, targetRir: fullRir, slotRir: fullRir);

  /// Completed, not a warm-up (drop sets included: they count for volume).
  bool get isWorking => !isWarmup && completed;

  /// The logged effort; when none was logged, the slot's prescribed effort (failure for an F slot), else [defaultRpe] (outside a program slot).
  double get effectiveRpe => rpe ?? (slotRir != null ? (10 - slotRir!).toDouble() : defaultRpe);

  /// A lighter day's set is not judged by the range: it may end early on purpose.
  bool get belowRange => targetMin != null && !isLighter && reps < targetMin!;

  /// Reps under the bottom of the range that are still allowed: a 10-rep target accepts 9–11.
  static const int egoRepSlack = 1;

  /// Below the extended range: more than [egoRepSlack] reps under the bottom (8 on a 10-rep target).
  bool get belowExtendedRange => targetMin != null && reps < targetMin! - egoRepSlack;

  /// Ego lifting (section 7): load above the suggestion *and* reps below the extended range, i.e. it was too heavy.
  /// One rep short of the range is fine; going to failure inside the range is never ego lifting. Penalized (ego_penalty.dart).
  bool get isEgoSet => isOverride && belowExtendedRange;

  /// A clean override: heavier than the suggestion and still inside the rep range (or above it), whatever the effort.
  /// A real gain: it earns bonus XP ([XpRules.perCleanOverride]) and eases the ego penalty.
  bool get isCleanOverride => isOverride && isWorking && !isFollowUp && targetMin != null && !belowRange;

  /// A good override: heavier than the suggestion (more than 5 %) and still inside the rep range (or above it) at the
  /// prescribed effort. It counts as disciplined, progression accepts the weight, and it is never an ego flag.
  bool get isGoodOverride =>
      isOverride && isWorking && !isFollowUp && targetMin != null && !belowRange && (rpe == null || targetRir == null || rpe! <= 10 - targetRir! + 1e-9);

  /// Valid for ranks and PRs: a completed working set that isn't a drop set, an ego set or a lighter day's set.
  bool get isValidForRecords => isWorking && !isFollowUp && !isEgoSet && !isLighter;

  /// e1RM including [bodyweight] for bodyweight-loaded lifts.
  double e1rm({double bodyweight = 0}) => estimateOneRm(weight + bodyweight, reps, effectiveRpe);

  /// Discipline: load within ±5 % of the suggestion and reps inside the prescribed range, or a good override.
  bool get isDisciplined => followedSuggestion || isGoodOverride;

  /// Within ±5 % of the suggestion and reps inside the prescribed range.
  /// On a lighter day, anything from today's weight up to last time's is what the coach asked for.
  bool get followedSuggestion => fullWeight != null && suggestedWeight != null
      ? followsSuggestion(weight, suggestedWeight) || followsSuggestion(weight, fullWeight) || (weight > suggestedWeight! && weight < fullWeight!)
      : followsSuggestion(weight, suggestedWeight) && !belowRange && (targetMax == null || reps <= targetMax!);
}

/// ±5 % tolerance. A suggestion of 0 kg (bodyweight) is followed only by 0 kg.
bool followsSuggestion(double weight, double? suggested) {
  if (suggested == null) return false;
  if (suggested <= 0) return weight <= 0;
  return (weight - suggested).abs() <= suggested * 0.05 + 1e-9;
}

/// The one-tap effort selector (section 7). Stored as RPE; never shown as RPE.
enum Effort {
  failure('F', 10),
  oneLeft('1', 9),
  twoLeft('2', 8),
  threePlus('3+', 7);

  const Effort(this.label, this.rpe);
  final String label;
  final double rpe;

  Effort get next => values[(index + 1) % values.length];

  /// From a prescribed RIR (0 = failure).
  static Effort fromRir(int? rir) => switch (rir) {
        null => twoLeft,
        <= 0 => failure,
        1 => oneLeft,
        2 => twoLeft,
        _ => threePlus,
      };

  static Effort? fromRpe(double? rpe) {
    if (rpe == null) return null;
    if (rpe >= 9.75) return failure;
    if (rpe >= 8.75) return oneLeft;
    if (rpe >= 7.75) return twoLeft;
    return threePlus;
  }
}

/// How the coach framed a session for one exercise; stored with each session exercise.
enum SuggestionKind {
  calibration,
  seeded,
  increase,
  addReps,
  reduce,
  plateauDeload,
  egoFreeze,
  none;

  /// Sessions where the load was deliberately reduced (used by the "Comeback" achievement).
  bool get isDeload => this == reduce || this == plateauDeload || this == egoFreeze;

  static SuggestionKind fromName(String? name) {
    for (final k in values) {
      if (k.name == name) return k;
    }
    return none;
  }
}

/// All sets of one exercise within one finished session.
class ExerciseSessionLog {
  const ExerciseSessionLog({
    required this.sessionId,
    required this.date,
    required this.sets,
    this.suggestionKind = SuggestionKind.none,
    this.techniqueDay = false,
  });

  final int sessionId;
  final DateTime date;
  final List<LoggedSet> sets;
  final SuggestionKind suggestionKind;

  /// The coach cut load for low readiness (Red). Such sessions aren't used as the progression base.
  final bool techniqueDay;

  /// Working sets for progression and e1RM: completed, not warm-ups, not drop sets.
  List<LoggedSet> get workingSets => sets.where((s) => s.isWorking && !s.isFollowUp).toList();

  bool get hasWorkingSets => sets.any((s) => s.isWorking && !s.isFollowUp);

  /// Heaviest working weight of the session.
  /// Heaviest working weight (may be negative for assisted lifts); 0 without working sets.
  double get topWeight {
    final w = workingSets;
    if (w.isEmpty) return 0;
    return w.map((s) => s.weight).reduce((a, b) => a > b ? a : b);
  }

  List<LoggedSet> get topSets => workingSets.where((s) => s.weight == topWeight).toList();

  double bestE1rm({double bodyweight = 0, bool validOnly = false}) {
    var best = 0.0;
    for (final s in workingSets) {
      if (validOnly && !s.isValidForRecords) continue;
      final e = s.e1rm(bodyweight: bodyweight);
      if (e > best) best = e;
    }
    return best;
  }

  /// A Yellow or Red day done lighter: at least one set was.
  bool get isLighter => workingSets.any((s) => s.isLighter);

  /// Even the first set was lighter: says nothing about the next weight.
  bool get startsLighter => workingSets.firstOrNull?.isLighter ?? false;

  /// The same session with each lighter set as the set it stands for.
  ExerciseSessionLog get asFull => isLighter
      ? ExerciseSessionLog(sessionId: sessionId, date: date, suggestionKind: suggestionKind, techniqueDay: techniqueDay, sets: [for (final s in sets) s.asFull])
      : this;

  bool get hasOverrides => workingSets.any((s) => s.isOverride);

  /// Overrides that were not good ones (reps fell below the range, or beyond the prescribed effort).
  bool get hasBadOverrides => workingSets.any((s) => s.isOverride && !s.isGoodOverride);

  bool get hasEgoOverrides => workingSets.any((s) => s.isEgoSet);

  /// Drop sets and myo cycles included; static holds add none.
  double get volume => sets.where((s) => s.isWorking).fold<double>(0, (v, s) => v + s.tonnage);
}
