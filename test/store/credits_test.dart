import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';

const calc = CreditCalculator();

WorkoutFacts facts({
  int id = 1,
  int sets = 12,
  bool logged = false,
  bool duplicate = false,
  List<String> prs = const [],
  List<RankStep> ranks = const [],
  int streakBefore = 0,
  int streakAfter = 0,
  int week = 1,
  int? daysSince = 1,
  List<String> achievements = const [],
}) =>
    WorkoutFacts(
      sessionId: id,
      name: 'Push',
      workingSets: sets,
      loggedAfterwards: logged,
      duplicate: duplicate,
      prExerciseIds: prs,
      rankSteps: ranks,
      streakRunStart: '2026-12-01',
      streakBefore: streakBefore,
      streakAfter: streakAfter,
      workoutsThisWeek: week,
      weekKey: '2026-W50',
      daysSincePrevious: daysSince,
      achievementKeys: achievements,
    );

RankStep step(RankScope scope, int tier, {bool newTier = false, int division = 2}) =>
    RankStep(scope: scope, id: scope.name, name: scope.name, tierIndex: tier, division: division, newTier: newTier, label: 'x');

int total(List<CreditEarn> e) => e.fold(0, (a, b) => a + b.amount);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('earn rules', () {
    test('a finished workout with enough working sets pays the base reward', () {
      final e = calc.forWorkout(facts());
      expect(e.single.reason, CreditReason.workout);
      expect(e.single.amount, CreditRules.workout);
      expect(e.single.sourceEventId, 'workout:1');
    });

    test('too few working sets or a duplicate pays nothing (no reward per set)', () {
      expect(calc.forWorkout(facts(sets: CreditRules.minWorkingSets - 1)), isEmpty);
      expect(calc.forWorkout(facts(duplicate: true)), isEmpty);
      // 30 sets pay what 6 do.
      expect(total(calc.forWorkout(facts(sets: 30))), total(calc.forWorkout(facts(sets: CreditRules.minWorkingSets))));
    });

    test('PRs pay, capped per workout', () {
      final e = calc.forWorkout(facts(prs: ['a', 'b', 'c', 'd', 'e']));
      expect(e.where((x) => x.reason == CreditReason.pr), hasLength(CreditRules.maxPrsPaid));
    });

    test('rank-ups pay more for a new tier and more for higher tiers; overall > muscle > exercise', () {
      int pay(RankStep s) => calc.forWorkout(facts(ranks: [s])).firstWhere((e) => e.reason != CreditReason.workout).amount;
      expect(pay(step(RankScope.exercise, 1, newTier: true)), greaterThan(pay(step(RankScope.exercise, 1))));
      expect(pay(step(RankScope.exercise, 5)), greaterThan(pay(step(RankScope.exercise, 1))));
      expect(pay(step(RankScope.overall, 2, newTier: true)), greaterThan(pay(step(RankScope.muscle, 2, newTier: true))));
      expect(pay(step(RankScope.muscle, 2, newTier: true)), greaterThan(pay(step(RankScope.exercise, 2, newTier: true))));
      expect(calc.forWorkout(facts(ranks: [step(RankScope.overall, 3, newTier: true)])).last.reason, CreditReason.rankTier);
    });

    test('a workout that moves many ranks pays the best few lift and muscle rank-ups, plus the overall rank', () {
      final many = [for (var i = 0; i < 8; i++) RankStep(scope: RankScope.exercise, id: 'e$i', name: 'e$i', tierIndex: 1, division: 1, newTier: i == 5, label: 'x')];
      final e = calc.forWorkout(facts(ranks: [...many, step(RankScope.overall, 2)]));
      final ranks = e.where((x) => x.reason == CreditReason.rankDivision || x.reason == CreditReason.rankTier).toList();
      expect(ranks, hasLength(CreditRules.maxRankStepsPaid + 1));
      expect(ranks.map((r) => r.sourceEventId), contains(startsWith('rank:exercise:e5:')), reason: 'the new tier is among the best');
      expect(ranks.map((r) => r.sourceEventId), contains(startsWith('rank:overall:')));
    });

    test('streak milestones pay when crossed, once per run', () {
      final e = calc.forWorkout(facts(streakBefore: 6, streakAfter: 7));
      expect(e.where((x) => x.reason == CreditReason.streak).single.sourceEventId, 'streak:2026-12-01:7');
      expect(calc.forWorkout(facts(streakBefore: 7, streakAfter: 8)).where((x) => x.reason == CreditReason.streak), isEmpty);
    });

    test('the weekly target pays on the workout that reaches it, not after', () {
      expect(calc.forWorkout(facts(week: 3)).where((x) => x.reason == CreditReason.weeklyTarget), hasLength(1));
      expect(calc.forWorkout(facts(week: 4)).where((x) => x.reason == CreditReason.weeklyTarget), isEmpty);
      expect(calc.forWorkout(facts(week: 2)).where((x) => x.reason == CreditReason.weeklyTarget), isEmpty);
    });

    test('comeback bonus after a week off; achievements are claimed by hand, not paid at the finish', () {
      expect(calc.forWorkout(facts(daysSince: CreditRules.comebackDays)).map((e) => e.reason), contains(CreditReason.comeback));
      expect(calc.forWorkout(facts(daysSince: CreditRules.comebackDays - 1)).map((e) => e.reason), isNot(contains(CreditReason.comeback)));
      expect(calc.forWorkout(facts(achievements: ['first_pr'])).map((e) => e.reason), isNot(contains(CreditReason.achievement)));
    });

    test('a past-logged (or ego-flagged) workout earns the base reward only', () {
      final e = calc.forWorkout(facts(logged: true, prs: ['a'], ranks: [step(RankScope.overall, 4, newTier: true)], streakBefore: 6, streakAfter: 7, week: 3, daysSince: 30));
      expect(e.single.reason, CreditReason.workout);
    });

    test('cardio: base reward from 20 minutes', () {
      expect(calc.forCardio(healthWorkoutId: 'h1', title: 'Run', minutes: 19), isEmpty);
      expect(calc.forCardio(healthWorkoutId: 'h1', title: 'Run', minutes: 25).single.sourceEventId, 'cardio:h1');
    });
  });

  group('daily cap', () {
    test('everyday rules stop at the cap; one-off big events go through', () {
      final earns = [
        const CreditEarn(reason: CreditReason.workout, amount: 20, sourceEventId: 'a'),
        const CreditEarn(reason: CreditReason.pr, amount: 30, sourceEventId: 'b'),
        const CreditEarn(reason: CreditReason.rankTier, amount: 75, sourceEventId: 'c'),
      ];
      final paid = applyDailyCap(earns, alreadyToday: 80, cap: 100);
      expect(paid.map((p) => p.$2), [20, 0, 75]);
    });
  });

  group('ledger', () {
    late AppDatabase db;
    late CreditsRepository repo;
    final day = DateTime(2026, 12, 14, 18);
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = CreditsRepository(db);
    });
    tearDown(() => db.close());

    test('the same workout evaluated again (restart, re-import, backfill) pays once', () async {
      final e = calc.forWorkout(facts(prs: ['bench']));
      await repo.award(e, at: day, sessionId: 1);
      expect(await repo.award(e, at: day, sessionId: 1), isEmpty);
      await repo.award(e, at: day.add(const Duration(days: 3)), sessionId: 1);
      expect(await repo.balance(), CreditRules.workout + CreditRules.pr);
    });

    test('the database refuses a second live earn for one source event', () async {
      await repo.award(calc.forWorkout(facts()), at: day, sessionId: 1);
      await expectLater(
        db.into(db.creditLedger).insert(CreditLedgerCompanion.insert(at: day, amount: 20, kind: 'earn', reason: 'workout', sourceEventId: const Value('workout:1'))),
        throwsA(anything),
      );
    });

    test('deleting reverses with new rows (nothing edited); a re-logged workout pays once in total', () async {
      await repo.award(calc.forWorkout(facts(prs: ['bench'])), at: day, sessionId: 1);
      final before = await repo.ledger();
      expect(await repo.reverseSession(1, at: day), CreditRules.workout + CreditRules.pr);
      expect(await repo.balance(), 0);
      final after = await repo.ledger();
      expect(after.take(before.length).map((r) => (r.id, r.amount)), before.map((r) => (r.id, r.amount)), reason: 'rows are never edited');
      expect(after.skip(before.length).every((r) => r.kind == 'reversal'), isTrue);
      expect(await repo.reverseSession(1, at: day), 0, reason: 'reversing twice does nothing');
      // Edited (replaced) and paid again: once.
      await repo.award(calc.forWorkout(facts()), at: day, sessionId: 1);
      await repo.award(calc.forWorkout(facts()), at: day, sessionId: 1);
      expect(await repo.balance(), CreditRules.workout);
    });

    test('the daily cap holds across workouts of one day, not across days', () async {
      for (var i = 1; i <= 6; i++) {
        await repo.award(calc.forWorkout(facts(id: i, prs: ['a', 'b', 'c'])), at: day, sessionId: i);
      }
      expect(await repo.balance(), CreditRules.dailyCap);
      await repo.award(calc.forWorkout(facts(id: 9)), at: day.add(const Duration(days: 1)), sessionId: 9);
      expect(await repo.balance(), CreditRules.dailyCap + CreditRules.workout);
      // A capped event was recorded at 0 and never pays later.
      final zero = (await repo.ledger()).firstWhere((r) => r.amount == 0);
      expect(zero.uncapped, isNotNull);
      expect(await repo.award([CreditEarn(reason: CreditReason.pr, amount: 8, sourceEventId: zero.sourceEventId!)], at: day.add(const Duration(days: 2))), isEmpty);
    });

    test('the starting grant is one row, capped, and never twice', () async {
      expect(await repo.grantStartingBalance(pastWorkouts: 10, at: day), 10 * CreditRules.grantPerWorkout);
      expect(await repo.grantStartingBalance(pastWorkouts: 10, at: day), 0);
      expect((await repo.ledger()).where((r) => r.kind == 'grant'), hasLength(1));
      final db2 = AppDatabase(NativeDatabase.memory());
      expect(await CreditsRepository(db2).grantStartingBalance(pastWorkouts: 1000, at: day), CreditRules.grantCap);
      await db2.close();
    });
  });
}
