import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/session_score.dart';

SessionFacts _s(int id, {String type = 'running', required DateTime start, int minutes = 30, double? load, int? zone, double? zoneSec}) =>
    SessionFacts(id: id, type: type, start: start, durationSec: minutes * 60, load: load, mainZone: zone, mainZoneSec: zoneSec);

void main() {
  final day = DateTime(2026, 11, 9, 7);

  test('the formula: 30 min of Zone 2 with no history is a Solid session (score 40)', () {
    final s = scoreSession(_s(1, start: day, load: 60, zone: 2), const []);
    expect(s.intensity, closeTo(25, 0.01));
    expect(s.volume, closeTo(50, 0.01));
    expect(s.baseline, 60);
    expect(s.score, 40);
    expect(s.label, ScoreLabel.solid);
  });

  test('labels by score: Recovery < 20 ≤ Easy < 40 ≤ Solid < 60 ≤ Hard < 80 ≤ Peak', () {
    expect([for (final n in [0, 19, 20, 39, 40, 59, 60, 79, 80, 100]) ScoreLabel.of(n)], [
      ScoreLabel.recovery, ScoreLabel.recovery, ScoreLabel.easy, ScoreLabel.easy, ScoreLabel.solid, ScoreLabel.solid, ScoreLabel.hard, ScoreLabel.hard, ScoreLabel.peak, ScoreLabel.peak,
    ]);
  });

  test('easy and short is Recovery; long hard is Peak', () {
    expect(scoreSession(_s(1, start: day, minutes: 20, load: 20, zone: 1), const []).label, ScoreLabel.recovery);
    expect(scoreSession(_s(1, start: day, minutes: 40, load: 160, zone: 4), const []).label, ScoreLabel.peak);
    expect(scoreSession(_s(1, start: day, minutes: 30, load: 90, zone: 3), const []).label, ScoreLabel.hard);
  });

  test('it is relative to recent history: the same session is harder for someone who usually does less', () {
    final history = [for (var i = 1; i <= 4; i++) _s(10 + i, start: day.subtract(Duration(days: i * 3)), load: 30)];
    final heavy = scoreSession(_s(1, start: day, load: 90, zone: 3), history);
    final fresh = scoreSession(_s(1, start: day, load: 90, zone: 3), const []);
    expect(heavy.baseline, 30);
    expect(heavy.score, greaterThan(fresh.score));
  });

  test('history older than 42 days, later sessions and the session itself are ignored; fewer than 3 recent sessions use the default baseline', () {
    final history = [
      _s(2, start: day.subtract(const Duration(days: 50)), load: 500),
      _s(3, start: day.add(const Duration(days: 1)), load: 500),
      _s(1, start: day, load: 500),
      _s(4, start: day.subtract(const Duration(days: 2)), load: 20),
    ];
    expect(scoreSession(_s(1, start: day, load: 60), history).baseline, ScoreConfig.defaultBaseline);
  });

  test('without heart rate the session is scored as Zone 2 and marked estimated', () {
    final s = scoreSession(_s(1, start: day, minutes: 30), const []);
    expect(s.estimated, isTrue);
    expect(s.score, 40);
  });

  test('personal bests: only against earlier sessions of the same type; a first session has none', () {
    final earlier = [
      _s(1, start: day.subtract(const Duration(days: 9)), minutes: 30, load: 60, zone: 2, zoneSec: 1200),
      _s(2, start: day.subtract(const Duration(days: 5)), minutes: 40, load: 80, zone: 2, zoneSec: 1500),
      _s(3, start: day.subtract(const Duration(days: 4)), type: 'cycling', minutes: 120, load: 400, zone: 3, zoneSec: 6000),
    ];
    final now = _s(9, start: day, minutes: 50, load: 70, zone: 2, zoneSec: 1800);
    expect(personalBests(now, [...earlier, now]), {PersonalBest.longest, PersonalBest.mostTimeInZone});
    expect(personalBests(earlier.first, earlier), isEmpty, reason: 'nothing before it');
    final firstSwim = _s(8, start: day, type: 'swimming', minutes: 30, load: 60);
    expect(personalBests(firstSwim, [...earlier, firstSwim]), isEmpty);
  });
}
