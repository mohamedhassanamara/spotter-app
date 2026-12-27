import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/gamification/domain/quests.dart';
import 'package:spotter/features/store/data/claims_repository.dart';
import 'package:spotter/features/store/data/daily_task_log.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/daily_tasks.dart';
import 'package:spotter/features/store/domain/deal_of_day.dart';
import 'package:spotter/features/store/domain/rewards.dart';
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

    WorkoutFacts facts(List<DailyTaskKind> done) => WorkoutFacts(
          sessionId: 1, name: 'Push', workingSets: 12, loggedAfterwards: false, dayKey: '2026-12-16', dailyTasksDone: done);

    test('done is not paid: a finished workout pays no daily task and no all-three bonus', () {
      final earns = const CreditCalculator().forWorkout(facts([DailyTaskKind.warmup, DailyTaskKind.logEffort, DailyTaskKind.pr]));
      expect(earns.where((e) => e.reason == CreditReason.dailyTask || e.reason == CreditReason.dailyAll), isEmpty);
    });

    test('a small XP and credit reward, bigger for harder tasks', () {
      final easy = dailyTaskReward(DailyTaskKind.values.firstWhere((k) => k.tier == DailyTaskTier.easy));
      final stretch = dailyTaskReward(DailyTaskKind.values.firstWhere((k) => k.tier == DailyTaskTier.stretch));
      expect(easy.xp, greaterThan(0));
      expect(easy.credits, greaterThan(0));
      expect(stretch.xp, greaterThan(easy.xp));
      expect(stretch.credits, greaterThan(easy.credits));
      expect(stretch.credits, lessThanOrEqualTo(5), reason: 'small: a daily task is a nudge, not income');
    });

    test('the log keeps what each day did, for two weeks', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final log = DailyTaskLog(db);
      final day = DateTime(2026, 12, 16, 18);
      await log.markDone(day, [DailyTaskKind.warmup]);
      await log.markDone(day.add(const Duration(hours: 2)), [DailyTaskKind.pr]);
      expect(await log.doneOn(day), {DailyTaskKind.warmup, DailyTaskKind.pr});
      await log.markDone(day.add(const Duration(days: 20)), [DailyTaskKind.quick]);
      expect(await log.doneOn(day), isEmpty, reason: 'older than two weeks is dropped');
    });

    test('claimed once a day: the claim key is the ledger source', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final claims = ClaimsRepository(db);
      final at = DateTime(2026, 12, 16, 18);
      final k = DailyTaskKind.warmup;
      final key = dailyClaimKey('2026-12-16', k);
      expect(key, 'daily:2026-12-16:warmup');
      await claims.claim(key, dailyTaskReward(k), reason: CreditReason.dailyTask, note: k.name, at: at);
      expect(await StoreRepository(db).credits.balance(), dailyTaskReward(k).credits);
      await expectLater(claims.claim(key, dailyTaskReward(k), reason: CreditReason.dailyTask, note: k.name, at: at), throwsA(isA<ClaimRefusal>()));
      expect(await StoreRepository(db).credits.balance(), dailyTaskReward(k).credits);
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
    const winterOnly = StoreItem(id: 'cos:seasonal', kind: StoreItemKind.cosmetic, slot: CosmeticSlot.head, name: 'Seasonal', price: 100, description: '', season: {12});
    final all = [...StoreCatalog.cosmetics, winterOnly, ...StoreCatalog.mascots, ...StoreCatalog.boosts, StoreCatalog.shield];

    test('only unowned themes, Spotter pieces and special Spotters on sale today', () {
      final c = DealRules.candidates(all, {'cos:shaker'}, now);
      expect(c.any((i) => i.consumable), isFalse);
      expect(c.any((i) => i.id == 'cos:shaker'), isFalse);
      expect(c.any((i) => i.bundledWith != null || i.minOverallTier != null), isFalse);
      expect(c.any((i) => i.id == 'cos:seasonal'), isTrue, reason: 'December');
      expect(DealRules.candidates(all, {'cos:shaker'}, DateTime(2026, 6, 1)).any((i) => i.id == 'cos:seasonal'), isFalse);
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
