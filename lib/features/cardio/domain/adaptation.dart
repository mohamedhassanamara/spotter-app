import '../../../core/domain/dates.dart';
import 'intensity_options.dart';
import 'modality.dart';
import 'plan_models.dart';
import 'session_results.dart';

/// A finished cardio session, as the adaptation rules see it.
class FinishedCardio {
  const FinishedCardio({
    required this.planKey,
    required this.week,
    required this.date,
    required this.type,
    required this.modality,
    required this.completionPct,
    this.ladderStep,
    this.rating,
    this.timeInZonePct,
    this.aboveZonePct,
    this.load = 0,
    this.isGoalEvent = false,
    this.intensity,
  });
  final String planKey;
  final int week;
  final DateTime date;
  final SessionType type;
  final CardioModality modality;
  final double completionPct;
  final int? ladderStep;
  final SessionRating? rating;
  final double? timeInZonePct;
  final double? aboveZonePct;
  final double load;
  final bool isGoalEvent;

  /// The intensity option chosen before the session (null for sessions from before the options existed).
  final Intensity? intensity;
}

abstract final class AdaptConfig {
  /// "Easy" twice in a row with at least this much time in zone moves the ladder up.
  static const double easyZonePct = 70;

  /// Above the zone for more than this share of the target time counts as "HR above the zone most of the time".
  static const double aboveMostPct = 50;

  /// A gap this long without cardio triggers a re-entry week, one step lower.
  static const int reEntryDays = 7;

  /// Trend window and thresholds for "VO2 max rising and resting HR falling" (and the reverse).
  static const int trendDays = 21;
  static const double vo2RiseMin = 0.3;
  static const double rhrFallMin = 1.0;
  static const double vo2FallMin = 0.5;
  static const double rhrRiseMin = 2.0;
}

enum AdaptAction {
  advance('Move up'),
  keep('Keep the plan'),
  repeat('Repeat'),
  stepDown('Step back'),
  reEntry('Ease back in');

  const AdaptAction(this.label);
  final String label;
}

class AdaptationDecision {
  const AdaptationDecision(this.action, this.ladderDelta, this.reason, this.messageKey);
  final AdaptAction action;

  /// +1, 0 or −1 steps on the run-walk ladder (or its equivalent: session time) for the next session.
  final int ladderDelta;

  /// One plain sentence: what happens next and why.
  final String reason;

  /// Result category in the message library.
  final String messageKey;
}

/// The decision after the newest session in [recent] (oldest first, newest last). Order of
/// precedence: couldn't finish twice → repeat (hard, couldn't finish once, HR above the zone most of
/// the time) → easy twice with ≥ 70 % in zone → keep (just right).
AdaptationDecision decideAfterSession(List<FinishedCardio> recent) {
  if (recent.isEmpty) return const AdaptationDecision(AdaptAction.keep, 0, 'Keep going as planned.', 'completed_in_zone');
  final last = recent.last;
  final prev = recent.length > 1 ? recent[recent.length - 2] : null;
  final r = last.rating;

  if (r == SessionRating.couldntFinish && prev?.rating == SessionRating.couldntFinish) {
    return const AdaptationDecision(AdaptAction.stepDown, -1, 'You could not finish two sessions in a row, so the next one goes one step back.', 'couldnt_finish_twice');
  }
  if (r == SessionRating.couldntFinish && last.intensity == Intensity.push) {
    return const AdaptationDecision(AdaptAction.repeat, 0, 'You did not finish the pushed version, so the plan holds: the same session comes back at the planned level.', 'couldnt_finish');
  }
  if (r == SessionRating.couldntFinish) {
    return const AdaptationDecision(AdaptAction.repeat, 0, 'You could not finish, so the same session comes back before anything gets harder.', 'couldnt_finish');
  }
  if (last.intensity == Intensity.push && (r == SessionRating.hard)) {
    return const AdaptationDecision(AdaptAction.repeat, 0, 'Push harder was too much today, so the plan holds where it is: same session next time, at the planned level.', 'hard');
  }
  if (r == SessionRating.hard) {
    return const AdaptationDecision(AdaptAction.repeat, 0, 'You rated it hard, so you repeat this session before moving on.', 'hard');
  }
  if ((last.aboveZonePct ?? 0) > AdaptConfig.aboveMostPct) {
    return const AdaptationDecision(AdaptAction.repeat, 0, 'Your heart rate was above the target most of the time, so you repeat this session at a gentler effort.', 'above_zone');
  }
  // Push harder rated easy twice: the plan moves up faster (the pushed sessions aim at the top of the zone, so the time-in-zone rule is waived).
  if (r == SessionRating.easy &&
      prev?.rating == SessionRating.easy &&
      last.intensity == Intensity.push &&
      prev?.intensity == Intensity.push) {
    return const AdaptationDecision(AdaptAction.advance, 1, 'You pushed harder twice and it felt easy both times: the plan moves up now, faster than usual.', 'easy_twice');
  }
  if (r == SessionRating.easy &&
      prev?.rating == SessionRating.easy &&
      (last.timeInZonePct ?? 0) >= AdaptConfig.easyZonePct &&
      (prev?.timeInZonePct ?? 0) >= AdaptConfig.easyZonePct) {
    return const AdaptationDecision(AdaptAction.advance, 1, 'Two easy sessions in a row, with your heart rate in the right range: time to move up one step.', 'easy_twice');
  }
  if (r == SessionRating.easy) {
    return const AdaptationDecision(AdaptAction.keep, 0, 'That felt easy. One more like it and the plan moves up.', 'easy_once');
  }
  return const AdaptationDecision(AdaptAction.keep, 0, 'Just right: the plan continues as written.', 'completed_in_zone');
}

/// 7+ days without cardio → a re-entry week, one step lower.
bool needsReEntry(DateTime? lastCardio, DateTime today) =>
    lastCardio != null && dateOnly(today).difference(dateOnly(lastCardio)).inDays >= AdaptConfig.reEntryDays;

enum Trend { improving, flat, worsening }

class DatedValue {
  const DatedValue(this.date, this.value);
  final DateTime date;
  final double value;
}

double? _mean(Iterable<double> v) => v.isEmpty ? null : v.reduce((a, b) => a + b) / v.length;

/// The 3-week trend: improving = VO2 max rising and resting HR falling; worsening = VO2 max falling
/// or resting HR rising clearly; otherwise flat. Needs data in both the first and last week of the window.
Trend fitnessTrend({required List<DatedValue> vo2, required List<DatedValue> restingHr, required DateTime today}) {
  final t = dateOnly(today);
  final start = t.subtract(const Duration(days: AdaptConfig.trendDays));
  double? delta(List<DatedValue> s) {
    final inWindow = [for (final x in s) if (!dateOnly(x.date).isBefore(start) && !dateOnly(x.date).isAfter(t)) x];
    final first = _mean([for (final x in inWindow) if (dateOnly(x.date).isBefore(start.add(const Duration(days: 7)))) x.value]);
    final last = _mean([for (final x in inWindow) if (!dateOnly(x.date).isBefore(t.subtract(const Duration(days: 7)))) x.value]);
    return first == null || last == null ? null : last - first;
  }

  final dv = delta(vo2), dr = delta(restingHr);
  final rising = dv != null && dv >= AdaptConfig.vo2RiseMin && (dr == null || dr <= -AdaptConfig.rhrFallMin);
  final worse = (dv != null && dv <= -AdaptConfig.vo2FallMin) || (dr != null && dr >= AdaptConfig.rhrRiseMin);
  if (worse) return Trend.worsening;
  if (rising && dr != null) return Trend.improving;
  return Trend.flat;
}

/// What changes the one lever at a time, in order: longer run segments → a longer session → (much
/// later) intensity.
enum Lever {
  runSegments('Longer run segments'),
  sessionLength('A longer session'),
  intensity('Harder work');

  const Lever(this.label);
  final String label;
}

Lever nextLever({required int? ladderStep, required int longMin, required int longCap, required bool hardUnlocked}) {
  if (ladderStep != null && ladderStep < 10) return Lever.runSegments;
  if (longMin < longCap) return Lever.sessionLength;
  return hardUnlocked ? Lever.intensity : Lever.sessionLength;
}

/// Everything the weekly re-plan needs to know about the last week and the trends.
class ReplanSignals {
  const ReplanSignals({
    required this.ladderDelta,
    required this.fast,
    required this.strict,
    required this.reEntry,
    required this.repeatLast,
    required this.notes,
  });

  /// Net ladder change for next week (−1, 0, +1).
  final int ladderDelta;

  /// Allow slightly faster progression (improving trend, or last two sessions easy and in zone).
  final bool fast;

  /// Strict +10 % (a session was hard or last week was not completed, or the trend is worsening).
  final bool strict;
  final bool reEntry;
  final bool repeatLast;

  /// "What changed and why", plain sentences.
  final List<String> notes;
}

/// Signals for next week from last week's sessions ([plannedLastWeek] = how many were planned),
/// the overall recent history and the fitness trend.
ReplanSignals replanSignals({
  required List<FinishedCardio> history,
  required int plannedLastWeek,
  required List<FinishedCardio> lastWeek,
  required Trend trend,
  required DateTime today,
}) {
  final notes = <String>[];
  var delta = 0;
  var fast = false, strict = false, repeat = false;
  final reEntry = needsReEntry(history.isEmpty ? null : history.map((h) => h.date).reduce((a, b) => a.isAfter(b) ? a : b), today);
  if (reEntry) {
    delta = -1;
    notes.add('You have not done cardio for a week or more, so next week eases back in, one step lower.');
  } else if (history.isNotEmpty) {
    final d = decideAfterSession(history);
    delta = d.ladderDelta;
    repeat = d.action == AdaptAction.repeat;
    if (d.action != AdaptAction.keep || d.messageKey == 'easy_once') notes.add(d.reason);
    fast = d.action == AdaptAction.advance;
  }
  final completedAll = lastWeek.length >= plannedLastWeek;
  final anyHard = lastWeek.any((s) => s.rating == SessionRating.hard || s.rating == SessionRating.couldntFinish);
  if (!completedAll || anyHard) {
    strict = true;
    notes.add(!completedAll ? 'Not every session was done last week, so the weekly load only rises by the usual 10%.' : 'A session felt too hard, so the weekly load only rises by the usual 10%.');
  }
  if (trend == Trend.improving && !strict) {
    fast = true;
    notes.add('Your VO2 max is rising and your resting heart rate is falling, so progression can be a little faster.');
  }
  if (trend == Trend.worsening) {
    strict = true;
    fast = false;
    if (delta > 0) delta = 0;
    notes.add('Your VO2 max or resting heart rate is trending the wrong way, so progression slows down. Sleep and rest help.');
  }
  return ReplanSignals(ladderDelta: delta, fast: fast, strict: strict, reEntry: reEntry, repeatLast: repeat, notes: notes);
}
