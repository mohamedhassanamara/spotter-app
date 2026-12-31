import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/features/ranks/domain/body_regions.dart';
import 'package:spotter/features/ranks/domain/lift_trend.dart';
import 'package:spotter/features/ranks/domain/rank_history.dart';
import 'package:spotter/features/ranks/domain/rank_progress.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/ranks/presentation/balance_chart.dart';
import 'package:spotter/features/ranks/presentation/volume_rows.dart';

void main() {
  final now = DateTime(2026, 12, 31, 18);
  DateTime ago(int d) => DateTime(2026, 12, 31 - d);
  RankPoint point(int d, double v) => RankPoint(date: ago(d), overall: RankScore(v), regions: const {}, muscles: const {}, exercises: {'a': RankScore(v)});

  test('a month ago is the last point on or before that day; none when the history is younger', () {
    final p = [point(40, 1), point(33, 2), point(29, 3), point(0, 4)];
    expect(rankDaysAgo(p, now)!.overall!.value, 2);
    expect(rankDaysAgo([point(20, 1)], now), isNull);
    expect(weeklyScores(p, 'a', now, weeks: 5), [1, 3, 3, 3, 3, 4], reason: 'the end of each week; day 35 still stands where day 40 left it');
  });

  test('rank-ups: only a division never reached before, several at once counted, the start is not one', () {
    final line = [for (final (d, v) in const [(50, 3.2), (40, 3.9), (30, 4.1), (20, 3.8), (10, 4.3), (0, 6.0)]) (date: ago(d), value: v)];
    expect(rankUpDays(line), {ago(30): 1, ago(0): 2});
    expect(rankUpDays(const []), isEmpty);
    expect(rankUpDays([(date: ago(9), value: 17.5), (date: ago(5), value: 18.2), (date: ago(0), value: 19.4)], top: 18), {ago(5): 1}, reason: 'Supernova is one step: climbing on inside it is not a level-up');
  });

  test('the closest rank-ups need the smallest step for their weight; the top of the ladder has none', () {
    final std = StrengthStandard(id: 's', name: 's', kind: StandardKind.free, exerciseIds: const [], anchors: const [0.5, 0.8, 1.1, 1.5, 2]);
    ExerciseRank lift(String id, double best, double? next, double score) => ExerciseRank(
        exerciseId: id, name: id, standard: std, score: RankScore(score), bestE1rm: best, bodyweight: 80, weight: best, reps: 1, date: now, targets: MuscleTargets.empty, nextThresholdKg: next);
    final out = closestRankUps([lift('far', 100, 110, 5.1), lift('near', 200, 204, 7.8), lift('top', 300, null, 25), lift('mid', 20, 21, 4.5)]);
    expect([for (final n in out) n.rank.exerciseId], ['near', 'mid', 'far']);
    expect(out.first.kg, 4);
    expect(out.first.next.label, out.first.nextLabel);
  });

  test('where a lift is heading: four weeks against the four before', () {
    LiftTrend t(List<(int, double)> p) => liftTrend([for (final (d, v) in p) (ago(d), v)], now);
    expect(t([(40, 100), (3, 105)]).direction, LiftDirection.up);
    expect(t([(40, 100), (3, 105)]).change, closeTo(0.05, 1e-9));
    expect(t([(40, 100), (3, 100.5)]).direction, LiftDirection.steady);
    expect(t([(40, 100), (3, 95)]).direction, LiftDirection.down);
    expect(t([(3, 95)]).direction, LiftDirection.fresh);
    expect(t([(90, 80), (60, 95)]).direction, LiftDirection.resting);
    expect(t([(28, 100), (27, 101)]).change, closeTo(0.01, 1e-9), reason: 'day 27 is the first of the last 28 days');
    expect(t([(3, 0)]).now, 0);
  });

  test('the balance rings run from a tier under the weakest region to the one above the strongest', () {
    expect(BalanceChart.range(const [14.3, 19.1]), (3, 7));
    expect(BalanceChart.range(const [0.2, 1]), (0, 2));
    expect(BalanceChart.range(const []), (0, 3));
  });

  test('volume: a muscle that only helps is trained, at half a set each; the coach still looks at direct sets', () {
    const traps = GroupVolume(recentSets: 0, weeklyAverage: 0, helpingSets: 12, helpingAverage: 12);
    expect(volumeLevel(traps), VolumeLevel.onTrack);
    expect(traps.sets, 6);
    expect(traps.coachEasesOff, isFalse);
    expect(volumeLevel(const GroupVolume(recentSets: 0, weeklyAverage: 0, helpingSets: 3)), VolumeLevel.new_);
    expect(volumeLevel(const GroupVolume(recentSets: 0, weeklyAverage: 0)), VolumeLevel.none);
    expect(const GroupVolume(recentSets: 16, weeklyAverage: 10).coachEasesOff, isTrue);
    expect([setsText(6), setsText(6.5), setsText(0)], ['6', '6.5', '0']);
  });
}
