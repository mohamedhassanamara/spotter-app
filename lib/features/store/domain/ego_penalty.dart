import 'dart:convert';
import 'dart:math' as math;

/// How hard the ego-lifting penalty bites. Each level keeps the ones before it.
enum PenaltyTier {
  none(0, 'No penalty', 'Clean'),
  xpCut(1, 'Less XP', 'Warned'),
  noDeal(3, 'No deal of the day', 'Marked'),
  lockedLooks(5, 'Themes and special Spotters locked', 'Cursed'),
  deductions(7, 'XP and credits taken', 'Banished');

  const PenaltyTier(this.fromPoints, this.label, this.title);

  /// The meter reading this level starts at.
  final int fromPoints;
  final String label;

  /// The level's name on the Ego Meter ("Cursed").
  final String title;

  /// The meter reading this level ends at (inclusive).
  int get toPoints => index == values.length - 1 ? EgoPenaltyRules.maxPoints : values[index + 1].fromPoints - 1;

  static PenaltyTier of(int points) => values.lastWhere((t) => points >= t.fromPoints);

  bool get cutsXp => index >= xpCut.index;
  bool get hidesDeal => index >= noDeal.index;
  bool get locksLooks => index >= lockedLooks.index;
  bool get deducts => index >= deductions.index;

  /// What the lifter keeps of a workout's set and record XP.
  double get xpFactor => switch (this) {
        none => 1,
        xpCut => 0.75,
        _ => 0.5,
      };

  /// What is restricted at this level, for the Home card.
  List<String> get effects => [
        if (cutsXp) '−${((1 - xpFactor) * 100).round()}% XP from sets and records',
        if (hidesDeal) 'No deal of the day',
        if (locksLooks) 'Themes and special Spotters locked',
        if (deducts) '${EgoPenaltyRules.xpPerEgoSet} XP and ${EgoPenaltyRules.creditsPerEgoSet} credits taken per ego set',
      ];
}

/// The ego-lifting meter: every set that was too heavy (an override below the extended range: `LoggedSet.isEgoSet`) adds points, and
/// they accumulate; clean workouts (no ego set: the suggestion followed, or clean overrides) take points off until it is back at 0.
/// Only live workouts that count (not logged afterwards, not duplicates, enough working sets) move it.
abstract final class EgoPenaltyRules {
  static const perEgoSet = 1;

  /// A clean workout takes this off; one with a clean override takes [cleanOverrideRelief] more.
  static const cleanWorkoutRelief = 1;
  static const cleanOverrideRelief = 1;

  /// The meter never reads more than this, so a few clean workouts always bring it down.
  static const maxPoints = 10;

  /// At [PenaltyTier.deductions], each ego set takes this XP and these credits.
  static const xpPerEgoSet = 25;
  static const creditsPerEgoSet = 5;

  /// The meter after a workout with [egoSets] ego sets and [cleanOverrides] clean overrides.
  static int next(int points, {required int egoSets, required int cleanOverrides}) {
    if (egoSets > 0) return math.min(maxPoints, points + egoSets * perEgoSet);
    return math.max(0, points - cleanWorkoutRelief - (cleanOverrides > 0 ? cleanOverrideRelief : 0));
  }

  /// Clean workouts (each with a clean override) still needed to go from [points] down to below [tier] (0: none).
  static int cleanWorkoutsBelow(int points, PenaltyTier tier) {
    if (points < tier.fromPoints) return 0;
    final over = points - tier.fromPoints + 1;
    return (over / (cleanWorkoutRelief + cleanOverrideRelief)).ceil();
  }
}

/// The meter as stored (settings `ego_penalty`: JSON {points, sessions}). [sessions] are the workouts already counted, so a workout
/// evaluated twice moves it once.
class EgoPenaltyState {
  const EgoPenaltyState({this.points = 0, this.sessions = const []});
  final int points;
  final List<int> sessions;

  static const settingKey = 'ego_penalty';
  static const keepSessions = 50;

  PenaltyTier get tier => PenaltyTier.of(points);

  static EgoPenaltyState decode(String? raw) {
    if (raw == null || raw.isEmpty) return const EgoPenaltyState();
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      return EgoPenaltyState(
        points: (m['points'] as num?)?.toInt() ?? 0,
        sessions: [for (final s in (m['sessions'] as List<dynamic>? ?? const [])) (s as num).toInt()],
      );
    } catch (_) {
      return const EgoPenaltyState();
    }
  }

  String encode() => jsonEncode({'points': points, 'sessions': sessions});

  /// After workout [sessionId]; unchanged when it was already counted.
  EgoPenaltyState after(int sessionId, {required int egoSets, required int cleanOverrides}) {
    if (sessions.contains(sessionId)) return this;
    final kept = [...sessions, sessionId];
    return EgoPenaltyState(
      points: EgoPenaltyRules.next(points, egoSets: egoSets, cleanOverrides: cleanOverrides),
      sessions: kept.length > keepSessions ? kept.sublist(kept.length - keepSessions) : kept,
    );
  }
}
