import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/gamification/domain/stats.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/workout/data/finish_service.dart';
import 'package:spotter/features/workout/domain/after_workout.dart';

SessionSummary summary({int id = 1, int prs = 0, int ego = 0, int xp = 100, int streak = 0, List<RankChange> changes = const []}) => SessionSummary(
      sessionId: id,
      name: 'Push',
      duration: const Duration(minutes: 40),
      volume: 1000,
      workingSets: 9,
      prs: [for (var i = 0; i < prs; i++) const PrRecord(sessionId: 1, exerciseId: 'a', name: 'A', e1rm: 10, previous: 9)],
      xpSession: xp,
      xpBonus: 0,
      levelBefore: 1,
      levelAfter: 1,
      rankChanges: changes,
      rankGains: changes,
      overrideSets: 0,
      egoSets: ego,
      flags: const [],
      achievements: const [],
      questsCompleted: const [],
      healthSaved: null,
      streakAfter: streak,
    );

RankChange up(String name, RankChangeScope scope, double from, double to) => RankChange(name: name, fromScore: RankScore(from), toScore: RankScore(to), scope: scope);

void main() {
  test('the last screen shows what the workout paid, and is left out when it paid nothing', () {
    expect(afterWorkoutSteps(summary(streak: 1)), [AfterStep.congrats, AfterStep.streak, AfterStep.rewards]);
    expect(afterWorkoutSteps(summary(xp: 0)), [AfterStep.congrats]);
  });

  test('the headline names records, and never praises ego lifting', () {
    expect(finishHeadline(summary(prs: 1)), ('NEW', 'RECORD!'));
    expect(finishHeadline(summary(prs: 3)), ('3 NEW', 'RECORDS!'));
    expect(finishHeadline(summary(ego: 2)), ('WORKOUT', 'DONE'));
    expect({for (var i = 0; i < 8; i++) finishHeadline(summary(id: i))}, hasLength(4));
  });

  test('the full-screen moment: overall first; else the best lift with a new tier; not for a new division of a lift', () {
    final division = up('Row', RankChangeScope.exercise, 12.9, 13.1), tier = up('Bench', RankChangeScope.exercise, 8.8, 9.1), overall = up('Overall', RankChangeScope.overall, 9.9, 10.1);
    expect(rankMoment(summary(changes: [division])), isEmpty);
    expect(rankMoment(summary(changes: [division, tier])).map((r) => r.name), ['Bench', 'Row']);
    expect(rankMoment(summary(changes: [division, tier, overall])).map((r) => r.name), ['Overall', 'Row', 'Bench']);
    expect(rankMoment(summary(changes: [up('Chest', RankChangeScope.muscle, 8.8, 9.1)])), isEmpty);
  });
}
