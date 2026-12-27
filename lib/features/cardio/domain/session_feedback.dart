import 'dart:math' as math;

import 'message_library.dart';
import 'session_analysis.dart';
import 'session_score.dart';

/// Which message group fits the result, most specific first. The text comes from the bundled library (`assets/cardio_messages.json`);
/// there are no AI calls.
abstract final class FeedbackConfig {
  static const int comebackDays = 10;
  static const double highDriftPct = 5;
  static const int longMinutes = 75;
  static const int hardScore = 60;
  static const double goodRecoveryBpm = 25;
  static const double mostlyEasyPct = 70;
}

String feedbackCategory({required SessionAnalysis analysis, required SessionScore score, int? daysSincePrevious, Set<PersonalBest> bests = const {}}) {
  if (!analysis.hasHeartRate) return 'no_hr';
  if (daysSincePrevious != null && daysSincePrevious >= FeedbackConfig.comebackDays) return 'comeback';
  if ((analysis.hrDriftPct ?? 0) >= FeedbackConfig.highDriftPct) return 'high_drift';
  if (bests.isNotEmpty) return 'personal_best';
  if (analysis.minutes >= FeedbackConfig.longMinutes) return 'long_session';
  if (score.score >= FeedbackConfig.hardScore) return 'hard_session';
  if ((analysis.hrRecovery1m ?? 0) >= FeedbackConfig.goodRecoveryBpm) return 'good_recovery';
  if ((analysis.easyPct ?? 0) >= FeedbackConfig.mostlyEasyPct && (analysis.mainZone ?? 9) <= 2) return 'mostly_easy';
  return 'solid';
}

/// The numbers a message can mention. A variant whose placeholder is missing here is skipped.
Map<String, Object> feedbackVars({required SessionAnalysis analysis, required SessionScore score, int? daysSincePrevious, Set<PersonalBest> bests = const {}}) => {
      'minutes': analysis.minutes.round(),
      'score': score.score,
      'label': score.label.label,
      if (analysis.load != null) 'load': analysis.load!.round(),
      if (analysis.avgHr != null) 'avg_hr': analysis.avgHr!.round(),
      if (analysis.maxHr != null) 'max_hr': analysis.maxHr!.round(),
      if (analysis.mainZone != null) 'zone': analysis.mainZone!,
      if (analysis.mainZonePct != null) 'zone_pct': analysis.mainZonePct!.round(),
      if (analysis.easyPct != null) 'easy_pct': analysis.easyPct!.round(),
      if (analysis.hrDriftPct != null) 'drift': analysis.hrDriftPct!.abs().toStringAsFixed(1),
      if (analysis.hrRecovery1m != null) 'hrr': analysis.hrRecovery1m!.round(),
      'days': ?daysSincePrevious,
      if (bests.isNotEmpty) 'pb': bests.map((b) => b.label.toLowerCase()).join(' and '),
    };

/// A short message for a result: [feedbackCategory] picks the group, [lastIndex] keeps the same variant from coming up twice in a row.
PickedMessage? pickFeedback(
  MessageLibrary library, {
  required SessionAnalysis analysis,
  required SessionScore score,
  int? daysSincePrevious,
  Set<PersonalBest> bests = const {},
  Map<String, int> lastIndex = const {},
  math.Random? random,
}) {
  final vars = feedbackVars(analysis: analysis, score: score, daysSincePrevious: daysSincePrevious, bests: bests);
  final category = feedbackCategory(analysis: analysis, score: score, daysSincePrevious: daysSincePrevious, bests: bests);
  return library.pick(category, vars: vars, lastIndex: lastIndex, random: random) ?? library.pick('solid', vars: vars, lastIndex: lastIndex, random: random);
}
