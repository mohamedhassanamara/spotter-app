import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../domain/credit_rules.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'credits_repository.dart';
import 'store_repository.dart';

/// A reward that can't be claimed (already claimed, not reached yet, a boost already running…).
class ClaimRefusal implements Exception {
  const ClaimRefusal(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Rewards claimed by hand (weekly challenges, daily tasks, achievements, level checkpoints, season chests) and the inventory they
/// fill. A claim is one transaction: the claim row, the XP, the credits (the ledger's source id is the claim key, so it pays once even
/// outside this class) and the items.
class ClaimsRepository {
  ClaimsRepository(this._db) : _credits = CreditsRepository(_db);
  final AppDatabase _db;
  final CreditsRepository _credits;

  Stream<Set<String>> watchClaimed() => _db.select(_db.rewardClaims).watch().map((r) => {for (final c in r) c.key});
  Future<Set<String>> claimed() async => {for (final c in await _db.select(_db.rewardClaims).get()) c.key};

  /// Live (not reversed) earn rows by source id: rewards paid before claiming existed count as claimed.
  Future<Set<String>> paidSources(Iterable<String> sources) async {
    final ids = sources.toList();
    if (ids.isEmpty) return const {};
    final rows = await (_db.select(_db.creditLedger)..where((t) => t.sourceEventId.isIn(ids) & t.kind.isIn(['earn', 'grant']))).get();
    final reversed = {
      for (final r in await (_db.select(_db.creditLedger)..where((t) => t.reversesId.isIn(rows.map((e) => e.id)))).get()) r.reversesId,
    };
    return {for (final r in rows) if (!reversed.contains(r.id)) r.sourceEventId!};
  }

  /// What a source already paid in credits (live rows): an achievement paid 25 before claiming existed tops up to its new amount.
  Future<int> paidAmount(String source) async {
    final rows = await (_db.select(_db.creditLedger)..where((t) => t.sourceEventId.equals(source) & t.kind.isIn(['earn', 'grant']))).get();
    if (rows.isEmpty) return 0;
    final reversed = {
      for (final r in await (_db.select(_db.creditLedger)..where((t) => t.reversesId.isIn(rows.map((e) => e.id)))).get()) r.reversesId,
    };
    return rows.where((r) => !reversed.contains(r.id)).fold<int>(0, (a, r) => a + r.amount);
  }

  /// Claims [key]: pays [reward] (XP with reason `claim:<key>`, credits under [reason] with source [key]) and adds its items and
  /// unlocks. Refused when [key] was claimed already. [detail] is the line the history shows.
  Future<void> claim(String key, RewardBundle reward,
          {required CreditReason reason, required String note, required DateTime at, String detail = '', String? creditSource}) =>
      _db.transaction(() async {
        final existing = await (_db.select(_db.rewardClaims)..where((t) => t.key.equals(key))).getSingleOrNull();
        if (existing != null) throw const ClaimRefusal('Already claimed');
        await _db.into(_db.rewardClaims).insert(RewardClaimsCompanion.insert(key: key, claimedAt: at, detail: Value(detail)));
        if (reward.xp > 0) {
          await _db.into(_db.xpEvents).insert(XpEventsCompanion.insert(at: at, amount: reward.xp, reason: 'claim:$key'));
        }
        if (reward.credits > 0) {
          final paid = await _credits.award([CreditEarn(reason: reason, amount: reward.credits, sourceEventId: creditSource ?? key, note: note)], at: at);
          if (paid.isEmpty) throw const ClaimRefusal('Already paid');
        }
        for (final i in reward.items) {
          await _db.into(_db.inventoryItems).insert(InventoryItemsCompanion.insert(itemId: i, source: key, acquiredAt: at));
        }
        for (final u in reward.unlocks) {
          await _db.into(_db.ownedItems).insert(OwnedItemsCompanion.insert(itemId: u, acquiredAt: at), mode: InsertMode.insertOrIgnore);
        }
      });

  /// Marks [key] claimed without paying (a reward that already paid the old way).
  Future<void> markClaimed(String key, DateTime at) =>
      _db.into(_db.rewardClaims).insert(RewardClaimsCompanion.insert(key: key, claimedAt: at, detail: const Value('paid before claiming')), mode: InsertMode.insertOrIgnore);

  // ---- the inventory ----

  /// Held items (not used yet), oldest first.
  Stream<List<InventoryItem>> watchInventory() =>
      (_db.select(_db.inventoryItems)..where((t) => t.usedAt.isNull())..orderBy([(t) => OrderingTerm.asc(t.id)])).watch();
  Future<List<InventoryItem>> inventory() =>
      (_db.select(_db.inventoryItems)..where((t) => t.usedAt.isNull())..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

  /// Uses one held [itemId]: a boost starts now (refused while another runs), a shield joins the held shields (at most
  /// [StoreCatalog.maxShields]).
  Future<void> use(String itemId, {required DateTime at}) => _db.transaction(() async {
        final row = await (_db.select(_db.inventoryItems)
              ..where((t) => t.itemId.equals(itemId) & t.usedAt.isNull())
              ..orderBy([(t) => OrderingTerm.asc(t.id)])
              ..limit(1))
            .getSingleOrNull();
        if (row == null) throw const ClaimRefusal('None left');
        final c = Consumable.byId(itemId);
        if (c == null) throw ClaimRefusal('Unknown item $itemId');
        final store = StoreRepository(_db);
        if (c.isBoost) {
          if (await store.activeBoost(at) != null) throw const ClaimRefusal('A boost is already running');
          await _db.into(_db.xpBoosts).insert(XpBoostsCompanion.insert(
                itemId: c.id,
                multiplier: c.multiplier!,
                startedAt: at,
                expiresAt: Value(c.hours == null ? null : at.add(Duration(hours: c.hours!))),
                workoutsLeft: Value(c.workouts),
              ));
        } else {
          if (await store.heldShields() >= StoreCatalog.maxShields) throw const ClaimRefusal('You already hold ${StoreCatalog.maxShields} shields');
          await _db.into(_db.streakShields).insert(StreakShieldsCompanion.insert(boughtAt: at));
        }
        await (_db.update(_db.inventoryItems)..where((t) => t.id.equals(row.id))).write(InventoryItemsCompanion(usedAt: Value(at)));
      });
}
