import 'plan_models.dart';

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
