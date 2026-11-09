import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/dates.dart';
import '../../../app_providers.dart';
import '../domain/adjustments.dart';
import '../domain/intensity_options.dart';
import '../../readiness/domain/readiness.dart' show ReadinessBand;
import '../domain/plan_models.dart';
import '../domain/schedule.dart';
import 'cardio_history_providers.dart';
import 'cardio_plan_repository.dart';
import 'cardio_session_repository.dart';
import 'cardio_lift_providers.dart';

/// The session scheduled for today, if any.
final todaySessionProvider = Provider.autoDispose<ScheduledSession?>((ref) {
  final today = dateOnly(ref.watch(clockProvider)());
  for (final s in ref.watch(scheduledSessionsProvider)) {
    if (s.date == today) return s;
  }
  return null;
});

/// Today and the next six days.
final weekAheadProvider = Provider.autoDispose<List<ScheduledSession>>((ref) {
  final today = dateOnly(ref.watch(clockProvider)());
  final end = today.add(const Duration(days: 7));
  return [
    for (final s in ref.watch(scheduledSessionsProvider))
      if (!s.date.isBefore(today) && s.date.isBefore(end)) s,
  ]..sort((a, b) => a.date.compareTo(b.date));
});

/// What today looks like: the scheduled session after readiness and leg-fatigue adjustments, or why it is a rest day.
class TodayView {
  const TodayView({this.scheduled, this.session, this.adjustment, this.rest = false, this.lift, this.isLegDay = false, this.alreadyDone = false});
  final ScheduledSession? scheduled;

  /// The session to do (adjusted); null on a rest day.
  final PlannedSession? session;

  /// Why it differs from the plan, when it does.
  final String? adjustment;
  final bool rest;

  /// Today's predicted lifting, if any.
  final PredictedLift? lift;
  final bool isLegDay;
  final bool alreadyDone;
}

final todayViewProvider = Provider.autoDispose<TodayView>((ref) {
  final now = dateOnly(ref.watch(clockProvider)());
  final spec = ref.watch(cardioPlanSpecProvider).value;
  final lifts = ref.watch(predictedLiftsProvider);
  final lift = lifts.where((l) => l.date == now).firstOrNull;
  final legDay = ref.watch(liftedLegsTodayProvider) || (lift?.isLeg ?? false);
  final scheduled = ref.watch(scheduledSessionsProvider).where((s) => s.date == now).firstOrNull;
  if (scheduled == null || spec == null) return TodayView(lift: lift, isLegDay: legDay);
  if (scheduled.done) return TodayView(scheduled: scheduled, lift: lift, isLegDay: legDay, alreadyDone: true);
  final r = ref.watch(todayReadinessProvider);
  final adjusted = adjustForToday(
    scheduled.session,
    q: spec.questionnaire,
    readiness: r == null || r.calibrating ? null : r.band,
    readinessScore: r?.score?.toDouble(),
    recovery: ref.watch(recoveryProvider),
  );
  return TodayView(
    scheduled: scheduled,
    session: adjusted.session,
    adjustment: adjusted.reason ?? (scheduled.moved ? scheduled.reason : null),
    rest: adjusted.rest,
    lift: lift,
    isLegDay: legDay,
  );
});


/// The three intensity options for the session waiting on the prep screen ([cardioDraftProvider] holds the planned session as generated):
/// Optimized from `adjustForToday` (today's readiness and leg recovery), Push harder inside the weekly load cap and the hard-session rules.
final intensityOptionsProvider = Provider.autoDispose.family<IntensityOptions?, ScheduledSession>((ref, draft) {
  final spec = ref.watch(cardioPlanSpecProvider).value;
  if (spec == null) return null;
  final planned = draft.session;
  final now = dateOnly(ref.watch(clockProvider)());
  final r = ref.watch(todayReadinessProvider);
  final readiness = r == null || r.calibrating ? null : r.band;
  final recovery = ref.watch(recoveryProvider);
  final adjusted = adjustForToday(planned, q: spec.questionnaire, readiness: readiness, readinessScore: r?.score?.toDouble(), recovery: recovery);
  final rules = ref.watch(schedulingRulesProvider);
  final plan = ref.watch(cardioPlanProvider);
  final finished = {for (final f in ref.watch(finishedCardioRecordsProvider).value ?? const <CardioRecord>[]) if (f.row.planKey != null) f.row.planKey!: f.row.load ?? f.row.plannedLoad};
  double? cap;
  var others = 0.0;
  if (plan != null && planned.week >= 1 && planned.week <= plan.weeks.length) {
    final week = plan.weeks[planned.week - 1];
    for (final s in week.sessions) {
      if (s.isGoalEvent || s.key == planned.key) continue;
      others += finished[s.key] ?? s.load;
    }
    // The generator's reference: the last normal (not easy) week before this one.
    final prior = [for (var i = 0; i < planned.week - 1; i++) if (!plan.weeks[i].isEasy) plan.weeks[i].load];
    cap = weeklyLoadCap(prior.isEmpty ? week.load : prior.last);
  }
  final tired = recovery != null && [for (final m in cardioLegMuscles) if (recovery.of(m).pct < AdjustConfig.fatiguedLegsPct) m].isNotEmpty;
  return buildIntensityOptions(
    planned,
    IntensityContext(
      weekLoadOthers: others,
      weekLoadCap: cap,
      hardAllowed: !rules.legDays.contains(now) && !rules.noHardDays.contains(now),
      pushAllowed: !(draft.moved && planned.type == SessionType.recovery),
      redReadiness: readiness == ReadinessBand.red,
      fatiguedLegs: tired,
      readinessScore: r?.score?.toDouble(),
      adjustedSession: adjusted.session,
      adjustedReason: adjusted.reason,
      adjustedRest: adjusted.rest,
    ),
  );
});
