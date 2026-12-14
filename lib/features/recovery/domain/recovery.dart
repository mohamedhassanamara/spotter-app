import 'dart:math' as math;

import '../../../core/domain/history.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/domain/training.dart';
import '../../cardio/domain/modality.dart';
import 'recovery_config.dart';

enum RecoveryBand {
  ready('Ready'),
  recovering('Recovering'),
  fatigued('Fatigued');

  const RecoveryBand(this.label);
  final String label;

  static RecoveryBand of(double pct) => pct >= RecoveryConfig.readyAt
      ? ready
      : pct >= RecoveryConfig.recoveringAt
          ? recovering
          : fatigued;
}

/// Fatigue one set adds per unit of contribution.
double setFatigue(LoggedSet s) {
  if (!s.isWorking) return 0;
  if (s.isDrop) return RecoveryConfig.dropFactor;
  if (s.isMyo) return RecoveryConfig.myoFactor;
  if (s.isHold) return RecoveryConfig.holdFactor;
  final effort = Effort.fromRpe(s.rpe) ?? RecoveryConfig.unknownEffort;
  return RecoveryConfig.effortFactor[effort]!;
}

/// What's left of [fatigue] after [hours] for [muscle], at [speed] (readiness).
double decay(double fatigue, double hours, Muscle muscle, {double speed = 1}) {
  if (hours <= 0) return fatigue;
  return fatigue * math.pow(0.5, hours * speed / RecoveryConfig.halfLifeH(muscle)).toDouble();
}

/// 100 % = fully recovered.
double recoveryPct(double fatigue) => (100 * (1 - fatigue / RecoveryConfig.fullFatigue)).clamp(0, 100).toDouble();

/// Hours until the residual fatigue drops to the Ready band (0 when already Ready).
double hoursUntilReady(double fatigue, Muscle muscle, {double speed = 1}) {
  final target = RecoveryConfig.fullFatigue * (1 - RecoveryConfig.readyAt / 100);
  if (fatigue <= target) return 0;
  return RecoveryConfig.halfLifeH(muscle) / speed * (math.log(fatigue / target) / math.ln2);
}

class MuscleRecovery {
  const MuscleRecovery({required this.muscle, required this.fatigue, required this.pct, required this.hoursToReady, this.lastSession, this.lastHitAt});
  final Muscle muscle;
  final double fatigue;
  final double pct;
  final double hoursToReady;

  /// Most recent session that trained this muscle (null when none in the horizon).
  final String? lastSession;
  final DateTime? lastHitAt;

  RecoveryBand get band => RecoveryBand.of(pct);
}

class RecoveryState {
  const RecoveryState(this.muscles, {required this.speed});
  final Map<Muscle, MuscleRecovery> muscles;
  final double speed;

  MuscleRecovery of(Muscle m) => muscles[m]!;

  List<Muscle> inBand(RecoveryBand b) => [for (final m in Muscle.values) if (muscles[m]!.band == b) m];

  /// Home card line: "Ready: chest, triceps · Recovering: quads". Only trained muscles are named as
  /// Recovering/Fatigued; Ready lists those trained in the horizon (all fresh muscles would be noise).
  static String names(Iterable<Muscle> ms) => ms.map((m) => m.label.toLowerCase()).join(', ');
}

/// A finished cardio session as the recovery model sees it.
class CardioFatigueInput {
  const CardioFatigueInput({required this.at, required this.modality, required this.zoneMinutes, this.sprints = 0, this.name = 'Cardio'});
  final DateTime at;
  final CardioModality modality;

  /// Minutes in each heart-rate zone (1–5).
  final Map<int, double> zoneMinutes;

  /// All-out sprints done.
  final int sprints;
  final String name;

  /// Fatigue per muscle: zone minutes × zone factor × the machine's muscle weights, plus sprints.
  Map<Muscle, double> get perMuscle {
    var units = 0.0;
    for (final e in zoneMinutes.entries) {
      units += e.value * (RecoveryConfig.cardioZoneFactor[e.key] ?? 0);
    }
    final weights = RecoveryConfig.cardioMuscleWeights[modality] ?? const {};
    return {for (final w in weights.entries) w.key: units * w.value + sprints * RecoveryConfig.sprintFatigue * w.value};
  }
}

/// Recovery of all 20 muscles at [now] from finished sessions in [history]. [readinessBand] is today's
/// band ('green' | 'yellow' | 'red'; null → normal) and scales the recovery speed.
RecoveryState computeRecovery(TrainingHistory history, {required DateTime now, String? readinessBand, List<CardioFatigueInput> cardio = const []}) {
  final speed = RecoveryConfig.readinessSpeed[readinessBand?.toLowerCase()] ?? 1.0;
  final fatigue = {for (final m in Muscle.values) m: 0.0};
  final last = <Muscle, (DateTime, String)>{};
  final from = now.subtract(RecoveryConfig.horizon);
  for (final s in history.sessions) {
    final at0 = s.endedAt ?? s.startedAt;
    if (at0.isBefore(from) || at0.isAfter(now)) continue;
    final perSession = <Muscle, double>{};
    for (final e in s.exercises) {
      for (final h in e.sets) {
        final f = setFatigue(h.set);
        if (f == 0) continue;
        final at = h.completedAt ?? at0;
        final hours = now.difference(at).inMinutes / 60;
        for (final w in e.targets.weights.entries) {
          final add = w.value * f;
          fatigue[w.key] = fatigue[w.key]! + decay(add, hours, w.key, speed: speed);
          perSession[w.key] = (perSession[w.key] ?? 0) + add;
        }
      }
    }
    for (final p in perSession.entries) {
      if (p.value < RecoveryConfig.hitThreshold) continue;
      final cur = last[p.key];
      if (cur == null || at0.isAfter(cur.$1)) last[p.key] = (at0, s.name);
    }
  }
  // Cardio adds fatigue to the leg muscles, decaying like sets do.
  for (final c in cardio) {
    if (c.at.isBefore(from) || c.at.isAfter(now)) continue;
    final hours = now.difference(c.at).inMinutes / 60;
    final perSession = <Muscle, double>{};
    for (final e in c.perMuscle.entries) {
      fatigue[e.key] = fatigue[e.key]! + decay(e.value, hours, e.key, speed: speed);
      perSession[e.key] = e.value;
    }
    for (final p in perSession.entries) {
      if (p.value < RecoveryConfig.hitThreshold) continue;
      final cur = last[p.key];
      if (cur == null || c.at.isAfter(cur.$1)) last[p.key] = (c.at, c.name);
    }
  }
  return RecoveryState({
    for (final m in Muscle.values)
      m: MuscleRecovery(
        muscle: m,
        fatigue: fatigue[m]!,
        pct: recoveryPct(fatigue[m]!),
        hoursToReady: hoursUntilReady(fatigue[m]!, m, speed: speed),
        lastSession: last[m]?.$2,
        lastHitAt: last[m]?.$1,
      ),
  }, speed: speed);
}

/// Primary muscles of a planned workout that are Fatigued now (for the start heads-up).
List<Muscle> fatiguedPrimaries(RecoveryState state, Iterable<MuscleTargets> exercises) {
  final primary = <Muscle>{for (final t in exercises) ...t.primary};
  return [for (final m in Muscle.values) if (primary.contains(m) && state.of(m).band == RecoveryBand.fatigued) m];
}

/// Share of its weight a synergist's fatigue counts for next to the prime mover's (which counts fully).
const double synergistFatigueWeight = 0.5;

/// The "Fatigued" muscles that matter for one exercise: its prime mover counts directly, its other primary muscles (synergists) at half
/// weight. The exercise is Fatigued when the weighted recovery of its primary muscles is under the Recovering band; the muscles named are
/// those that are themselves Fatigued. Empty when the exercise is not Fatigued.
List<Muscle> fatiguedMuscles(RecoveryState state, MuscleTargets targets) {
  final primary = targets.primary;
  if (primary.isEmpty) return const [];
  final top = targets.ranked.first.key;
  var sum = 0.0, wsum = 0.0;
  for (final m in primary) {
    final w = m == top ? 1.0 : synergistFatigueWeight;
    sum += w * state.of(m).pct;
    wsum += w;
  }
  if (wsum == 0 || sum / wsum >= RecoveryConfig.recoveringAt) return const [];
  return [for (final m in Muscle.values) if (primary.contains(m) && state.of(m).band == RecoveryBand.fatigued) m];
}
