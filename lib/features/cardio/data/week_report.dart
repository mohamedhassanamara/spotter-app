import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/dates.dart';
import '../domain/adaptation.dart';
import '../domain/week_report.dart';
import 'cardio_plan.dart';
import 'cardio_providers.dart';
import 'imported_providers.dart';
import 'imported_session_repository.dart';

/// VO2 max and resting heart rate around the week that begins on [start]; nothing when Health cannot be read.
final _weekBodyProvider = FutureProvider.autoDispose.family<({List<DatedValue> vo2, List<DatedValue> restingHr}), DateTime>((ref, start) async {
  ref.watch(importedSessionsProvider); // a new session can bring a new reading
  final src = ref.watch(cardioHealthSourceProvider), to = addDays(start, 7);
  try {
    final vo2 = await src.vo2Max(addDays(start, -60), to), rest = await src.restingHr(addDays(start, -7), to);
    return (vo2: [for (final v in vo2) DatedValue(v.from, v.value)], restingHr: [for (final v in rest) DatedValue(v.from, v.value)]);
  } catch (_) {
    return (vo2: const <DatedValue>[], restingHr: const <DatedValue>[]);
  }
});

/// The week whose report is on the Cardio tab (see [reportWeek]).
final cardioReportWeekProvider = Provider.autoDispose<int?>((ref) {
  final plan = ref.watch(cardioPlanProvider);
  return plan == null ? null : reportWeek(plan, ref.watch(scheduledSessionsProvider), ref.watch(todayProvider));
});

/// The report of a plan week; null while it has none, or while Health is still being read (so that no line appears late).
final weekReportProvider = Provider.autoDispose.family<WeekReport?, int>((ref, index) {
  final plan = ref.watch(cardioPlanProvider), spec = ref.watch(cardioPlanSpecProvider).value;
  if (plan == null || spec == null || index < 1 || index > plan.weeks.length) return null;
  final scheduled = ref.watch(scheduledSessionsProvider), today = ref.watch(todayProvider);
  if (!weekHasReport(scheduled.where((s) => s.session.week == index), today)) return null;
  final body = ref.watch(_weekBodyProvider(dateOnly(plan.weekStart(index)))).value;
  if (body == null) return null;
  return buildWeekReport(
    plan: plan,
    index: index,
    scheduled: scheduled,
    today: today,
    sessions: [
      for (final r in ref.watch(importedSessionsProvider).value ?? const <ImportedRecord>[])
        if (r.row.planId == spec.id && r.planned != null)
          WeekSession(
            start: r.start,
            seconds: r.row.durationSec,
            key: r.row.planKey,
            week: r.row.planWeek,
            planned: r.planned,
            donePct: r.row.completionPct ?? 100,
            onTargetPct: r.row.inZonePct,
            abovePct: r.row.aboveZonePct,
            rating: r.rating,
            xp: r.row.xpEarned,
          )
        else
          WeekSession(start: r.start, seconds: r.row.durationSec, planned: r.planned, xp: r.row.xpEarned),
    ],
    history: [for (final f in ref.watch(finishedCardioProvider)) if (f.week <= index) f],
    // The plan's own numbers ("load", "step") stay out of it: only the reasons.
    changes: [
      for (final e in spec.events)
        if (e.fromWeek == index + 1)
          for (final n in e.notes) if (!n.startsWith('This week\'s load') && !n.startsWith('Walk-run this week')) n,
    ],
    vo2: body.vo2,
    restingHr: body.restingHr,
  );
});
