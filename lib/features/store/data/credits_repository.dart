import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../../core/domain/dates.dart';
import '../domain/credit_rules.dart';

/// A credit row that was written (what the after-workout step and the wallet show).
class PaidCredit {
  const PaidCredit({required this.reason, required this.amount, required this.note, this.uncapped});
  final CreditReason reason;
  final int amount;
  final String note;

  /// What it would have paid without the daily cap (null: not capped).
  final int? uncapped;
}

class InsufficientCredits implements Exception {
  const InsufficientCredits(this.balance, this.price);
  final int balance, price;
  @override
  String toString() => 'Not enough credits: $balance, needs $price';
}

/// The wallet: an append-only ledger (CreditLedger). The balance is always the sum of its rows; nothing edits or deletes a row.
/// Every earn is idempotent per source event: a workout, record, rank, streak milestone, challenge or achievement pays once, however
/// often it is evaluated (re-imports, edits, backfills, restarts). A deleted workout's credits leave through reversal rows, after
/// which its source events may pay again (a re-logged workout pays once in total).
class CreditsRepository {
  CreditsRepository(this._db);
  final AppDatabase _db;

  static const grantSource = 'grant:starting';

  Stream<int> watchBalance() {
    final sum = _db.creditLedger.amount.sum();
    return (_db.selectOnly(_db.creditLedger)..addColumns([sum])).watchSingle().map((r) => r.read(sum) ?? 0);
  }

  Future<int> balance() async {
    final sum = _db.creditLedger.amount.sum();
    return (await (_db.selectOnly(_db.creditLedger)..addColumns([sum])).getSingle()).read(sum) ?? 0;
  }

  Stream<List<CreditLedgerData>> watchLedger() =>
      (_db.select(_db.creditLedger)..orderBy([(t) => OrderingTerm.desc(t.at), (t) => OrderingTerm.desc(t.id)])).watch();

  Future<List<CreditLedgerData>> ledger() => (_db.select(_db.creditLedger)..orderBy([(t) => OrderingTerm.asc(t.id)])).get();

  /// What the everyday (capped) rules have paid on [day] so far: earns minus their reversals.
  Future<int> cappedPaidOn(DateTime day) async {
    final start = dateOnly(day), end = addDays(dateOnly(day), 1);
    final capped = [for (final r in CreditReason.values) if (r.capped) r.name];
    final rows = await (_db.select(_db.creditLedger)
          ..where((t) => t.at.isBiggerOrEqualValue(start) & t.at.isSmallerThanValue(end) & t.reason.isIn(capped) & t.kind.isIn(['earn', 'reversal'])))
        .get();
    return rows.fold<int>(0, (a, r) => a + r.amount);
  }

  /// The earn rows of [sourceEventId] and whether each was reversed.
  Future<({int earns, bool live})> _sourceState(String sourceEventId) async {
    final rows = await (_db.select(_db.creditLedger)..where((t) => t.sourceEventId.equals(sourceEventId) & t.kind.isIn(['earn', 'grant']))).get();
    if (rows.isEmpty) return (earns: 0, live: false);
    final reversed = {
      for (final r in await (_db.select(_db.creditLedger)..where((t) => t.reversesId.isIn(rows.map((e) => e.id)))).get()) r.reversesId,
    };
    return (earns: rows.length, live: rows.any((r) => !reversed.contains(r.id)));
  }

  /// Pays [earns] at [at] for [sessionId]: each source event once, the everyday rules within the daily cap. One transaction.
  /// Returns what was written (an event already paid is skipped; one capped to 0 is still recorded, so it never pays later).
  Future<List<PaidCredit>> award(List<CreditEarn> earns, {required DateTime at, int? sessionId}) {
    if (earns.isEmpty) return Future.value(const []);
    return _db.transaction(() async {
      final fresh = <(CreditEarn, int)>[];
      for (final e in earns) {
        final s = await _sourceState(e.sourceEventId);
        if (s.live) continue;
        fresh.add((e, s.earns));
      }
      final paid = applyDailyCap([for (final f in fresh) f.$1], alreadyToday: await cappedPaidOn(at));
      final out = <PaidCredit>[];
      for (var i = 0; i < paid.length; i++) {
        final (e, amount) = paid[i];
        final capped = amount < e.amount;
        await _db.into(_db.creditLedger).insert(CreditLedgerCompanion.insert(
              at: at,
              amount: amount,
              kind: 'earn',
              reason: e.reason.name,
              sourceEventId: Value(e.sourceEventId),
              sessionId: Value(sessionId),
              generation: Value(fresh[i].$2),
              note: Value(e.note),
              uncapped: Value(capped ? e.amount : null),
            ));
        out.add(PaidCredit(reason: e.reason, amount: amount, note: e.note, uncapped: capped ? e.amount : null));
      }
      return out;
    });
  }

  /// Reverses every live row of [sessionId] (the workout was deleted or replaced). Past rows stay as they are; one reversal row each.
  Future<int> reverseSession(int sessionId, {required DateTime at, String note = 'Workout deleted'}) => _db.transaction(() async {
        final rows = await (_db.select(_db.creditLedger)..where((t) => t.sessionId.equals(sessionId) & t.kind.equals('earn'))).get();
        if (rows.isEmpty) return 0;
        final reversed = {
          for (final r in await (_db.select(_db.creditLedger)..where((t) => t.reversesId.isIn(rows.map((e) => e.id)))).get()) r.reversesId,
        };
        var total = 0;
        for (final r in rows) {
          if (reversed.contains(r.id) || r.amount == 0) continue;
          await _db.into(_db.creditLedger).insert(CreditLedgerCompanion.insert(
                at: at,
                amount: -r.amount,
                kind: 'reversal',
                reason: r.reason,
                reversesId: Value(r.id),
                sessionId: Value(sessionId),
                note: Value('$note: ${r.note}'),
              ));
          total += r.amount;
        }
        return total;
      });

  /// Takes [price] for [itemId]; refuses when the balance is short. Returns the spend row's id. Run [then] inside the same transaction
  /// (the purchase record), so a purchase is never half-written.
  Future<int> spend({required int price, required String itemId, required String note, required DateTime at, Future<void> Function(int ledgerId)? then}) =>
      _db.transaction(() async {
        final b = await balance();
        if (price > b) throw InsufficientCredits(b, price);
        final id = await _db.into(_db.creditLedger).insert(CreditLedgerCompanion.insert(
              at: at,
              amount: -price,
              kind: 'spend',
              reason: itemId,
              note: Value(note),
            ));
        if (then != null) await then(id);
        return id;
      });

  /// Takes up to [amount] credits as an ego-lifting penalty for [sessionId] (never below a zero balance). Returns what was taken.
  Future<int> penalize({required int amount, required DateTime at, required int sessionId, required String note}) => _db.transaction(() async {
        final take = amount.clamp(0, await balance());
        if (take <= 0) return 0;
        await _db.into(_db.creditLedger).insert(CreditLedgerCompanion.insert(
              at: at,
              amount: -take,
              kind: 'penalty',
              reason: 'egoPenalty',
              sessionId: Value(sessionId),
              note: Value(note),
            ));
        return take;
      });

  /// The one-time starting balance from history: one ledger row, never twice. Returns the amount (0 when already granted).
  Future<int> grantStartingBalance({required int pastWorkouts, required DateTime at}) => _db.transaction(() async {
        if ((await _sourceState(grantSource)).earns > 0) return 0;
        final amount = CreditRules.startingGrant(pastWorkouts);
        await _db.into(_db.creditLedger).insert(CreditLedgerCompanion.insert(
              at: at,
              amount: amount,
              kind: 'grant',
              reason: CreditReason.startingGrant.name,
              sourceEventId: const Value(grantSource),
              note: Value('$pastWorkouts past workouts × ${CreditRules.grantPerWorkout} (max ${CreditRules.grantCap})'),
            ));
        return amount;
      });

  /// Debug builds only (Settings → Debug): sets the balance to [target] with one visible adjustment row.
  Future<void> debugAdjustTo(int target, DateTime at) => _db.transaction(() async {
        final delta = target - await balance();
        if (delta == 0) return;
        await _db.into(_db.creditLedger).insert(CreditLedgerCompanion.insert(at: at, amount: delta, kind: 'adjust', reason: 'debug', note: const Value('Debug adjustment')));
      });
}
