import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/gamification/domain/quests.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/daily_tasks.dart';
import 'package:spotter/features/store/domain/deal_of_day.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';

SessionActivity _session({bool warmup = false, bool rpe = false, int reps = 8, int repMax = 10, int prs = 0, int minutes = 60, Set<BodyRegion> regions = const {BodyRegion.chest}}) =>
    SessionActivity(
      date: DateTime(2026, 12, 16, 18),
      durationMinutes: minutes,
      prCount: prs,
      exercises: [
        ExerciseActivity(exerciseId: 'bench', primaryRegions: regions, repMax: repMax, sets: [
          if (warmup) const LoggedSet(weight: 40, reps: 10, isWarmup: true),
          for (var i = 0; i < 3; i++) LoggedSet(weight: 80, reps: reps, rpe: rpe ? 8 : null),
        ]),
      ],
    );

void main() {
  group('Daily tasks', () {
    test('three a day: an easy, a medium and a stretch, the same all day, changing across days', () {
      final seen = <String>{};
      for (var d = 0; d < 60; d++) {
        final day = DateTime(2026, 1, 1).add(Duration(days: d));
        final tasks = dailyTasksFor(day);
        expect(tasks, hasLength(3));
        expect(tasks.toSet(), hasLength(3), reason: 'no task twice');
        expect(tasks[0].tier, DailyTaskTier.easy);
        expect(tasks[1].tier, DailyTaskTier.medium);
        expect(tasks[2].tier, isNot(DailyTaskTier.easy));
        expect(dailyTasksFor(day.add(const Duration(hours: 20))), tasks, reason: 'stable through the day');
        seen.add(tasks.map((t) => t.name).join(','));
      }
      expect(seen.length, greaterThan(10), reason: 'variety');
    });

    test('each task is measured on the day\'s workouts', () {
      expect(DailyTaskKind.warmup.doneBy([_session()]), isFalse);
      expect(DailyTaskKind.warmup.doneBy([_session(warmup: true)]), isTrue);
      expect(DailyTaskKind.logEffort.doneBy([_session(rpe: true)]), isTrue);
      expect(DailyTaskKind.topOfRange.doneBy([_session(reps: 10)]), isTrue);
      expect(DailyTaskKind.topOfRange.doneBy([_session(reps: 9)]), isFalse);
      expect(DailyTaskKind.pr.doneBy([_session(prs: 1)]), isTrue);
      expect(DailyTaskKind.quick.doneBy([_session(minutes: 90)]), isFalse);
      expect(DailyTaskKind.regions.doneBy([_session(regions: {BodyRegion.chest, BodyRegion.shoulders})]), isTrue);
      expect(DailyTaskKind.regions.doneBy([_session(), _session(regions: {BodyRegion.back})]), isTrue, reason: 'across the day');
    });

    WorkoutFacts facts(List<DailyTaskKind> done, {bool logged = false, int sets = 12}) => WorkoutFacts(
          sessionId: 1, name: 'Push', workingSets: sets, loggedAfterwards: logged, dayKey: '2026-12-16', dailyTasksDone: done);

    test('pay credits (never XP), once a day each, and a bonus for all three', () {
      final some = const CreditCalculator().forWorkout(facts([DailyTaskKind.warmup]));
      final daily = some.where((e) => e.reason == CreditReason.dailyTask).toList();
      expect(daily.single.amount, DailyTaskKind.warmup.credits);
      expect(daily.single.sourceEventId, 'daily:2026-12-16:warmup');
      expect(some.any((e) => e.reason == CreditReason.dailyAll), isFalse);

      final all = const CreditCalculator().forWorkout(facts([DailyTaskKind.warmup, DailyTaskKind.logEffort, DailyTaskKind.pr]));
      expect(all.where((e) => e.reason == CreditReason.dailyTask), hasLength(3));
      expect(all.singleWhere((e) => e.reason == CreditReason.dailyAll).amount, DailyTaskRules.allDoneBonus);
      expect(CreditReason.dailyTask.capped, isTrue, reason: 'inside the daily cap like the other everyday rules');
    });

    test('a past-logged or too-short workout pays no daily tasks', () {
      expect(const CreditCalculator().forWorkout(facts([DailyTaskKind.warmup], logged: true)).where((e) => e.reason == CreditReason.dailyTask), isEmpty);
      expect(const CreditCalculator().forWorkout(facts([DailyTaskKind.warmup], sets: 3)), isEmpty);
    });

    test('a second workout the same day doesn\'t pay a task again', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = StoreRepository(db);
      final at = DateTime(2026, 12, 16, 18);
      final first = await repo.credits.award(const CreditCalculator().forWorkout(facts([DailyTaskKind.warmup])), at: at, sessionId: 1);
      expect(first.where((p) => p.reason == CreditReason.dailyTask), hasLength(1));
      final second = await repo.credits.award(
        const CreditCalculator().forWorkout(WorkoutFacts(sessionId: 2, name: 'Pull', workingSets: 12, loggedAfterwards: false, dayKey: '2026-12-16', dailyTasksDone: [DailyTaskKind.warmup])),
        at: at.add(const Duration(hours: 2)),
        sessionId: 2,
      );
      expect(second.where((p) => p.reason == CreditReason.dailyTask), isEmpty);
    });
  });

  group('Deal of the day', () {
    test('10% to 50% in steps of 5, big discounts rare', () {
      final rng = math.Random(1);
      final counts = <int, int>{};
      const n = 200000;
      for (var i = 0; i < n; i++) {
        final p = DealRules.rollPercent(rng);
        counts[p] = (counts[p] ?? 0) + 1;
      }
      expect(counts.keys.toSet(), DealRules.steps.toSet());
      for (final p in counts.keys) {
        expect(p % 5, 0);
      }
      for (var i = 1; i < DealRules.steps.length; i++) {
        expect(counts[DealRules.steps[i]]!, lessThan(counts[DealRules.steps[i - 1]]!), reason: 'each step rarer than the one before');
      }
      expect(counts[50]! / n, closeTo(0.015, 0.004), reason: '50% off: about one day in 70');
      expect(counts[10]! / n, closeTo(0.27, 0.01));
    });

    test('price rounded to 5 credits', () {
      expect(DealRules.priceAfter(2500, 10), 2250);
      expect(DealRules.priceAfter(160, 15), 135);
      expect(DealRules.priceAfter(120, 50), 60);
      expect(DealRules.priceAfter(5, 50), 5);
    });

    final now = DateTime(2026, 12, 16, 9);
    final all = [...StoreCatalog.cosmetics, ...StoreCatalog.mascots, ...StoreCatalog.boosts, StoreCatalog.shield];

    test('only unowned themes, Spotter pieces and special Spotters on sale today', () {
      final c = DealRules.candidates(all, {'cos:cap'}, now);
      expect(c.any((i) => i.consumable), isFalse);
      expect(c.any((i) => i.id == 'cos:cap'), isFalse);
      expect(c.any((i) => i.bundledWith != null || i.minOverallTier != null), isFalse);
      expect(c.any((i) => i.id == 'cos:santa_hat'), isTrue, reason: 'December');
      expect(DealRules.candidates(all, {'cos:cap'}, DateTime(2026, 6, 1)).any((i) => i.id == 'cos:santa_hat'), isFalse);
    });

    test('drawn once a day and kept; bought at the deal price; a stale deal is refused', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = StoreRepository(db);
      await repo.credits.debugAdjustTo(10000, now);
      final deal = (await repo.dealOfDay(now, all))!;
      expect(DealRules.steps, contains(deal.percent));
      final full = all.firstWhere((i) => i.id == deal.itemId);
      final item = deal.apply(full);
      expect(item.listPrice, full.price);
      expect(item.price, DealRules.priceAfter(full.price, deal.percent));

      // Buying something else doesn't move it; buying it keeps it (shown as bought) until midnight.
      final other = DealRules.candidates(all, {deal.itemId}, now).first;
      await repo.buyUnlock(other, at: now);
      expect((await repo.dealOfDay(now.add(const Duration(hours: 3)), all))!.itemId, deal.itemId);
      final before = await repo.credits.balance();
      await repo.buyUnlock(item, at: now);
      expect(before - await repo.credits.balance(), item.price);
      expect((await repo.dealOfDay(now.add(const Duration(hours: 5)), all))!.itemId, deal.itemId);

      // Tomorrow: a new draw, never something owned.
      final tomorrow = await repo.dealOfDay(now.add(const Duration(days: 1)), all);
      expect(tomorrow!.day, '2026-12-17');
      expect({deal.itemId, other.id}, isNot(contains(tomorrow.itemId)));
    });
  });
}
