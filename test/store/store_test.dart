import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/dates.dart';
import 'package:spotter/features/gamification/domain/streaks.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/boosts_shields.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late StoreRepository store;
  final now = DateTime(2026, 12, 14, 12);
  final cap = StoreCatalog.cosmetics.firstWhere((c) => c.id == 'cos:shaker');

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    store = StoreRepository(db);
  });
  tearDown(() => db.close());

  Future<void> fund(int n) => store.credits.debugAdjustTo(n, now);

  group('purchases', () {
    test('a purchase takes the price and records the item in one go', () async {
      await fund(500);
      await store.buyUnlock(cap, at: now);
      expect(await store.credits.balance(), 500 - cap.price);
      expect(await store.owned(), {cap.id});
      expect((await store.credits.ledger()).last.kind, 'spend');
    });

    test('insufficient balance: refused, nothing written', () async {
      await fund(cap.price - 1);
      await expectLater(store.buyUnlock(cap, at: now), throwsA(isA<InsufficientCredits>()));
      expect(await store.owned(), isEmpty);
      expect(await store.credits.balance(), cap.price - 1);
      expect(await store.credits.ledger(), hasLength(1));
    });

    test('owned items cannot be bought twice; a premium theme unlocks its Spotter top', () async {
      await fund(5000);
      await store.buyUnlock(cap, at: now);
      await expectLater(store.buyUnlock(cap, at: now), throwsA(isA<StoreRefusal>()));
      final neon = StoreItem(id: 'theme:neon_arena', kind: StoreItemKind.theme, name: 'Neon Arena', price: StoreCatalog.premiumThemePrice, emoji: '', themeId: 'neon_arena', description: '');
      await store.buyUnlock(neon, at: now, bundledTop: 'top_neon');
      expect(await store.owned(), containsAll(['theme:neon_arena', 'top_neon']));
    });
  });

  group('XP boosts', () {
    test('XP only: the bonus is extra XP, nothing else reads it', () {
      final b = BoostState(id: 1, itemId: 'x', multiplier: 1.5, startedAt: now, workoutsLeft: 3);
      expect(boostBonusXp(200, b, now), 100);
      expect(boostBonusXp(200, null, now), 0);
      // Workouts, never hours: still on days later while workouts are left, off once they are used.
      final w2 = BoostState(id: 2, itemId: 'boost:x2_2w', multiplier: 2, startedAt: now, workoutsLeft: 2);
      expect(boostBonusXp(200, w2, now.add(const Duration(days: 9))), 200);
      expect(w2.remainingLabel(now), '2 workouts left');
      final used = BoostState(id: 3, itemId: 'boost:x2_2w', multiplier: 2, startedAt: now, workoutsLeft: 0);
      expect(boostBonusXp(200, used, now), 0);
      expect(StoreCatalog.boosts.every((b) => b.boostWorkouts != null && b.boostWorkouts! > 0), isTrue);
    });

    test('one boost at a time; a workout boost counts down and ends', () async {
      await fund(1000);
      final [w3, w2] = StoreCatalog.boosts;
      await store.buyBoost(w3, at: now);
      await expectLater(store.buyBoost(w2, at: now), throwsA(isA<StoreRefusal>()));
      expect(await store.credits.balance(), 1000 - w3.price, reason: 'a refused boost costs nothing');
      for (var i = 0; i < 3; i++) {
        await store.useBoostWorkout((await store.activeBoost(now))!);
      }
      expect(await store.activeBoost(now), isNull);
      await store.buyBoost(w2, at: now);
      expect((await store.activeBoost(now))!.remainingLabel(now), '2 workouts left');
      expect((await store.activeBoost(now.add(const Duration(days: 30))))?.multiplier, 2, reason: 'no clock on it');
    });
  });

  group('streak shields', () {
    final mon = DateTime(2026, 12, 7, 18); // last workout
    test('kept while the streak is not at risk, spent on the day that would end it', () {
      // Tue and Wed are allowed rest days; Thursday is the first day that would end the streak.
      expect(shieldDaysNeeded(lastWorkoutDay: mon, now: DateTime(2026, 12, 10, 9), heldBoughtAt: [mon], alreadyCovered: {}), isEmpty);
      expect(shieldDaysNeeded(lastWorkoutDay: mon, now: DateTime(2026, 12, 11, 9), heldBoughtAt: [mon], alreadyCovered: {}), ['2026-12-10']);
      // Two shields cover two days; with one, a two-day gap is lost anyway and the shield is kept.
      expect(shieldDaysNeeded(lastWorkoutDay: mon, now: DateTime(2026, 12, 12, 9), heldBoughtAt: [mon, mon], alreadyCovered: {}), ['2026-12-10', '2026-12-11']);
      expect(shieldDaysNeeded(lastWorkoutDay: mon, now: DateTime(2026, 12, 12, 9), heldBoughtAt: [mon], alreadyCovered: {}), isEmpty);
      // A shield bought after the day ended cannot save it.
      expect(shieldDaysNeeded(lastWorkoutDay: mon, now: DateTime(2026, 12, 11, 9), heldBoughtAt: [DateTime(2026, 12, 11, 8)], alreadyCovered: {}), isEmpty);
    });

    test('a covered day keeps the day streak alive', () {
      const calc = DayStreakCalculator();
      final starts = [DateTime(2026, 12, 6, 18), mon];
      final at = DateTime(2026, 12, 11, 9);
      expect(calc.compute(workoutStarts: starts, now: at).days, 0, reason: 'three rest days end it');
      expect(calc.compute(workoutStarts: starts, now: at, shieldDays: [DateTime(2026, 12, 10)]).days, greaterThan(0));
    });

    test('held max 2, consumed by itself once, recorded for the notice', () async {
      await fund(1000);
      await store.buyShield(StoreCatalog.shield, at: mon);
      await store.buyShield(StoreCatalog.shield, at: mon);
      await expectLater(store.buyShield(StoreCatalog.shield, at: mon), throwsA(isA<StoreRefusal>()));
      expect(await store.consumeShieldsIfNeeded(lastWorkoutDay: mon, now: DateTime(2026, 12, 11, 9)), ['2026-12-10']);
      expect(await store.consumeShieldsIfNeeded(lastWorkoutDay: mon, now: DateTime(2026, 12, 11, 20)), isEmpty, reason: 'not twice');
      expect(await store.heldShields(), 1);
      expect((await store.shields()).where((s) => s.usedForDay != null && !s.noticeSeen), hasLength(1));
      await store.markShieldNoticesSeen();
      expect((await store.shields()).where((s) => !s.noticeSeen && s.usedForDay != null), isEmpty);
      expect((await store.shieldDays()).map(dayKey), ['2026-12-10']);
    });
  });

  group('real-life rewards', () {
    test('starter rewards once; redeeming records the date; cooldown refuses until it ends', () async {
      await store.ensureStarterRewards(now);
      await store.ensureStarterRewards(now);
      final rewards = await db.select(db.realRewards).get();
      expect(rewards, hasLength(StoreCatalog.starterRewards.length));
      final meal = rewards.firstWhere((r) => r.cooldownDays == 7);
      await fund(1000);
      await store.redeem(meal, at: now);
      expect((await store.redemptions()).single.at, now);
      await expectLater(store.redeem(meal, at: now.add(const Duration(days: 6))), throwsA(isA<StoreRefusal>()));
      await store.redeem(meal, at: now.add(const Duration(days: 7)));
      expect(await store.credits.balance(), 1000 - 2 * meal.price);
      expect(cooldownLabel(now.add(const Duration(days: 3)), now), 'Again in 3 days');
    });

    test('user rewards: validated, editable, deletable (history kept)', () async {
      await expectLater(store.saveReward(name: ' ', emoji: '🎮', price: 100, now: now), throwsA(isA<StoreRefusal>()));
      await expectLater(store.saveReward(name: 'Game', emoji: '🎮', price: 0, now: now), throwsA(isA<StoreRefusal>()));
      final id = await store.saveReward(name: 'Game', emoji: '🎮', price: 100, now: now);
      await store.saveReward(id: id, name: 'New game', emoji: '🎮', price: 120, now: now);
      final r = (await db.select(db.realRewards).get()).single;
      expect((r.name, r.price), ('New game', 120));
      await fund(500);
      await store.redeem(r, at: now);
      await store.deleteReward(id);
      expect(await db.select(db.realRewards).get(), isEmpty);
      expect((await store.redemptions()).single.name, 'New game');
    });
  });

  test('retired pieces: their price back once, out of the wardrobe', () async {
    await fund(100);
    await db.into(db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: 'cos:cap', acquiredAt: now));
    await db.into(db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: 'cos:sweatbands', acquiredAt: now));
    await store.setCosmetic(CosmeticSlot.head, 'cos:cap');
    expect(await store.refundRetiredGear(now), 200);
    expect(await store.credits.balance(), 300);
    expect(await store.owned(), {'cos:sweatbands'});
    expect((await store.watchCosmetics().first)[CosmeticSlot.head], isNull);
    expect(await store.refundRetiredGear(now), 0);
    expect(await store.credits.balance(), 300);
  });
}
