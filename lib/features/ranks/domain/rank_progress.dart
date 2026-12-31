import '../../../core/domain/dates.dart';
import 'rank_history.dart';
import 'ranks.dart';

/// How far back "lately" looks on the Ranks tab.
const int recentRankDays = 30;

/// The ranks as they stood [days] before [now]: the last point on or before that day. Null when the history starts later.
RankPoint? rankDaysAgo(List<RankPoint> points, DateTime now, [int days = recentRankDays]) {
  final day = addDays(dateOnly(now), -days);
  RankPoint? out;
  for (final p in points) {
    if (dateOnly(p.date).isAfter(day)) break;
    out = p;
  }
  return out;
}

/// The days on which [line] climbed into a division it had never reached before, with how many divisions it gained that day.
/// The first point is where the line starts, not a rank-up; coming back to a rank held before is not one either.
///
/// [top] is where the ladder's last step begins (Immortal; Supernova for the Engine): climbing on from there is no new rank.
Map<DateTime, int> rankUpDays(List<EvolutionSample> line, {double top = RankScore.apexPoints}) {
  if (line.isEmpty) return const {};
  final out = <DateTime, int>{};
  int step(double v) => (v + 1e-9).floor().clamp(0, top.toInt());
  var peak = step(line.first.value);
  for (final p in line.skip(1)) {
    final s = step(p.value);
    if (s <= peak) continue;
    out[p.date] = s - peak;
    peak = s;
  }
  return out;
}

/// One lift's score at the end of each of the last [weeks] weeks (evenly spaced, for a small trend line); weeks without a score are left out.
List<double> weeklyScores(List<RankPoint> points, String exerciseId, DateTime now, {int weeks = 12}) => [
      for (var w = weeks; w >= 0; w--) ?rankDaysAgo(points, now, w * 7)?.exercises[exerciseId]?.value,
    ];

/// A lift and how much heavier its best set must get for its next division.
class NextRankUp {
  const NextRankUp({required this.rank, required this.kg, required this.targetE1rm, required this.nextLabel});
  final ExerciseRank rank;

  /// e1RM still missing.
  final double kg;
  final double targetE1rm;
  final String nextLabel;

  RankScore get next => RankScore((rank.score.value + 1e-9).floorToDouble() + 1);
}

/// The lifts that need the smallest step up, relative to what they lift now. Lifts at the top of the ladder have no next step.
List<NextRankUp> closestRankUps(Iterable<ExerciseRank> lifts, {int count = 3}) {
  final all = [
    for (final r in lifts)
      if (r.nextThresholdKg != null && r.score.nextLabel != null && r.bestE1rm > 0)
        NextRankUp(rank: r, kg: (r.nextThresholdKg! - r.bestE1rm).clamp(0, double.infinity).toDouble(), targetE1rm: r.nextThresholdKg!, nextLabel: r.score.nextLabel!),
  ]..sort((a, b) => (a.kg / a.rank.bestE1rm).compareTo(b.kg / b.rank.bestE1rm));
  return all.take(count).toList();
}

/// What the regions say about each other, in one honest sentence. Null while nothing is ranked.
String? balanceText(RankSummary s) {
  final ranked = [for (final r in s.regions.values) if (r.score != null) r]..sort((a, b) => b.score!.value.compareTo(a.score!.value));
  if (ranked.isEmpty) return null;
  final missing = [for (final r in s.regions.values) if (r.score == null) r.region.label];
  if (missing.isNotEmpty) return '${missing.join(', ')}: not ranked yet. Log a lift for ${missing.length == 1 ? 'it' : 'them'} to complete the picture.';
  final top = ranked.first, low = ranked.last;
  final gap = (top.score!.value - low.score!.value).round();
  if (gap < 1) return 'Well balanced: all six regions are within one rank.';
  return '${top.region.label} lead${top.region.label.endsWith('s') ? '' : 's'}, ${low.region.label.toLowerCase()} trail${low.region.label.endsWith('s') ? '' : 's'} by $gap rank${gap == 1 ? '' : 's'}. '
      'Every region counts the same, so ${low.region.label.toLowerCase()} ${low.region.label.endsWith('s') ? 'have' : 'has'} the most room to raise your overall rank.';
}
