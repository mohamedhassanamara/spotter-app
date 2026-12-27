import '../data/finish_service.dart';

/// The screens after Finish, in order: Congratulations always, Rank when a rank moved, Streak when today's workout grew the streak,
/// and last what it all paid (XP, the level and the credits), when it paid anything.
enum AfterStep { congrats, rank, streak, rewards }

List<AfterStep> afterWorkoutSteps(SessionSummary s) => [
      AfterStep.congrats,
      if (s.rankGains.isNotEmpty || s.overallRankUp != null) AfterStep.rank,
      if (s.streakGrew) AfterStep.streak,
      if (s.xpTotal > 0 || s.creditsTotal > 0) AfterStep.rewards,
    ];

/// The step after [step], or null when it was the last (then Home).
AfterStep? stepAfter(SessionSummary s, AfterStep step) {
  final steps = afterWorkoutSteps(s);
  final i = steps.indexOf(step);
  return i < 0 || i + 1 >= steps.length ? null : steps[i + 1];
}

/// The two lines that slam onto the screen when a workout is over. Records are named; a workout with ego sets and no record gets no praise
/// it did not earn; the others take turns. Ranks and levels are never given away here: their own screens reveal them.
(String, String) finishHeadline(SessionSummary s) {
  if (s.prs.length > 1) return ('${s.prs.length} NEW', 'RECORDS!');
  if (s.prs.length == 1) return ('NEW', 'RECORD!');
  if (s.egoSets > 0) return ('WORKOUT', 'DONE');
  const lines = [('STRONG', 'WORK!'), ('SOLID', 'SESSION!'), ('REPS', 'EARNED!'), ('IRON', 'MOVED!')];
  return lines[s.sessionId.abs() % lines.length];
}

/// What gets the full-screen rank-up, the hero first: the overall rank when it moved up, otherwise the best lift that reached a new tier.
/// The other lifts that went up follow it. Empty when there is no such moment (new divisions of lifts play in the list).
List<RankChange> rankMoment(SessionSummary s) {
  final lifts = s.rankUps.where((r) => r.scope == RankChangeScope.exercise).toList()..sort((a, b) => b.toScore.value.compareTo(a.toScore.value));
  bool newTier(RankChange r) => r.fromScore!.tier != r.toScore.tier;
  final hero = s.overallRankUp ?? lifts.where(newTier).firstOrNull;
  return hero == null ? const [] : [hero, ...lifts.where((r) => !identical(r, hero))];
}
