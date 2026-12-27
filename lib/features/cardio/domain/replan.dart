import 'dart:math' as math;

import 'adaptation.dart';
import 'plan_generator.dart';
import 'plan_models.dart';

/// A weekly re-plan, stored so the plan can be rebuilt exactly: the week it starts at, the state the user reached
/// (seeds) and the flags the adaptation rules set. The plan itself is always regenerated from the questionnaire + these events.
class ReplanEvent {
  const ReplanEvent({
    required this.fromWeek,
    this.seedStep,
    this.seedRef,
    this.seedLongMin,
    this.seedD,
    this.seedPeakLoad,
    this.seedTempo = 0,
    this.seedIntervals = 0,
    this.seedSprints = 0,
    this.seedPush = 0,
    this.seedHardWeeks = 0,
    this.strict = false,
    this.fast = false,
    this.hold = false,
    this.baseReady,
    this.notes = const [],
  });
  final int fromWeek;
  final int? seedStep;
  final double? seedRef;
  final int? seedLongMin;
  final int? seedD;
  final double? seedPeakLoad;
  final int seedTempo, seedIntervals, seedSprints, seedPush, seedHardWeeks;
  final bool strict, fast, hold;

  /// Whether there was an aerobic base when this week began (null: as when the plan was made). Past weeks never change with it.
  final bool? baseReady;

  /// "What changed and why".
  final List<String> notes;

  ReplanEvent copyWith({List<String>? notes, bool? baseReady}) => ReplanEvent(
        fromWeek: fromWeek,
        seedStep: seedStep,
        seedRef: seedRef,
        seedLongMin: seedLongMin,
        seedD: seedD,
        seedPeakLoad: seedPeakLoad,
        seedTempo: seedTempo,
        seedIntervals: seedIntervals,
        seedSprints: seedSprints,
        seedPush: seedPush,
        seedHardWeeks: seedHardWeeks,
        strict: strict,
        fast: fast,
        hold: hold,
        baseReady: baseReady ?? this.baseReady,
        notes: notes ?? this.notes,
      );

  Map<String, Object?> toJson() => {
        'w': fromWeek,
        if (seedStep != null) 'step': seedStep,
        if (seedRef != null) 'ref': seedRef,
        if (seedLongMin != null) 'long': seedLongMin,
        if (seedD != null) 'd': seedD,
        if (seedPeakLoad != null) 'peak': seedPeakLoad,
        'tempo': seedTempo,
        'int': seedIntervals,
        'spr': seedSprints,
        'push': seedPush,
        'hw': seedHardWeeks,
        'strict': strict,
        'fast': fast,
        'hold': hold,
        'base': ?baseReady,
        'notes': notes,
      };

  factory ReplanEvent.fromJson(Map<String, Object?> j) => ReplanEvent(
        fromWeek: (j['w']! as num).toInt(),
        seedStep: (j['step'] as num?)?.toInt(),
        seedRef: (j['ref'] as num?)?.toDouble(),
        seedLongMin: (j['long'] as num?)?.toInt(),
        seedD: (j['d'] as num?)?.toInt(),
        seedPeakLoad: (j['peak'] as num?)?.toDouble(),
        seedTempo: (j['tempo'] as num?)?.toInt() ?? 0,
        seedIntervals: (j['int'] as num?)?.toInt() ?? 0,
        seedSprints: (j['spr'] as num?)?.toInt() ?? 0,
        seedPush: (j['push'] as num?)?.toInt() ?? 0,
        seedHardWeeks: (j['hw'] as num?)?.toInt() ?? 0,
        strict: j['strict'] == true,
        fast: j['fast'] == true,
        hold: j['hold'] == true,
        baseReady: j['base'] as bool?,
        notes: [for (final n in (j['notes'] as List<Object?>? ?? const [])) n! as String],
      );
}

int _mainMinutes(PlannedSession s) => (s.steps.where((x) => x.kind == StepKind.steady || x.kind == StepKind.work).fold<int>(0, (a, x) => a + x.seconds) / 60).round();

/// The event for re-planning from [week], given the plan so far ([current]), what the user actually did, and the signals.
ReplanEvent buildReplanEvent({
  required CardioPlan current,
  required int week,
  required ReplanSignals signals,
  required List<FinishedCardio> finished,
}) {
  final before = [for (final w in current.weeks) if (w.index < week) w];
  final lastNormal = before.reversed.where((w) => !w.isEasy).firstOrNull ?? (before.isEmpty ? null : before.last);
  int? step;
  if (lastNormal != null) {
    final steps = [for (final s in lastNormal.sessions) if (s.ladderStep != null) s.ladderStep!];
    if (steps.isNotEmpty) step = steps.reduce(math.max);
  }
  if (step != null) step = (step + signals.ladderDelta).clamp(1, 10);

  // The budget continues from what was actually done, never from more than was planned.
  double? ref;
  if (lastNormal != null) {
    final actual = finished.where((f) => f.week == lastNormal.index && !f.isGoalEvent).fold(0.0, (a, f) => a + f.load);
    ref = actual > 0 ? math.min(actual, lastNormal.load) : lastNormal.load * 0.8;
    if (signals.reEntry) ref = ref * 0.8;
  }
  var longMin = 0;
  var d = 0;
  if (lastNormal != null) {
    for (final s in lastNormal.sessions) {
      if (s.type == SessionType.longEasy) longMin = math.max(longMin, _mainMinutes(s));
      if (s.type == SessionType.steadyMachine || s.type == SessionType.easy) d = d == 0 ? _mainMinutes(s) : d;
    }
  }
  int count(SessionType t) => before.expand((w) => w.sessions).where((s) => s.type == t).length;
  final hardWeeks = before.where((w) => w.sessions.any((s) => s.isHard)).length;
  final peak = before.where((w) => !w.isEasy).fold(0.0, (a, w) => math.max(a, w.load));
  return ReplanEvent(
    fromWeek: week,
    seedStep: step,
    seedRef: ref,
    seedLongMin: longMin == 0 ? null : longMin,
    seedD: d == 0 ? null : d,
    seedPeakLoad: peak == 0 ? null : peak,
    seedTempo: count(SessionType.tempo),
    seedIntervals: count(SessionType.intervals),
    seedSprints: count(SessionType.sprints),
    seedPush: count(SessionType.machineIntervals),
    seedHardWeeks: hardWeeks,
    strict: signals.strict,
    fast: signals.fast,
    hold: signals.repeatLast && !signals.reEntry,
    notes: signals.notes,
  );
}

/// [base] regenerated with every re-plan event applied in order: the weeks before an event stay as they were, the weeks from it
/// on continue from the state the user reached.
CardioPlan applyReplans(PlanInput base, List<ReplanEvent> events) {
  var plan = generatePlan(base);
  final total = base.weeks;
  for (final e in events) {
    final length = total ?? plan.weeks.length;
    if (e.fromWeek > length) continue;
    final next = generatePlan(PlanInput(
      questionnaire: base.questionnaire,
      level: base.level,
      start: base.start,
      bodyKg: base.bodyKg,
      blockedWeekdays: base.blockedWeekdays,
      weeks: length,
      noHardWeekdays: base.noHardWeekdays,
      baseReady: e.baseReady ?? base.baseReady,
      strictLoadWeeks: {...base.strictLoadWeeks, if (e.strict) e.fromWeek},
      fastWeeks: {...base.fastWeeks, if (e.fast) ...{e.fromWeek, e.fromWeek + 1}},
      fromWeek: e.fromWeek,
      seedStep: e.seedStep,
      seedRef: e.seedRef,
      seedLongMin: e.seedLongMin,
      seedD: e.seedD,
      seedPeakLoad: e.seedPeakLoad,
      seedTempo: e.seedTempo,
      seedIntervals: e.seedIntervals,
      seedSprints: e.seedSprints,
      seedPush: e.seedPush,
      seedHardWeeks: e.seedHardWeeks,
      holdWeeks: {if (e.hold) e.fromWeek},
    ));
    plan = CardioPlan(
      start: plan.start,
      title: plan.title,
      phases: plan.phases,
      weeks: [...plan.weeks.where((w) => w.index < e.fromWeek), ...next.weeks],
      notes: plan.notes,
      startLevel: plan.startLevel,
    );
  }
  return plan;
}

/// Plain "What changed and why" for the week from [week]: the signals' notes plus what the plan now says.
List<String> whatChanged(CardioPlan before, CardioPlan after, int week, List<String> notes) {
  final out = <String>[...notes];
  PlanWeek? wk(CardioPlan p) => p.weeks.where((w) => w.index == week).firstOrNull;
  final a = wk(before), b = wk(after);
  if (a != null && b != null) {
    int top(PlanWeek w) => w.sessions.map((s) => s.ladderStep ?? 0).fold(0, math.max);
    if (top(a) != top(b) && top(b) > 0) out.add('Walk-run this week reaches step ${top(b)} (the plan had ${top(a)}).');
    final la = a.load.round(), lb = b.load.round();
    if ((la - lb).abs() >= 5) out.add('This week\'s load is $lb instead of $la.');
  }
  return out;
}
