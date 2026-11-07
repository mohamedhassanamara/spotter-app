import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../domain/leg_days.dart';
import '../domain/lift_prediction.dart';
import '../domain/schedule.dart';
import 'cardio_history_providers.dart';
import 'cardio_plan_repository.dart';
import 'cardio_providers.dart';
import 'cardio_settings.dart';

/// Every routine in rotation order with its weighted leg-set count.
final routineLegInfoProvider = Provider.autoDispose<List<RotationRoutine>>((ref) {
  final routines = ref.watch(routinesProvider).value ?? const [];
  final catalog = ref.watch(catalogProvider).value ?? const {};
  final threshold = ref.watch(currentCardioSettingsProvider).legThreshold;
  return [
    for (final r in routines)
      () {
        final legSets = weightedLegSets([
          for (final e in r.exercises)
            if (catalog[e.exerciseId] != null) LegSetInput(exerciseId: e.exerciseId, sets: e.targetSets, targets: catalog[e.exerciseId]!.targets),
        ]);
        return RotationRoutine(id: r.routine.id, name: r.routine.name, isLeg: isLegDay(legSets, threshold: threshold), legSets: legSets);
      }(),
  ];
});

/// Finished lifting sessions, each tied to a routine (by id, else by name for imported sessions).
final pastLiftsProvider = Provider.autoDispose<List<PastLift>>((ref) {
  final history = ref.watch(historyProvider).value;
  final rotation = ref.watch(routineLegInfoProvider);
  if (history == null) return const [];
  int? idFor(int? routineId, String name) {
    if (routineId != null) return routineId;
    final lower = name.trim().toLowerCase();
    return rotation.where((r) => r.name.trim().toLowerCase() == lower).firstOrNull?.id;
  }

  return [for (final s in history.sessions) PastLift(date: s.endedAt ?? s.startedAt, routineId: idFor(s.routineId, s.name))];
});

/// The lifting days the app expects: the rotation order and the user's habits, then the user's one-tap corrections.
final predictedLiftsProvider = Provider.autoDispose<List<PredictedLift>>((ref) {
  final rotation = ref.watch(routineLegInfoProvider);
  final now = dateOnly(ref.watch(clockProvider)());
  final settings = ref.watch(currentCardioSettingsProvider);
  final predicted = predictLifting(rotation: rotation, history: ref.watch(pastLiftsProvider), today: now);
  final out = <PredictedLift>[];
  for (final p in predicted) {
    final override = settings.legOverrides[_key(p.date)];
    final isLeg = override ?? p.routine.isLeg;
    // A "doing legs" correction on a non-leg routine day: it is legs now, whatever the rotation said.
    final name = override == true && !p.routine.isLeg ? 'Legs' : p.routine.name;
    out.add(PredictedLift(date: p.date, routineId: p.routine.id, routineName: name, isLeg: isLeg, legSets: p.routine.legSets));
  }
  // "Doing legs today?": a correction with no prediction still makes today a leg day.
  final todayOverride = settings.legOverrides[_key(now)];
  if (todayOverride == true && !out.any((p) => p.date == now && p.isLeg)) {
    out.removeWhere((p) => p.date == now);
    out.add(PredictedLift(date: now, routineId: null, routineName: 'Legs', isLeg: true));
  }
  if (todayOverride == false) out.removeWhere((p) => p.date == now && p.isLeg);
  out.sort((a, b) => a.date.compareTo(b.date));
  return out;
});

String _key(DateTime d) => CardioSettings.dayKey(d);

/// Whether today already is a leg day for real: a leg routine finished today, or one in progress.
final liftedLegsTodayProvider = Provider.autoDispose<bool>((ref) {
  final rotation = ref.watch(routineLegInfoProvider);
  final now = dateOnly(ref.watch(clockProvider)());
  bool leg(int? id) => rotation.where((r) => r.id == id).firstOrNull?.isLeg ?? false;
  if (ref.watch(pastLiftsProvider).any((l) => dateOnly(l.date) == now && leg(l.routineId))) return true;
  final active = ref.watch(activeSessionProvider).value;
  return active != null && dateOnly(active.session.startedAt) == now && leg(active.session.routineId);
});

/// Leg days (no cardio) and the days before them (no sprints) for the scheduler.
final schedulingRulesProvider = Provider.autoDispose<SchedulingRules>((ref) {
  final now = dateOnly(ref.watch(clockProvider)());
  final lifts = ref.watch(predictedLiftsProvider);
  final legs = <DateTime>{for (final l in lifts) if (l.isLeg) l.date};
  final names = {for (final l in lifts) if (l.isLeg) l.date: l.routineName};
  if (ref.watch(liftedLegsTodayProvider)) legs.add(now);
  return SchedulingRules(legDays: legs, legDayNames: names, noHardDays: {for (final d in legs) d.subtract(const Duration(days: 1))});
});

/// Every planned session on its real date: leg days are rest days, the rest of the week is rebalanced around them.
final scheduledSessionsProvider = Provider.autoDispose<List<ScheduledSession>>((ref) {
  final plan = ref.watch(cardioPlanProvider);
  if (plan == null) return const [];
  return scheduleSessions(plan, today: ref.watch(clockProvider)(), rules: ref.watch(schedulingRulesProvider), completed: ref.watch(completedKeysProvider));
});

/// "Plan updated" with the reason, whenever re-prediction moves a session this week. Cleared by the user.
class PlanUpdateNote extends Notifier<String?> {
  @override
  String? build() {
    ref.listen(scheduledSessionsProvider, (prev, next) {
      if (prev == null || prev.isEmpty) return;
      String sig(List<ScheduledSession> l) => l.map((s) => '${s.session.key}@${s.date.millisecondsSinceEpoch}').join('|');
      if (sig(prev) == sig(next)) return;
      final now = dateOnly(ref.read(clockProvider)());
      final weekEnd = now.add(const Duration(days: 7));
      final changed = next.where((s) => s.moved && s.reason != null && !s.date.isBefore(now) && s.date.isBefore(weekEnd)).firstOrNull;
      if (changed != null) state = 'Plan updated: ${changed.reason}';
    });
    return null;
  }

  void clear() => state = null;
}

final planUpdateNoteProvider = NotifierProvider<PlanUpdateNote, String?>(PlanUpdateNote.new);
