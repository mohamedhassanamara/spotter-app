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

/// The session planned for today, if any.
final todaySessionProvider = Provider.autoDispose<ScheduledSession?>((ref) {
  final today = dateOnly(ref.watch(clockProvider)());
  for (final s in ref.watch(scheduledSessionsProvider)) {
    if (s.date == today) return s;
  }
  return null;
});

/// Sessions whose day passed and whose plan week is not over: "Still to do this week", oldest first.
final stillToDoProvider = Provider.autoDispose<List<ScheduledSession>>((ref) {
  final today = dateOnly(ref.watch(clockProvider)());
  return [for (final s in ref.watch(scheduledSessionsProvider)) if (s.statusOn(today) == PlanStatus.missed) s];
});

/// What today looks like: today's planned session (after readiness and leg-fatigue adjustments, inside the Optimized option), what is still
/// to do from earlier this week, or a rest day. Nothing is moved or blocked automatically.
class TodayView {
  const TodayView({this.scheduled, this.session, this.adjustment, this.rest = false, this.alreadyDone = false, this.stillToDo = const [], this.legNote});
  final ScheduledSession? scheduled;

  /// Today's session as planned.
  final PlannedSession? session;

  /// Why Optimized would differ (readiness, tired legs), when it would.
  final String? adjustment;

  /// A day with no session planned.
  final bool rest;
  final bool alreadyDone;
  final List<ScheduledSession> stillToDo;
  final String? legNote;
}

final todayViewProvider = Provider.autoDispose<TodayView>((ref) {
  final spec = ref.watch(cardioPlanSpecProvider).value;
  final todays = ref.watch(todaySessionProvider);
  final still = ref.watch(stillToDoProvider);
  if (spec == null) return const TodayView(rest: true);
  if (todays == null) return TodayView(rest: true, stillToDo: still);
  if (todays.done) return TodayView(scheduled: todays, alreadyDone: true, stillToDo: still);
  final r = ref.watch(todayReadinessProvider);
  final adjusted = adjustForToday(
    todays.session,
    q: spec.questionnaire,
    readiness: r == null || r.calibrating ? null : r.band,
    readinessScore: r?.score?.toDouble(),
    recovery: ref.watch(recoveryProvider),
  );
  return TodayView(
    scheduled: todays,
    session: todays.session,
    adjustment: adjusted.reason,
    stillToDo: still,
    legNote: todays.session.isHard ? ref.watch(legNoteProvider) : null,
  );
});

/// The three intensity options for the session waiting on the prep screen ([cardioDraftProvider] holds the planned session as generated):
/// Optimized from `adjustForToday` (today's readiness and leg recovery), Push harder inside the weekly load cap and the hard-session rules.
final intensityOptionsProvider = Provider.autoDispose.family<IntensityOptions?, ScheduledSession>((ref, draft) {
  final spec = ref.watch(cardioPlanSpecProvider).value;
  if (spec == null) return null;
  final planned = draft.session;
  final r = ref.watch(todayReadinessProvider);
  final readiness = r == null || r.calibrating ? null : r.band;
  final recovery = ref.watch(recoveryProvider);
  final adjusted = adjustForToday(planned, q: spec.questionnaire, readiness: readiness, readinessScore: r?.score?.toDouble(), recovery: recovery);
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
      hardAllowed: true,
      pushAllowed: true,
      redReadiness: readiness == ReadinessBand.red,
      fatiguedLegs: tired,
      readinessScore: r?.score?.toDouble(),
      adjustedSession: adjusted.session,
      adjustedReason: adjusted.reason,
      adjustedRest: adjusted.rest,
    ),
  );
});


/// One line when a session is done on another day than the one planned (a missed one done today, say): two hard sessions back to back, or the
/// week's load past its cap. It only warns; the person can always continue.
final doItTodayWarningProvider = Provider.autoDispose.family<String?, ScheduledSession>((ref, draft) {
  final today = dateOnly(ref.watch(clockProvider)());
  if (draft.date == today || draft.done) return null;
  final planned = draft.session;
  final all = ref.watch(scheduledSessionsProvider);
  final lines = <String>[];
  if (planned.isHard) {
    DateTime dayOf(ScheduledSession x) => x.done ? (x.doneOn ?? x.date) : x.date;
    final next = all.any((x) => x.session.key != planned.key && x.session.isHard && !x.skipped && (x.done || x.openOn(today)) && (dayOf(x).difference(today).inDays).abs() <= 1);
    if (next) lines.add('Another hard session is the day before or after: they would be back to back.');
  }
  final opts = ref.watch(intensityOptionsProvider(draft));
  final plan = ref.watch(cardioPlanProvider);
  if (opts != null && plan != null && planned.week >= 1 && planned.week <= plan.weeks.length) {
    final prior = [for (var i = 0; i < planned.week - 1; i++) if (!plan.weeks[i].isEasy) plan.weeks[i].load];
    final cap = weeklyLoadCap(prior.isEmpty ? plan.weeks[planned.week - 1].load : prior.last);
    if (opts.of(Intensity.planned).weekLoad > cap + 1e-6) lines.add('This would take the week past its load cap (${cap.round()}).');
  }
  return lines.isEmpty ? null : lines.join(' ');
});
