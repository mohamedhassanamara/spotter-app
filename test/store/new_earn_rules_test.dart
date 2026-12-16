import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';

/// The earn rules added with the legendary items: level-ups, the monthly goal, the weekly-target streak, the cardio week, the special
/// Spotters' perks, and the reward screen's names.
const calc = CreditCalculator();

WorkoutFacts facts({int id = 1, int week = 1, int weeksInARow = 0, int month = 0, int levelBefore = 0, int levelAfter = 0, Map<String, String> names = const {}, List<String> prs = const []}) =>
    WorkoutFacts(
      sessionId: id,
      name: 'Pull',
      workingSets: 12,
      loggedAfterwards: false,
      prExerciseIds: prs,
      exerciseNames: names,
      workoutsThisWeek: week,
      weekKey: '2026-12-14',
      targetWeeksInARow: weeksInARow,
      workoutsThisMonth: month,
      monthKey: '2026-12',
      levelBefore: levelBefore,
      levelAfter: levelAfter,
    );

List<CreditEarn> of(List<CreditEarn> e, CreditReason r) => [for (final x in e) if (x.reason == r) x];

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('a record shows the exercise name, never its id (older rows read as words too)', () {
    final e = calc.forWorkout(facts(prs: ['sp_assisted_pull_up_machine', 'Seated_Cable_Rows'], names: {'sp_assisted_pull_up_machine': 'Assisted Pull-Up (Machine)'}));
    final pr = of(e, CreditReason.pr);
    expect(pr.map((p) => p.note), ['Assisted Pull-Up (Machine)', 'Seated Cable Rows']);
    expect(creditNoteText('pr', 'sp_assisted_pull_up_machine'), 'Assisted pull up machine');
    expect(creditNoteText('pr', 'Bench Press'), 'Bench Press');
    expect(creditNoteText('workout', 'Push_Day'), 'Push_Day', reason: 'only record notes are exercise ids');
  });

  test('level up: one reward per level, a bigger one on a border level, once per level', () {
    final e = of(calc.forWorkout(facts(levelBefore: 8, levelAfter: 11)), CreditReason.levelUp);
    expect(e.map((x) => x.sourceEventId), ['level:9', 'level:10', 'level:11']);
    expect(e.map((x) => x.amount), [CreditRules.levelUp, CreditRules.levelBorder, CreditRules.levelUp]);
    expect(of(calc.forWorkout(facts(levelBefore: 11, levelAfter: 11)), CreditReason.levelUp), isEmpty);
    expect(levelUpEarns(0, 5), isEmpty, reason: 'unknown starting level pays nothing');
  });

  test('target streak: from the 2nd week in a row, on the workout that hits the target', () {
    expect(of(calc.forWorkout(facts(week: 3, weeksInARow: 1)), CreditReason.targetRun), isEmpty);
    final run = of(calc.forWorkout(facts(week: 3, weeksInARow: 4)), CreditReason.targetRun).single;
    expect(run.amount, CreditRules.targetRunPerWeek * 4);
    expect(of(calc.forWorkout(facts(week: 3, weeksInARow: 40)), CreditReason.targetRun).single.amount, CreditRules.targetRunPerWeek * CreditRules.targetRunMaxWeeks);
    expect(of(calc.forWorkout(facts(week: 4, weeksInARow: 4)), CreditReason.targetRun), isEmpty, reason: 'only the workout that reaches the target');
  });

  test('targetWeeksInARow counts back from this week', () {
    final mon = DateTime(2026, 12, 14);
    final starts = [
      for (final w in [0, 7, 14, 28]) for (final d in [0, 2, 4]) mon.subtract(Duration(days: w - d)),
    ];
    expect(targetWeeksInARow(starts, week: mon, target: 3), 3, reason: 'this week and the 2 before; the 4th week back is missing');
  });

  test('monthly goal: once, on the 12th workout of the month', () {
    expect(of(calc.forWorkout(facts(month: 11)), CreditReason.monthly), isEmpty);
    expect(of(calc.forWorkout(facts(month: 12)), CreditReason.monthly).single.sourceEventId, 'month:2026-12');
    expect(of(calc.forWorkout(facts(month: 13)), CreditReason.monthly), isEmpty);
  });

  test('cardio week: the session that reaches 150 minutes', () {
    List<CreditEarn> cardio(int min, int week) => of(calc.forCardio(healthWorkoutId: 'h', title: 'Run', minutes: min, weekKey: '2026-12-14', cardioMinutesThisWeek: week), CreditReason.cardioWeek);
    expect(cardio(40, 120), isEmpty);
    expect(cardio(40, 150).single.amount, CreditRules.cardioWeek);
    expect(cardio(40, 200), isEmpty, reason: 'already past 150 before this one');
  });

  test('perks: Stargazer +10%, Lucky 1 in 4 and the same answer for the same workout, Rebirth +50% on streaks and comebacks', () {
    expect(perkBonusXp(MascotPerk.stargazer, 200, seed: 1), 20);
    expect(perkBonusXp(null, 200, seed: 1), 0);
    final lucky = [for (var i = 0; i < 2000; i++) perkBonusXp(MascotPerk.lucky, 100, seed: i)];
    final hits = lucky.where((x) => x > 0).length / lucky.length;
    expect(hits, closeTo(MascotPerks.luckyChance, 0.04));
    expect(lucky.where((x) => x > 0).every((x) => x >= 25 && x <= 100), isTrue);
    expect(perkBonusXp(MascotPerk.lucky, 100, seed: 42), perkBonusXp(MascotPerk.lucky, 100, seed: 42));
    final earns = [
      const CreditEarn(reason: CreditReason.streak, amount: 20, sourceEventId: 's'),
      const CreditEarn(reason: CreditReason.workout, amount: 20, sourceEventId: 'w'),
    ];
    expect(applyRebirth(MascotPerk.rebirth, earns).map((e) => e.amount), [30, 20]);
    expect(applyRebirth(MascotPerk.lucky, earns).map((e) => e.amount), [20, 20]);
  });

  group('Tycoon Spotter', () {
    late AppDatabase db;
    late StoreRepository repo;
    final t0 = DateTime(2026, 12, 15, 22);
    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = StoreRepository(db);
      await repo.credits.debugAdjustTo(5000, t0);
      await repo.buyUnlock(StoreCatalog.mascots.firstWhere((m) => m.perk == MascotPerk.tycoon), at: t0);
    });
    tearDown(() => db.close());

    test('pays nothing unless equipped', () async {
      await repo.markAway(t0);
      expect(await repo.collectAwayIncome(t0.add(const Duration(hours: 5))), 0);
    });

    test('1 per hour away, at most the daily cap, each absence once', () async {
      await repo.setCosmetic(CosmeticSlot.skin, 'mascot:tycoon');
      await repo.markAway(t0);
      final back = t0.add(const Duration(hours: 5, minutes: 40));
      expect(await repo.collectAwayIncome(back), 5);
      expect(await repo.collectAwayIncome(back), 0, reason: 'already collected');
      await repo.markAway(back);
      expect(await repo.collectAwayIncome(back.add(const Duration(hours: 9))), MascotPerks.tycoonPerDay - 5, reason: 'the rest of the daily cap');
    });

    test('a long absence pays the cap for each day, a week at most', () async {
      await repo.setCosmetic(CosmeticSlot.skin, 'mascot:tycoon');
      await repo.markAway(t0);
      expect(await repo.collectAwayIncome(t0.add(const Duration(days: 3))), MascotPerks.tycoonPerDay * 3);
      await repo.markAway(t0.add(const Duration(days: 3)));
      expect(await repo.collectAwayIncome(t0.add(const Duration(days: 40))), MascotPerks.tycoonPerDay * 7);
    });
  });
}
