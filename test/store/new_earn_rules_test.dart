import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/rewards.dart';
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

  test('a level-up pays nothing at the finish: its checkpoint reward is claimed by hand', () {
    expect(of(calc.forWorkout(facts(levelBefore: 8, levelAfter: 11)), CreditReason.levelUp), isEmpty);
    expect(CreditReason.levelReward.capped, isFalse);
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

  test('perks: each pulls a different lever', () {
    expect(perkBonusXp(MascotPerk.stargazer, 200), 20);
    expect(perkBonusXp(null, 200), 0);
    expect(perkBonusXp(MascotPerk.lucky, 200), 0, reason: 'Lucky pays credits, not XP');
    expect(perkBonusXp(MascotPerk.valor, 200, prCount: 2), 2 * MascotPerks.valorXpPerRecord);
    expect(perkBonusXp(MascotPerk.dragonfire, 200), 40);
    expect(perkBonusXp(MascotPerk.blessing, 200), 30);

    final earns = [
      const CreditEarn(reason: CreditReason.workout, amount: 20, sourceEventId: 'w'),
      const CreditEarn(reason: CreditReason.pr, amount: 10, sourceEventId: 'p'),
      const CreditEarn(reason: CreditReason.rankTier, amount: 30, sourceEventId: 'r'),
    ];
    // Lucky: 1 in 4 workouts, 10–40 extra, the same answer for the same workout.
    final lucky = [for (var i = 0; i < 2000; i++) applyPerkCredits(MascotPerk.lucky, earns, sessionId: i)];
    final hits = lucky.where((l) => l.length > earns.length).toList();
    expect(hits.length / lucky.length, closeTo(MascotPerks.luckyChance, 0.04));
    expect(hits.every((l) => l.last.reason == CreditReason.perk && l.last.amount >= 10 && l.last.amount <= 40), isTrue);
    expect(applyPerkCredits(MascotPerk.lucky, earns, sessionId: 42).length, applyPerkCredits(MascotPerk.lucky, earns, sessionId: 42).length);
    expect(applyPerkCredits(MascotPerk.lucky, const [], sessionId: 1), isEmpty, reason: 'a workout that pays nothing finds nothing');
    // Valor: records and ranks +50%. Dragonfire: the finish ×2.
    expect(applyPerkCredits(MascotPerk.valor, earns, sessionId: 1).map((e) => e.amount), [20, 15, 45]);
    expect(applyPerkCredits(MascotPerk.dragonfire, earns, sessionId: 1).map((e) => e.amount), [40, 10, 30]);
    expect(applyPerkCredits(MascotPerk.stargazer, earns, sessionId: 1).map((e) => e.amount), [20, 10, 30]);
    // Blessing: +50% on daily tasks and challenges.
    expect(blessedReward(const RewardBundle(xp: 40, credits: 3)).xp, 60);
  });

  test('Phoenix: one free shield a week, never past the most you can hold', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = StoreRepository(db);
    final mon = DateTime(2026, 12, 14, 9);
    expect(await repo.collectPhoenixShield(mon), isFalse, reason: 'not worn');
    final phoenix = StoreCatalog.mascots.firstWhere((m) => m.perk == MascotPerk.rebirth);
    await repo.credits.debugAdjustTo(10000, mon);
    await repo.buyUnlock(phoenix, at: mon);
    await repo.setCosmetic(CosmeticSlot.skin, phoenix.id);
    expect(await repo.collectPhoenixShield(mon), isTrue);
    expect(await repo.collectPhoenixShield(mon.add(const Duration(days: 3))), isFalse, reason: 'once a week');
    expect(await repo.collectPhoenixShield(mon.add(const Duration(days: 7))), isTrue);
    expect(await repo.heldShields(), 2);
    expect(await repo.collectPhoenixShield(mon.add(const Duration(days: 14))), isFalse, reason: 'already holding 2');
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
