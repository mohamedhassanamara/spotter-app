import '../../cardio/domain/intensity_options.dart';
import '../../cardio/domain/modality.dart';
import '../../cardio/domain/plan_models.dart';
import '../../cardio/domain/schedule.dart';
import '../../cardio/domain/week_model.dart';
import '../../cardio/domain/zones.dart';

/// The cardio part of the Watch snapshot (schema 2): the whole week with each day's session and status, the three intensity variants of each
/// session, the zones, and the recommended variant for today with its one-line why. Text only. Docs: docs/WATCH_SCHEMA.md.
Map<String, Object?> _step(SessionStep s) => {'k': s.kind.name, 's': s.seconds, 'z': s.zone, 'l': s.label, if (s.byEffort) 'e': true, if (s.gateZone != null) 'g': s.gateZone};

List<Map<String, Object?>> _blocks(PlannedSession s) => [for (final b in s.blocks) {'reps': b.reps, 'steps': [for (final x in b.steps) _step(x)]}];

Map<String, Object?> variantJson(IntensityOption o, {required bool recommended}) => {
      'id': o.kind.name,
      'label': o.label,
      'minutes': o.session.minutes,
      'loadPct': o.loadPct,
      if (o.why != null) 'why': o.why,
      if (o.warning != null) 'warning': o.warning,
      if (o.capped) 'capped': true,
      if (o.rangeBias > 0) 'bias': o.rangeBias,
      if (recommended) 'recommended': true,
      'modality': o.session.modality.name,
      'type': o.session.type.name,
      'blocks': _blocks(o.session),
    };

List<Map<String, Object?>> zonesJson(HrZones z) => [for (final x in z.zones) {'n': x.number, 'low': x.low, 'high': x.high}];

String dayKey(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// [optionsFor] gives the intensity options of a session (today's conditions apply to sessions that can be done today: today's and the
/// missed ones; later sessions get Planned and Push harder only). [machines] are the machines the person owns.
Map<String, Object?> cardioSnapshotJson({
  required CardioPlan plan,
  required List<ScheduledSession> scheduled,
  required DateTime today,
  required String goal,
  required IntensityOptions Function(ScheduledSession) optionsFor,
  required HrZones runZones,
  required HrZones bikeZones,
  required List<CardioModality> machines,
  required double restingHr,
  required int maxHr,
  String? readinessBand,
  int? readinessScore,
  DateTime? readinessAt,
}) {
  final index = currentWeekIndex(plan, today);
  final wk = weekModel(plan, scheduled, index);
  final progress = planProgress(scheduled);
  Map<String, Object?> sessionJson(ScheduledSession s, bool openToday) {
    final opts = optionsFor(s);
    final rec = opts.defaultKind;
    return {
      'key': s.session.key,
      'title': s.session.title ?? s.session.type.label,
      'type': s.session.type.name,
      'minutes': s.session.minutes,
      'hard': s.session.isHard,
      'modality': s.session.modality.name,
      'why': s.session.why,
      'recommended': {'variant': opts.merged && rec == Intensity.planned ? 'planned' : rec.name, if (opts.defaultOption.why != null) 'why': opts.defaultOption.why},
      'variants': [for (final o in opts.options) variantJson(o, recommended: o.kind == rec)],
    };
  }

  final days = <Map<String, Object?>>[];
  String? todayKey;
  for (final d in wk.days) {
    final s = d.session;
    final st = s?.statusOn(today);
    final status = s == null ? 'rest' : switch (st!) {
      PlanStatus.done when s.movedAway => 'moved',
      PlanStatus.done => 'done',
      PlanStatus.missed => 'missed',
      PlanStatus.skipped => 'skipped',
      PlanStatus.planned => 'planned',
    };
    final open = s != null && (st == PlanStatus.planned && d.date == today || st == PlanStatus.missed);
    if (open && d.date == today) todayKey = s.session.key;
    days.add({
      'date': dayKey(d.date),
      'weekday': d.date.weekday,
      'status': status,
      'movedTo': (s != null && s.movedAway) ? dayKey(s.doneOn!) : null,
      'session': s == null ? null : sessionJson(s, open),
    });
  }

  return {
    'plan': {
      'title': plan.title,
      'goal': goal,
      'week': index,
      'weeks': plan.weeks.length,
      'phase': wk.phase,
      'done': progress.done,
      'planned': progress.planned,
      'minutes': progress.minutes,
      'weekDone': wk.doneCount,
      'weekPlanned': wk.plannedCount,
    },
    'today': dayKey(today),
    'todayKey': todayKey,
    'maxHr': maxHr,
    'restingHr': restingHr.round(),
    'zones': {'run': zonesJson(runZones), 'bike': zonesJson(bikeZones)},
    'machines': [for (final m in machines) m.name],
    'readiness': readinessBand == null ? null : {'band': readinessBand, 'score': readinessScore, 'at': readinessAt?.millisecondsSinceEpoch},
    'days': days,
  };
}
