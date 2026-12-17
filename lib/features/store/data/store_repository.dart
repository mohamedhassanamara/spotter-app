import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/domain/dates.dart';
import '../domain/boosts_shields.dart';
import '../domain/credit_rules.dart';
import '../domain/deal_of_day.dart';
import '../domain/ego_penalty.dart';
import '../domain/store_catalog.dart';
import 'credits_repository.dart';
import 'store_keys.dart';

class StoreRefusal implements Exception {
  const StoreRefusal(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What the lifter owns and uses: themes and cosmetics (one-time), XP boosts and streak shields (consumables), real-life rewards.
/// Every purchase is one transaction: the ledger's spend row and the item's record together.
class StoreRepository {
  StoreRepository(this._db) : credits = CreditsRepository(_db);
  final AppDatabase _db;
  final CreditsRepository credits;

  // ---- owned items ----

  Stream<Set<String>> watchOwned() => _db.select(_db.ownedItems).watch().map((rows) => {for (final r in rows) r.itemId});
  Future<Set<String>> owned() async => {for (final r in await _db.select(_db.ownedItems).get()) r.itemId};

  /// Buys a theme or a cosmetic (a premium theme also unlocks its Spotter top).
  Future<void> buyUnlock(StoreItem item, {required DateTime at, String? bundledTop}) async {
    if (item.consumable) throw ArgumentError('Use buyBoost / buyShield');
    if ((await owned()).contains(item.id)) throw const StoreRefusal('Already owned');
    Future<void> record(int? ledgerId) async {
      await _db.into(_db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: item.id, acquiredAt: at, ledgerId: Value(ledgerId)), mode: InsertMode.insertOrIgnore);
      if (bundledTop != null) {
        await _db.into(_db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: bundledTop, acquiredAt: at, ledgerId: Value(ledgerId)), mode: InsertMode.insertOrIgnore);
      }
    }

    if (item.price == 0) return _db.transaction(() => record(null));
    final note = item.listPrice == null ? item.name : '${item.name} · deal of the day, ${item.percentOff}% off';
    await credits.spend(price: item.price, itemId: item.id, note: note, at: at, then: record);
  }

  // ---- deal of the day ----

  /// Today's deal: the one drawn earlier today, else a new draw from what [all] sells that isn't owned (null: nothing left).
  Future<DealOfDay?> dealOfDay(DateTime now, List<StoreItem> all) async {
    final day = dayKey(now);
    final stored = DealOfDay.decode(await _db.getSetting(StoreKeys.dealOfDay));
    if (stored != null && stored.day == day) return stored;
    final dayNumber = DateTime.utc(now.year, now.month, now.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    final deal = DealOfDay.draw(day, dayNumber, DealRules.candidates(all, await owned(), now));
    if (deal != null) await _db.putSetting(StoreKeys.dealOfDay, deal.encode());
    return deal;
  }

  // ---- equipped ----

  Future<String?> equippedTheme() => _db.getSetting(StoreKeys.equippedTheme);
  Future<void> equipTheme(String themeId) => _db.putSetting(StoreKeys.equippedTheme, themeId);

  static Map<CosmeticSlot, String> decodeCosmetics(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final out = <CosmeticSlot, String>{};
      for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries) {
        final slot = CosmeticSlot.values.where((s) => s.name == e.key).firstOrNull;
        if (slot != null) out[slot] = e.value as String;
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  /// What Spotter wears. While the ego penalty locks looks, the special Spotter is off (and its perk with it); the choice is kept.
  Stream<Map<CosmeticSlot, String>> watchCosmetics() => _db
      .watchSettings()
      .map((m) => _worn(decodeCosmetics(m[StoreKeys.equippedCosmetics]), EgoPenaltyState.decode(m[EgoPenaltyState.settingKey])))
      .distinct((a, b) => jsonEncode(_enc(a)) == jsonEncode(_enc(b)));

  static Map<CosmeticSlot, String> _worn(Map<CosmeticSlot, String> equipped, EgoPenaltyState penalty) =>
      penalty.tier.locksLooks ? {for (final e in equipped.entries) if (e.key != CosmeticSlot.skin) e.key: e.value} : equipped;

  // ---- the ego-lifting penalty (ego_penalty.dart) ----

  Future<EgoPenaltyState> egoPenalty() async => EgoPenaltyState.decode(await _db.getSetting(EgoPenaltyState.settingKey));
  Stream<EgoPenaltyState> watchEgoPenalty() => _db.watchSettings().map((m) => EgoPenaltyState.decode(m[EgoPenaltyState.settingKey]));
  Future<void> saveEgoPenalty(EgoPenaltyState s) => _db.putSetting(EgoPenaltyState.settingKey, s.encode());

  static Map<String, String> _enc(Map<CosmeticSlot, String> m) => {for (final e in m.entries) e.key.name: e.value};

  Future<void> setCosmetic(CosmeticSlot slot, String? itemId) async {
    final now = Map<CosmeticSlot, String>.of(decodeCosmetics(await _db.getSetting(StoreKeys.equippedCosmetics)));
    if (itemId == null) {
      now.remove(slot);
    } else {
      now[slot] = itemId;
    }
    await _db.putSetting(StoreKeys.equippedCosmetics, jsonEncode(_enc(now)));
  }

  /// The pieces of gear Spotter wears (every slot but the special Spotter).
  Future<List<String>> equippedGear() async => [
        for (final e in decodeCosmetics(await _db.getSetting(StoreKeys.equippedCosmetics)).entries)
          if (e.key != CosmeticSlot.skin) e.value,
      ];

  /// The special Spotter equipped (`mascot:<id>`), if any.
  Future<String?> equippedSkin() async =>
      _worn(decodeCosmetics(await _db.getSetting(StoreKeys.equippedCosmetics)), await egoPenalty())[CosmeticSlot.skin];

  // ---- the Tycoon Spotter: credits while away ----

  /// The app went to the background (or was closed) at [now].
  Future<void> markAway(DateTime now) => _db.putSetting(StoreKeys.awaySince, '${now.millisecondsSinceEpoch}');

  /// Back in the app: with the Tycoon Spotter equipped, pays 1 credit per whole hour away ([MascotPerks.tycoonPerHour]), at most
  /// [MascotPerks.tycoonPerDay] a day (a week's worth at most for a long absence). Each absence pays once (its start is the source event).
  /// Returns the credits paid.
  Future<int> collectAwayIncome(DateTime now) async {
    final raw = await _db.getSetting(StoreKeys.awaySince);
    await _db.deleteSetting(StoreKeys.awaySince);
    final since = int.tryParse(raw ?? '');
    if (since == null) return 0;
    if (StoreCatalog.perkOf(await equippedSkin()) != MascotPerk.tycoon) return 0;
    final away = now.difference(DateTime.fromMillisecondsSinceEpoch(since));
    final hours = away.inHours;
    if (hours <= 0) return 0;
    final start = dateOnly(now);
    final today = await (_db.select(_db.creditLedger)
          ..where((t) => t.reason.equals(CreditReason.mascotIncome.name) & t.kind.equals('earn') & t.at.isBiggerOrEqualValue(start)))
        .get();
    final paidToday = today.fold<int>(0, (a, r) => a + r.amount);
    final perHour = MascotPerks.tycoonPerHour;
    // Under a day: within what is left of today's cap. Longer: the cap for each day away (a week at most).
    final int amount = hours < 24
        ? math.min(hours * perHour, math.max(0, MascotPerks.tycoonPerDay - paidToday))
        : math.min(hours * perHour, MascotPerks.tycoonPerDay * math.min(7, (hours + 23) ~/ 24));
    if (amount <= 0) return 0;
    final paid = await credits.award([
      CreditEarn(reason: CreditReason.mascotIncome, amount: amount, sourceEventId: 'tycoon:$since', note: 'Tycoon Spotter · $hours h away'),
    ], at: now);
    return paid.fold<int>(0, (a, p) => a + p.amount);
  }

  // ---- retired gear ----

  /// Pieces no longer sold ([StoreCatalog.retiredGear]): each owner gets its price back once, and the piece leaves the wardrobe.
  /// Returns the credits refunded.
  Future<int> refundRetiredGear(DateTime now) async {
    final mine = await owned();
    var total = 0;
    for (final e in StoreCatalog.retiredGear.entries) {
      if (!mine.contains(e.key)) continue;
      final paid = await credits.award([
        CreditEarn(reason: CreditReason.refund, amount: e.value, sourceEventId: 'retired:${e.key}', note: 'Retired piece: ${e.key.replaceFirst('cos:', '').replaceAll('_', ' ')}'),
      ], at: now);
      total += paid.fold<int>(0, (a, p) => a + p.amount);
      await (_db.delete(_db.ownedItems)..where((t) => t.itemId.equals(e.key))).go();
    }
    final worn = decodeCosmetics(await _db.getSetting(StoreKeys.equippedCosmetics));
    for (final e in worn.entries) {
      if (StoreCatalog.retiredGear.containsKey(e.value)) await setCosmetic(e.key, null);
    }
    return total;
  }

  // ---- the Phoenix Spotter: a free shield every week ----

  /// With the Phoenix Spotter worn: one free streak shield per week (Monday to Sunday), while fewer than [StoreCatalog.maxShields] are
  /// held. Returns whether one was given.
  Future<bool> collectPhoenixShield(DateTime now) async {
    if (StoreCatalog.perkOf(await equippedSkin()) != MascotPerk.rebirth) return false;
    final week = dayKey(weekStart(dateOnly(now)));
    if (await _db.getSetting(StoreKeys.phoenixWeek) == week) return false;
    if (await heldShields() >= StoreCatalog.maxShields) return false;
    await _db.transaction(() async {
      await _db.into(_db.streakShields).insert(StreakShieldsCompanion.insert(boughtAt: now));
      await _db.putSetting(StoreKeys.phoenixWeek, week);
    });
    return true;
  }

  // ---- XP boosts ----

  BoostState _boost(XpBoost r) =>
      BoostState(id: r.id, itemId: r.itemId, multiplier: r.multiplier, startedAt: r.startedAt, expiresAt: r.expiresAt, workoutsLeft: r.workoutsLeft);

  Stream<List<BoostState>> watchBoosts() => (_db.select(_db.xpBoosts)..orderBy([(t) => OrderingTerm.desc(t.id)])).watch().map((r) => r.map(_boost).toList());

  Future<BoostState?> activeBoost(DateTime now) async {
    for (final r in await (_db.select(_db.xpBoosts)..orderBy([(t) => OrderingTerm.desc(t.id)])).get()) {
      final b = _boost(r);
      if (b.activeAt(now)) return b;
    }
    return null;
  }

  /// One boost at a time: refused while another runs. It starts now.
  Future<void> buyBoost(StoreItem item, {required DateTime at}) async {
    if (await activeBoost(at) != null) throw const StoreRefusal('A boost is already running');
    await credits.spend(
      price: item.price,
      itemId: item.id,
      note: item.name,
      at: at,
      then: (ledgerId) async {
        if (await activeBoost(at) != null) throw const StoreRefusal('A boost is already running');
        await _db.into(_db.xpBoosts).insert(XpBoostsCompanion.insert(
              itemId: item.id,
              multiplier: item.multiplier!,
              startedAt: at,
              expiresAt: Value(item.boostHours == null ? null : at.add(Duration(hours: item.boostHours!))),
              workoutsLeft: Value(item.boostWorkouts),
              ledgerId: Value(ledgerId),
            ));
      },
    );
  }

  /// A workout used one of the boost's workouts (workout-count boosts only).
  Future<void> useBoostWorkout(BoostState b) async {
    if (b.workoutsLeft == null) return;
    await (_db.update(_db.xpBoosts)..where((t) => t.id.equals(b.id))).write(XpBoostsCompanion(workoutsLeft: Value((b.workoutsLeft! - 1).clamp(0, 99))));
  }

  // ---- streak shields ----

  Stream<List<StreakShield>> watchShields() => (_db.select(_db.streakShields)..orderBy([(t) => OrderingTerm.asc(t.id)])).watch();
  Future<List<StreakShield>> shields() => (_db.select(_db.streakShields)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

  Future<int> heldShields() async => (await shields()).where((s) => s.usedForDay == null).length;

  /// The days shields covered, for the streak.
  Future<List<DateTime>> shieldDays() async => [for (final s in await shields()) if (s.usedForDay != null) parseDayKey(s.usedForDay!)];

  Future<void> buyShield(StoreItem item, {required DateTime at}) async {
    if (await heldShields() >= StoreCatalog.maxShields) throw const StoreRefusal('You already hold ${StoreCatalog.maxShields} shields');
    await credits.spend(
      price: item.price,
      itemId: item.id,
      note: item.name,
      at: at,
      then: (ledgerId) async {
        if (await heldShields() >= StoreCatalog.maxShields) throw const StoreRefusal('You already hold ${StoreCatalog.maxShields} shields');
        await _db.into(_db.streakShields).insert(StreakShieldsCompanion.insert(boughtAt: at, ledgerId: Value(ledgerId)));
      },
    );
  }

  /// Spends held shields on the missed days that would end the streak (see [shieldDaysNeeded]). Returns the days covered now.
  Future<List<String>> consumeShieldsIfNeeded({required DateTime? lastWorkoutDay, required DateTime now}) => _db.transaction(() async {
        final all = await shields();
        final held = all.where((s) => s.usedForDay == null).toList();
        if (held.isEmpty) return const <String>[];
        final days = shieldDaysNeeded(
          lastWorkoutDay: lastWorkoutDay,
          now: now,
          heldBoughtAt: [for (final s in held) s.boughtAt],
          alreadyCovered: {for (final s in all) if (s.usedForDay != null) s.usedForDay!},
        );
        final sorted = [...held]..sort((a, b) => a.boughtAt.compareTo(b.boughtAt));
        for (var i = 0; i < days.length; i++) {
          await (_db.update(_db.streakShields)..where((t) => t.id.equals(sorted[i].id))).write(StreakShieldsCompanion(usedForDay: Value(days[i]), usedAt: Value(now)));
        }
        return days;
      });

  Future<void> markShieldNoticesSeen() =>
      (_db.update(_db.streakShields)..where((t) => t.usedForDay.isNotNull() & t.noticeSeen.equals(false))).write(const StreakShieldsCompanion(noticeSeen: Value(true)));

  // ---- real-life rewards ----

  Stream<List<RealReward>> watchRewards() => (_db.select(_db.realRewards)..orderBy([(t) => OrderingTerm.asc(t.position), (t) => OrderingTerm.asc(t.id)])).watch();
  Stream<List<RewardRedemption>> watchRedemptions() => (_db.select(_db.rewardRedemptions)..orderBy([(t) => OrderingTerm.desc(t.at)])).watch();
  Future<List<RewardRedemption>> redemptions() => (_db.select(_db.rewardRedemptions)..orderBy([(t) => OrderingTerm.desc(t.at)])).get();

  /// The starter rewards, once per install.
  Future<void> ensureStarterRewards(DateTime now) => _db.transaction(() async {
        if (await _db.getSetting(StoreKeys.rewardsSeeded) != null) return;
        var i = 0;
        for (final r in StoreCatalog.starterRewards) {
          await _db.into(_db.realRewards).insert(RealRewardsCompanion.insert(
                name: r.name,
                emoji: r.emoji,
                price: r.price,
                cooldownDays: Value(r.cooldownDays),
                position: Value(i++),
                createdAt: now,
              ));
        }
        await _db.putSetting(StoreKeys.rewardsSeeded, 'true');
      });

  Future<int> saveReward({int? id, required String name, required String emoji, required int price, int? cooldownDays, required DateTime now}) async {
    if (name.trim().isEmpty) throw const StoreRefusal('Give it a name');
    if (price <= 0) throw const StoreRefusal('Set a price above 0');
    final c = RealRewardsCompanion(
      name: Value(name.trim()),
      emoji: Value(emoji.trim().isEmpty ? '🎁' : emoji.trim()),
      price: Value(price),
      cooldownDays: Value(cooldownDays == null || cooldownDays <= 0 ? null : cooldownDays),
    );
    if (id != null) {
      await (_db.update(_db.realRewards)..where((t) => t.id.equals(id))).write(c);
      return id;
    }
    final count = (await _db.select(_db.realRewards).get()).length;
    return _db.into(_db.realRewards).insert(c.copyWith(createdAt: Value(now), position: Value(count)));
  }

  /// Deleting a reward keeps its redemption history (the history stores its name and price).
  Future<void> deleteReward(int id) => (_db.delete(_db.realRewards)..where((t) => t.id.equals(id))).go();

  Future<DateTime?> lastRedeemed(int rewardId) async =>
      (await (_db.select(_db.rewardRedemptions)..where((t) => t.rewardId.equals(rewardId))..orderBy([(t) => OrderingTerm.desc(t.at)])..limit(1)).getSingleOrNull())?.at;

  /// Honor system: records the redemption with its date and takes the price. Refused while the reward's cooldown runs.
  Future<void> redeem(RealReward r, {required DateTime at}) async {
    if (rewardOnCooldown(cooldownDays: r.cooldownDays, lastRedeemed: await lastRedeemed(r.id), now: at)) {
      throw const StoreRefusal('Still on cooldown');
    }
    await credits.spend(
      price: r.price,
      itemId: 'reward:${r.id}',
      note: '${r.emoji} ${r.name}',
      at: at,
      then: (ledgerId) async {
        await _db.into(_db.rewardRedemptions).insert(RewardRedemptionsCompanion.insert(
              rewardId: Value(r.id),
              name: r.name,
              emoji: r.emoji,
              price: r.price,
              at: at,
              ledgerId: Value(ledgerId),
            ));
      },
    );
  }

  // ---- weekly target ----

  Future<int> weeklyTarget() async => int.tryParse(await _db.getSetting(StoreKeys.weeklyTarget) ?? '') ?? 3;
  Future<void> setWeeklyTarget(int n) => _db.putSetting(StoreKeys.weeklyTarget, '${n.clamp(1, 7)}');
}
