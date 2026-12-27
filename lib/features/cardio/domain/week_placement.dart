/// Where each kind of session goes on the days the person chose. The days are final: nothing here adds, drops or moves a day. Only the
/// assignment of session roles to those days is decided, by fixed rules (docs/DECISIONS.md, "Week placement"):
///
///  1. **Long** goes on the day with the most rest around it (days since the previous session plus days until the next one, the week wrapping
///     around). A tie goes to the later day of the week.
///  2. **Hard** sessions go on days that are not next to the long session or another hard one when that is possible; among those, the day
///     with the most rest around it; a tie goes to the earlier day.
///  3. **Recovery** goes the day after the hardest load (a hard or long session) when such a day is free.
///  4. **Easy** fills what is left, in week order.
enum SessionRole { long, hard, recovery, easy }

class Placement {
  const Placement(this.slotOfRole, this.reasons);

  /// For each role index (the order the roles were given in): the index of the chosen day (0 = the earliest chosen weekday).
  final List<int> slotOfRole;

  /// One sentence per role index, saying why that day.
  final List<String> reasons;
}

const _dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// [weekdays]: the chosen weekdays (1 = Monday … 7 = Sunday), any order. [roles]: one role per session of the week, as many as [weekdays].
Placement placeRoles(List<int> weekdays, List<SessionRole> roles) {
  final days = [...weekdays]..sort();
  final n = days.length;
  assert(roles.length == n, 'one role per chosen day');
  // Rest around a day: days since the previous session plus days until the next, the week wrapping around.
  int gapBefore(int i) => i == 0 ? days[0] + 7 - days[n - 1] : days[i] - days[i - 1];
  int gapAfter(int i) => i == n - 1 ? days[0] + 7 - days[n - 1] : days[i + 1] - days[i];
  int rest(int i) => n == 1 ? 14 : gapBefore(i) + gapAfter(i);
  bool adjacent(int a, int b) {
    final d = (days[a] - days[b]).abs();
    return a != b && (d == 1 || d == 6);
  }

  final slot = List<int?>.filled(n, null);
  final reason = List<String>.filled(n, '');
  final free = {for (var i = 0; i < n; i++) i};
  String name(int i) => _dayNames[days[i] - 1];

  List<int> byRole(SessionRole r) => [for (var i = 0; i < n; i++) if (roles[i] == r) i];

  // 1. Long: the most rest around it, a tie to the later day.
  for (final r in byRole(SessionRole.long)) {
    final best = (free.toList()..sort((a, b) => rest(b) != rest(a) ? rest(b).compareTo(rest(a)) : b.compareTo(a))).first;
    slot[r] = best;
    free.remove(best);
    reason[r] = 'Your long session is on ${name(best)}: the day with the most rest around it.';
  }

  // 2. Hard: away from long and from each other when possible, then the most rest, a tie to the earlier day.
  final placedHard = <int>[];
  for (final r in byRole(SessionRole.hard)) {
    final taken = [for (final x in byRole(SessionRole.long)) ?slot[x], ...placedHard];
    final apart = free.where((c) => !taken.any((t) => adjacent(c, t))).toList();
    final pool = apart.isEmpty ? free.toList() : apart;
    final best = (pool..sort((a, b) => rest(b) != rest(a) ? rest(b).compareTo(rest(a)) : a.compareTo(b))).first;
    slot[r] = best;
    free.remove(best);
    placedHard.add(best);
    reason[r] = apart.isEmpty
        ? 'A hard session on ${name(best)}: your days leave no gap, so it sits next to another demanding day.'
        : 'A hard session on ${name(best)}: not next to another hard or long session, with ${rest(best) - 2} spare day${rest(best) - 2 == 1 ? '' : 's'} around it.';
  }

  // 3. Recovery: the day after the hardest load.
  final loads = [for (final x in [...byRole(SessionRole.long), ...byRole(SessionRole.hard)]) slot[x]!];
  for (final r in byRole(SessionRole.recovery)) {
    final after = free.where((c) => loads.any((l) => (days[c] - days[l]) % 7 == 1 || (days[c] + 7 - days[l]) % 7 == 1)).toList()..sort();
    final best = after.isNotEmpty ? after.first : (free.toList()..sort()).first;
    slot[r] = best;
    free.remove(best);
    reason[r] = after.isNotEmpty ? 'Very easy on ${name(best)}: it comes the day after a demanding session.' : 'Very easy on ${name(best)}.';
  }

  // 4. Easy: what is left, in week order.
  final left = free.toList()..sort();
  for (final r in byRole(SessionRole.easy)) {
    final best = left.removeAt(0);
    slot[r] = best;
    reason[r] = 'Easy on ${name(best)}: it fills a free day between the harder sessions.';
  }

  return Placement([for (final s in slot) s!], reason);
}
