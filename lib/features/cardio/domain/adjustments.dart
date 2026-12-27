import 'dart:math' as math;

import '../../../core/domain/muscles.dart';
import '../../readiness/domain/readiness.dart';
import '../../recovery/domain/recovery.dart';
import 'conversion.dart';
import 'modality.dart';
import 'plan_config.dart';
import 'plan_models.dart';
import 'questionnaire.dart';

abstract final class AdjustConfig {
  /// A red day this low (0–100) is a rest day for hard sessions and recovery for the rest.
  static const double veryLowReadiness = 30;

  /// Legs below this recovery % count as fatigued for cardio.
  static const double fatiguedLegsPct = 60;

  /// Catch-up never adds more than this to one session.
  static const double maxSessionGrowth = 0.25;

  /// A short easy spin suggested when the user starts cardio on a leg day.
  static const int legDayMinutes = 20;
}

/// Muscles cardio loads (the legs).
const cardioLegMuscles = [Muscle.quadriceps, Muscle.hamstrings, Muscle.glutes, Muscle.calves];

/// [s] made easy: the same total time, all steady and easy, no hard work.
PlannedSession easyVersion(PlannedSession s, String reason) {
  final mainSec = s.seconds - (PlanConfig.warmupMin + PlanConfig.cooldownMin) * 60;
  final running = s.modality.isRunning;
  return s.copyWith(
    type: running ? SessionType.easy : SessionType.steadyMachine,
    blocks: [
      const StepBlock([SessionStep(StepKind.warmup, PlanConfig.warmupMin * 60, 1, 'easy warm-up')]),
      StepBlock([SessionStep(StepKind.steady, math.max(600, mainSec), 2, 'steady')]),
      const StepBlock([SessionStep(StepKind.cooldown, PlanConfig.cooldownMin * 60, 1, 'easy cool-down')]),
    ],
    why: 'An easy session instead of a hard one. $reason',
    clearTitle: true,
    adjustment: reason,
  );
}

/// A recovery session (Zone 1) of [minutes].
PlannedSession recoveryVersion(PlannedSession s, String reason, {int minutes = 20}) => s.copyWith(
      type: SessionType.recovery,
      blocks: [
        const StepBlock([SessionStep(StepKind.warmup, PlanConfig.warmupMin * 60, 1, 'easy warm-up')]),
        StepBlock([SessionStep(StepKind.steady, minutes * 60, 1, 'very easy')]),
        const StepBlock([SessionStep(StepKind.cooldown, PlanConfig.cooldownMin * 60, 1, 'easy cool-down')]),
      ],
      why: 'A very easy session keeps the habit without adding fatigue. $reason',
      clearTitle: true,
      adjustment: reason,
    );

/// The least-impact machine the user owns, other than [not].
CardioModality? lowerImpactMachine(Questionnaire q, {CardioModality? not}) {
  for (final m in [CardioModality.bike, CardioModality.elliptical]) {
    if (q.equipment.has(m) && m != not) return m;
  }
  return null;
}

class Adjusted {
  const Adjusted(this.session, this.reason, {this.rest = false});

  /// Null on a rest day.
  final PlannedSession? session;
  final String? reason;
  final bool rest;
}

/// Readiness and leg fatigue can change today's session. [readinessScore] is 0–100.
///
/// - **Red readiness:** a hard session becomes easy; at a very low score it becomes a rest day,
///   and an easy session becomes recovery.
/// - **Fatigued legs:** a session that loads the legs (running, stairs) moves to a lower-impact
///   machine; with none available a hard session becomes easy.
Adjusted adjustForToday(
  PlannedSession s, {
  required Questionnaire q,
  ReadinessBand? readiness,
  double? readinessScore,
  RecoveryState? recovery,
}) {
  var cur = s;
  String? reason;
  if (readiness == ReadinessBand.red && !s.isGoalEvent) {
    final veryLow = readinessScore != null && readinessScore <= AdjustConfig.veryLowReadiness;
    if (veryLow) {
      if (s.isHard) return const Adjusted(null, 'Your readiness is very low today: a rest day will do more for you.', rest: true);
      if (s.type != SessionType.recovery) {
        reason = 'Your readiness is very low today.';
        cur = recoveryVersion(s, reason);
      }
    } else if (s.isHard) {
      reason = 'Your readiness is red today.';
      cur = easyVersion(s, reason);
    }
  }
  if (recovery != null && !s.isGoalEvent) {
    final tired = [for (final m in cardioLegMuscles) if (recovery.of(m).pct < AdjustConfig.fatiguedLegsPct) m];
    final legHeavy = cur.modality.isRunning || cur.modality == CardioModality.stairMachine;
    if (tired.isNotEmpty && legHeavy) {
      final low = lowerImpactMachine(q, not: cur.modality);
      final why = 'Your legs are still tired (${tired.map((m) => m.label.toLowerCase()).join(', ')}).';
      if (low != null) {
        cur = convertSession(cur, low).copyWith(adjustment: '$why Moved to the ${low.label.toLowerCase()}: lower impact, same goal.');
        reason = cur.adjustment;
      } else if (cur.isHard) {
        reason = why;
        cur = easyVersion(cur, why);
      }
    }
  }
  return Adjusted(cur, reason);
}

/// The suggestion when the user starts cardio on a leg day anyway: a short very easy session on
/// the lowest-impact machine they own.
PlannedSession legDaySuggestion(PlannedSession s, Questionnaire q) {
  final low = lowerImpactMachine(q) ?? s.modality;
  const reason = 'Leg day: a short, very easy spin keeps your legs fresh for lifting.';
  final r = recoveryVersion(s, reason, minutes: AdjustConfig.legDayMinutes);
  return r.copyWith(modality: low, adjustment: reason);
}

/// After a hard session was made easy, the rest of the week may make up some of the lost load,
/// but never beyond [budget] (the 10 % rule) and never more than +25 % on one session. Returns
/// the sessions with extra easy minutes added where it is safe.
List<PlannedSession> rebalanceLoad(List<PlannedSession> week, {required double budget}) {
  final load = week.where((s) => !s.isGoalEvent).fold(0.0, (a, s) => a + s.load);
  var room = budget - load;
  if (room <= 0) return week;
  final out = <PlannedSession>[];
  for (final s in week) {
    final easy = !s.isHard && !s.isGoalEvent && (s.type == SessionType.steadyMachine || s.type == SessionType.easy || s.type == SessionType.longEasy);
    if (!easy || room <= 0) {
      out.add(s);
      continue;
    }
    // Zone 2 minutes cost 2 load each.
    final maxExtraMin = (s.minutes * AdjustConfig.maxSessionGrowth).floor();
    final extraMin = math.min(maxExtraMin, (room / 2).floor());
    if (extraMin <= 0) {
      out.add(s);
      continue;
    }
    final blocks = [
      for (final b in s.blocks)
        if (b.steps.length == 1 && b.steps.first.kind == StepKind.steady && b.reps == 1)
          StepBlock([SessionStep(StepKind.steady, b.steps.first.seconds + extraMin * 60, b.steps.first.zone, b.steps.first.label)])
        else
          b,
    ];
    room -= extraMin * 2;
    out.add(s.copyWith(blocks: blocks, adjustment: s.adjustment ?? 'A few more easy minutes to make up for an easier session earlier this week.'));
  }
  return out;
}
