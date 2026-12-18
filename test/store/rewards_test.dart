import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/gamification/data/gamification_repository.dart';
import 'package:spotter/features/gamification/domain/achievements.dart';
import 'package:spotter/features/store/data/claims_repository.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/rewards.dart';
import 'package:spotter/features/store/domain/seasons.dart';

/// The hand-claimed rewards: level checkpoints, achievements by difficulty, the streak bonus, the seasons and their chests, and the
/// claim / inventory store behind them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('level checkpoints', () {
    test('every 5 levels, and they differ', () {
      expect(levelCheckpointsUpTo(23), [5, 10, 15, 20]);
      final kinds = {
        for (final l in levelCheckpointsUpTo(100)) (levelReward(l).credits > 0, levelReward(l).items.join(','), levelReward(l).unlocks.join(',')),
      };
      expect(kinds.length, greaterThan(8), reason: 'credits, boosts, shields and titles in different mixes');
      for (final l in levelCheckpointsUpTo(200)) {
        expect(levelReward(l).isEmpty, isFalse, reason: 'level $l gives something');
      }
    });

    test('big checkpoints every 25 give a title; ×3 boosts only from level 60', () {
      expect(levelReward(25).unlocks, ['title:dedicated']);
      expect(levelReward(50).unlocks, ['title:veteran']);
      expect(levelReward(50).items, contains(Consumable.shield.id));
      expect(levelReward(10).items, [Consumable.boost2.id]);
      expect(levelReward(70).items, [Consumable.boost3.id]);
      expect(levelReward(200).credits, lessThanOrEqualTo(500));
    });
  });

  group('achievements', () {
    test('pay by how hard they are, not a flat 20', () async {
      final defs = await GamificationRepository.loadAchievementDefs();
      final byLevel = {for (final d in defs) if (d.level != null) d.level!: achievementCredits(d)};
      expect(byLevel[AchievementLevel.bronze]!, lessThan(byLevel[AchievementLevel.silver]!));
      expect(byLevel[AchievementLevel.silver]!, lessThan(byLevel[AchievementLevel.gold]!));
      final amounts = {for (final d in defs) achievementCredits(d)};
      expect(amounts.length, greaterThan(4));
      for (final d in defs) {
        expect(achievementCredits(d), greaterThan(0), reason: d.key);
      }
    });
  });

  test('streak bonus XP grows with the streak and stops at 300', () {
    expect(streakBonusXp(1), 0);
    expect(streakBonusXp(2), 26);
    expect(streakBonusXp(10), greaterThan(streakBonusXp(5)));
    expect(streakBonusXp(400), 300);
    expect(streakBonusReason('2026-12-16'), 'streak:2026-12-16');
  });

  group('seasons', () {
    test('four a year, named, with start, end and days left', () {
      final s = Season.of(DateTime(2026, 12, 16));
      expect(s, const Season(2026, 4));
      expect(s.name, 'Harvest');
      expect(s.start, DateTime(2026, 10));
      expect(s.end, DateTime(2027, 1));
      expect(s.next, const Season(2027, 1));
      expect(s.next.previous, s);
      expect(Season.parse(s.key), s);
      expect(s.daysLeft(DateTime(2026, 12, 31, 20)), 0);
      expect(s.daysLeft(DateTime(2026, 12, 16)), 15);
      expect(s.months, [DateTime(2026, 10), DateTime(2026, 11), DateTime(2026, 12)]);
    });

    test('training days count each calendar day once, inside the season only', () {
      final s = const Season(2026, 4);
      final days = seasonTrainingDays(s, [DateTime(2026, 10, 1, 7), DateTime(2026, 10, 1, 19), DateTime(2026, 11, 2), DateTime(2026, 9, 30)]);
      expect(days, {DateTime(2026, 10, 1), DateTime(2026, 11, 2)});
    });

    test('four chests, rising: the last gives the season title', () {
      final chests = seasonChests(const Season(2026, 1));
      expect(chests, hasLength(4));
      for (var i = 1; i < chests.length; i++) {
        expect(chests[i].days, greaterThan(chests[i - 1].days));
        expect(chests[i].reward.credits, greaterThan(chests[i - 1].reward.credits));
      }
      expect(chests.last.reward.unlocks, [seasonTitleId(const Season(2026, 1))]);
      expect(chests.first.claimKey(const Season(2026, 1)), 'season:2026-1:0');
    });
  });

  group('claims and the inventory', () {
    late AppDatabase db;
    late ClaimsRepository claims;
    final at = DateTime(2026, 12, 16, 9);
    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      claims = ClaimsRepository(db);
    });
    tearDown(() => db.close());

    test('a claim pays XP, credits, items and unlocks once', () async {
      const r = RewardBundle(xp: 100, credits: 40, items: ['shield', 'boost:x2_2w'], unlocks: ['title:veteran']);
      await claims.claim('level:50', r, reason: CreditReason.levelReward, note: 'Level 50', at: at);
      expect(await StoreRepository(db).credits.balance(), 40);
      expect((await db.select(db.xpEvents).get()).single.amount, 100);
      expect((await claims.inventory()).map((i) => i.itemId), ['shield', 'boost:x2_2w']);
      expect((await db.select(db.ownedItems).get()).map((o) => o.itemId), ['title:veteran']);
      expect(await claims.claimed(), {'level:50'});
      expect(Consumable.byId('boost:x2_24h'), Consumable.boost2, reason: 'a retired 24-hour id still resolves');
      await expectLater(claims.claim('level:50', r, reason: CreditReason.levelReward, note: 'Level 50', at: at), throwsA(isA<ClaimRefusal>()));
      expect(await StoreRepository(db).credits.balance(), 40);
    });

    test('a reward paid the old way tops up under its own source', () async {
      await StoreRepository(db).credits.award([const CreditEarn(reason: CreditReason.achievement, amount: 25, sourceEventId: 'achievement:first_pr')], at: at);
      expect(await claims.paidAmount('achievement:first_pr'), 25);
      await claims.claim('achievement:first_pr', const RewardBundle(credits: 35),
          reason: CreditReason.achievement, note: 'top-up', at: at, creditSource: 'achievement:first_pr:topup');
      expect(await StoreRepository(db).credits.balance(), 60);
    });

    test('using items: a boost starts (one at a time), shields up to the max', () async {
      await claims.claim('x', const RewardBundle(items: ['boost:x2_2w', 'boost:x15_3w', 'shield', 'shield', 'shield']),
          reason: CreditReason.levelReward, note: 'x', at: at);
      await claims.use('boost:x2_2w', at: at);
      expect((await StoreRepository(db).activeBoost(at))!.multiplier, 2);
      await expectLater(claims.use('boost:x15_3w', at: at), throwsA(isA<ClaimRefusal>()));
      await claims.use('shield', at: at);
      await claims.use('shield', at: at);
      await expectLater(claims.use('shield', at: at), throwsA(isA<ClaimRefusal>()));
      expect((await claims.inventory()).map((i) => i.itemId), ['boost:x15_3w', 'shield']);
      await expectLater(claims.use('boost:x2_2w', at: at), throwsA(isA<ClaimRefusal>()), reason: 'none left');
    });
  });
}
