import '../data/finish_service.dart';

/// The screens after Finish, never more than three: what was done always, Rank when a rank moved, Streak when it grew today.
enum AfterStep { congrats, rank, streak }

List<AfterStep> afterWorkoutSteps(SessionSummary s) => [
      AfterStep.congrats,
      if (s.rankGains.isNotEmpty || s.overallRankUp != null) AfterStep.rank,
      if (s.streakGrew) AfterStep.streak,
    ];

/// The step after [step], or null when it was the last (then Home).
AfterStep? stepAfter(SessionSummary s, AfterStep step) {
  final steps = afterWorkoutSteps(s);
  final i = steps.indexOf(step);
  return i < 0 || i + 1 >= steps.length ? null : steps[i + 1];
}
