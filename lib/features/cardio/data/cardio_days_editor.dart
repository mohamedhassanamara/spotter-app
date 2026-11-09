import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../domain/plan_generator.dart';
import '../domain/plan_models.dart';
import '../domain/replan.dart';
import 'cardio_plan_repository.dart';
import 'cardio_providers.dart';

/// Which new session an old one becomes when the chosen days change: the same type in the same week (first free one), else the same place in
/// the week's order. The weeks and the sessions' content stay; only the days under them change. History is never touched: finished sessions
/// are re-attached to the session that took their place.
Map<String, String> remapKeys(CardioPlan oldPlan, CardioPlan newPlan) {
  final out = <String, String>{};
  for (final ow in oldPlan.weeks) {
    if (ow.index > newPlan.weeks.length) continue;
    final nw = newPlan.weeks[ow.index - 1];
    final taken = <String>{};
    for (var i = 0; i < ow.sessions.length; i++) {
      final o = ow.sessions[i];
      PlannedSession? pick = nw.sessions.where((x) => x.type == o.type && !taken.contains(x.key)).firstOrNull;
      pick ??= i < nw.sessions.length && !taken.contains(nw.sessions[i].key) ? nw.sessions[i] : nw.sessions.where((x) => !taken.contains(x.key)).firstOrNull;
      if (pick != null) {
        taken.add(pick.key);
        out[o.key] = pick.key;
      }
    }
  }
  return out;
}

class CardioDaysEditor {
  CardioDaysEditor(this._ref);
  final Ref _ref;

  /// The days of the week (1 = Monday … 7 = Sunday) the plan uses now.
  Set<int>? current() {
    final spec = _ref.read(cardioPlanSpecProvider).value;
    if (spec == null) return null;
    final plan = _ref.read(cardioPlanProvider);
    final fromQ = spec.questionnaire.preferredWeekdays;
    if (fromQ.length >= 2) return fromQ;
    return plan == null ? null : {for (final s in plan.weeks.first.sessions) s.weekday};
  }

  /// Changes the days: the rest of the current week and the weeks after are laid out again on the new days. Finished sessions keep their
  /// result and are re-attached to the session that took their place.
  Future<void> change(Set<int> days) async {
    final spec = _ref.read(cardioPlanSpecProvider).value;
    final oldPlan = _ref.read(cardioPlanProvider);
    if (spec == null || oldPlan == null || days.length < 2 || days.length > 6) return;
    final q = spec.questionnaire.copyWith(preferredWeekdays: days);
    final input = PlanInput(questionnaire: q, level: spec.level, start: spec.start, bodyKg: _ref.read(latestBodyWeightProvider).value?.kg, baseReady: _ref.read(cardioBaseReadyProvider));
    final newPlan = applyReplans(input, spec.events);
    final db = _ref.read(databaseProvider);
    final map = remapKeys(oldPlan, newPlan);
    final rows = await db.select(db.cardioSessions).get();
    for (final r in rows) {
      final to = map[r.planKey];
      if (to == null || to == r.planKey) continue;
      final w = RegExp(r'^w(\d+)-').firstMatch(to);
      await (db.update(db.cardioSessions)..where((t) => t.id.equals(r.id))).write(CardioSessionsCompanion(planKey: Value(to), week: Value(w == null ? r.week : int.parse(w.group(1)!))));
    }
    // Skipped sessions follow too.
    final skipped = _ref.read(currentCardioSettingsProvider).skippedKeys;
    await db.putSetting(CardioPlanSpec.kQuestionnaire, q.encode());
    for (final k in skipped) {
      final to = map[k];
      if (to != null && to != k) {
        await _ref.read(cardioSettingsControllerProvider).unskipSession(k);
        await _ref.read(cardioSettingsControllerProvider).skipSession(to);
      }
    }
  }
}

final cardioDaysEditorProvider = Provider((ref) => CardioDaysEditor(ref));
