import 'dart:math' as math;

import '../../../core/domain/dates.dart';

/// An XP boost as stored: one runs at a time.
class BoostState {
  const BoostState({required this.id, required this.itemId, required this.multiplier, required this.startedAt, this.expiresAt, this.workoutsLeft});
  final int id;
  final String itemId;
  final double multiplier;
  final DateTime startedAt;
  final DateTime? expiresAt;
  final int? workoutsLeft;

  /// Still running at [now]: before its end time, or with workouts left.
  bool activeAt(DateTime now) {
    if (now.isBefore(startedAt)) return false;
    if (expiresAt != null) return now.isBefore(expiresAt!);
    return (workoutsLeft ?? 0) > 0;
  }

  /// "2 workouts left" / "5 h 20 min left".
  String remainingLabel(DateTime now) {
    if (expiresAt != null) {
      final d = expiresAt!.difference(now);
      if (d.isNegative) return 'Ended';
      final h = d.inHours, m = d.inMinutes % 60;
      return h > 0 ? '$h h ${m.toString().padLeft(2, '0')} min left' : '$m min left';
    }
    final n = workoutsLeft ?? 0;
    return '$n workout${n == 1 ? '' : 's'} left';
  }
}

/// XP with a boost applied: XP and level only (ranks, credits and streaks never read XP). Returns the extra XP the boost adds.
int boostBonusXp(int baseXp, BoostState? boost, DateTime at) {
  if (boost == null || !boost.activeAt(at) || baseXp <= 0) return 0;
  return (baseXp * (boost.multiplier - 1)).round();
}

/// The streak shields' rule. The day streak allows two rest days in a row; the third day without a workout ends it. A held shield
/// covers that day instead (it counts as an allowed rest day), and a second shield the day after. Shields are spent only when that
/// saves the streak as of [now] (never on a streak that is already lost for good), and only for days that ended after the shield was
/// bought. Returns the days (yyyy-MM-dd) the held shields must now cover, oldest first.
List<String> shieldDaysNeeded({
  required DateTime? lastWorkoutDay,
  required DateTime now,
  required List<DateTime> heldBoughtAt,
  required Set<String> alreadyCovered,
  int maxRestDays = 2,
}) {
  if (lastWorkoutDay == null) return const [];
  final last = dateOnly(lastWorkoutDay);
  final today = dateOnly(now);
  // Days that have ended since the last workout (today has not ended).
  final endedRest = _days(last, today) - 1;
  final covered = [for (var i = 1; i <= endedRest; i++) dayKey(addDays(last, i))].where(alreadyCovered.contains).length;
  final over = endedRest - maxRestDays - covered;
  if (over <= 0) return const [];
  final held = [...heldBoughtAt]..sort();
  if (over > held.length) return const []; // not enough shields to save it: keep them
  final out = <String>[];
  var k = 0;
  for (var i = maxRestDays + 1; i <= endedRest && out.length < over; i++) {
    final day = addDays(last, i);
    final key = dayKey(day);
    if (alreadyCovered.contains(key)) continue;
    // A shield bought after this day ended cannot cover it.
    if (!held[k].isBefore(addDays(day, 1))) return const [];
    out.add(key);
    k++;
  }
  return out.length == over ? out : const [];
}

int _days(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// A real-life reward's cooldown: when it can be bought again (null: now).
DateTime? rewardAvailableAt({required int? cooldownDays, required DateTime? lastRedeemed}) {
  if (cooldownDays == null || cooldownDays <= 0 || lastRedeemed == null) return null;
  return lastRedeemed.add(Duration(days: cooldownDays));
}

bool rewardOnCooldown({required int? cooldownDays, required DateTime? lastRedeemed, required DateTime now}) {
  final at = rewardAvailableAt(cooldownDays: cooldownDays, lastRedeemed: lastRedeemed);
  return at != null && now.isBefore(at);
}

/// "Again in 3 days" / "Again tomorrow" / "Again in 5 h".
String cooldownLabel(DateTime availableAt, DateTime now) {
  final d = availableAt.difference(now);
  if (d.inHours < 24) return 'Again in ${math.max(1, d.inHours)} h';
  final days = (d.inHours / 24).ceil();
  return days == 1 ? 'Again tomorrow' : 'Again in $days days';
}
