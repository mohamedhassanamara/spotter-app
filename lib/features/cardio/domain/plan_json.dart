import 'modality.dart';
import 'plan_models.dart';

Map<String, Object?> _stepJson(SessionStep s) => {
      'k': s.kind.name,
      's': s.seconds,
      'z': s.zone,
      'l': s.label,
      if (s.byEffort) 'e': true,
      if (s.gateZone != null) 'g': s.gateZone,
    };

SessionStep _stepFrom(Map<String, Object?> j) => SessionStep(
      StepKind.values.firstWhere((k) => k.name == j['k']),
      (j['s']! as num).toInt(),
      (j['z']! as num).toInt(),
      j['l']! as String,
      byEffort: j['e'] == true,
      gateZone: (j['g'] as num?)?.toInt(),
    );

/// Stored with a finished session so history can show exactly what was planned.
Map<String, Object?> plannedSessionToJson(PlannedSession s) => {
      'week': s.week,
      'dayOffset': s.dayOffset,
      'weekday': s.weekday,
      'type': s.type.name,
      'modality': s.modality.name,
      'why': s.why,
      if (s.ladderStep != null) 'ladder': s.ladderStep,
      if (s.title != null) 'title': s.title,
      if (s.isGoalEvent) 'event': true,
      if (s.adjustment != null) 'adj': s.adjustment,
      'blocks': [
        for (final b in s.blocks) {'reps': b.reps, 'steps': [for (final x in b.steps) _stepJson(x)]},
      ],
    };

PlannedSession plannedSessionFromJson(Map<String, Object?> j) => PlannedSession(
      week: (j['week']! as num).toInt(),
      dayOffset: (j['dayOffset']! as num).toInt(),
      weekday: (j['weekday']! as num).toInt(),
      type: SessionType.values.firstWhere((t) => t.name == j['type']),
      modality: CardioModality.fromName(j['modality'] as String?) ?? CardioModality.treadmill,
      why: j['why']! as String,
      ladderStep: (j['ladder'] as num?)?.toInt(),
      title: j['title'] as String?,
      isGoalEvent: j['event'] == true,
      adjustment: j['adj'] as String?,
      blocks: [
        for (final b in (j['blocks']! as List<Object?>).cast<Map<String, Object?>>())
          StepBlock([for (final x in (b['steps']! as List<Object?>).cast<Map<String, Object?>>()) _stepFrom(x)], reps: (b['reps']! as num).toInt()),
      ],
    );
