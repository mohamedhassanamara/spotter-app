import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/domain/dates.dart';
import '../../../core/theme/active_theme.dart';
import '../../../core/theme/theme_pack.dart';
import '../../../core/theme/theme_registry.dart';
import '../../companion/rig/mascot_pose.dart';
import '../../gamification/domain/streaks.dart';
import '../domain/boosts_shields.dart';
import '../domain/deal_of_day.dart';
import '../domain/ego_penalty.dart';
import '../domain/store_catalog.dart';
import 'app_icon.dart';
import 'credits_repository.dart';
import 'store_keys.dart';
import 'store_repository.dart';

final storeRepositoryProvider = Provider((ref) => StoreRepository(ref.watch(databaseProvider)));
final creditsRepositoryProvider = Provider((ref) => CreditsRepository(ref.watch(databaseProvider)));

final creditsBalanceProvider = StreamProvider<int>((ref) => ref.watch(creditsRepositoryProvider).watchBalance());
final ledgerProvider = StreamProvider<List<CreditLedgerData>>((ref) => ref.watch(creditsRepositoryProvider).watchLedger());
final ownedItemsProvider = StreamProvider<Set<String>>((ref) => ref.watch(storeRepositoryProvider).watchOwned());
final equippedCosmeticsProvider = StreamProvider<Map<CosmeticSlot, String>>((ref) => ref.watch(storeRepositoryProvider).watchCosmetics());

/// The ego-lifting meter (ego_penalty.dart).
final egoPenaltyProvider = StreamProvider<EgoPenaltyState>((ref) => ref.watch(storeRepositoryProvider).watchEgoPenalty());
final penaltyTierProvider = Provider<PenaltyTier>((ref) => ref.watch(egoPenaltyProvider).value?.tier ?? PenaltyTier.none);

/// The theme the app is drawn in: the equipped one, or the default while the ego penalty locks looks (the choice is kept).
Future<ThemePack> shownTheme(AppDatabase db) async => EgoPenaltyState.decode(await db.getSetting(EgoPenaltyState.settingKey)).tier.locksLooks
    ? ThemePack.mintDark
    : ThemeRegistry.byId(await db.getSetting(StoreKeys.equippedTheme));
final boostsProvider = StreamProvider<List<BoostState>>((ref) => ref.watch(storeRepositoryProvider).watchBoosts());
final shieldsProvider = StreamProvider<List<StreakShield>>((ref) => ref.watch(storeRepositoryProvider).watchShields());
final rewardsProvider = StreamProvider<List<RealReward>>((ref) => ref.watch(storeRepositoryProvider).watchRewards());
final redemptionsProvider = StreamProvider<List<RewardRedemption>>((ref) => ref.watch(storeRepositoryProvider).watchRedemptions());
final weeklyTargetProvider = StreamProvider<int>(
  (ref) => ref.watch(databaseProvider).watchSettings().map((m) => int.tryParse(m['credits_weekly_target'] ?? '') ?? 3),
);

/// The boost running now (re-checked every minute so a 24-hour boost ends on screen).
final activeBoostProvider = Provider<BoostState?>((ref) {
  ref.watch(_minuteTickProvider);
  final now = ref.watch(clockProvider)();
  return (ref.watch(boostsProvider).value ?? const []).where((b) => b.activeAt(now)).firstOrNull;
});

final _minuteTickProvider = StreamProvider<int>((ref) => Stream.periodic(const Duration(minutes: 1), (i) => i));

/// Shields held (not used yet).
final heldShieldsProvider = Provider<int>((ref) => (ref.watch(shieldsProvider).value ?? const []).where((s) => s.usedForDay == null).length);

/// Days a shield covered: the streak counts them as allowed rest days.
final shieldDaysProvider = Provider<List<DateTime>>(
  (ref) => [for (final s in ref.watch(shieldsProvider).value ?? const <StreakShield>[]) if (s.usedForDay != null) parseDayKey(s.usedForDay!)],
);

/// The shield uses not acknowledged yet (Home shows a notice).
final unseenShieldUsesProvider = Provider<List<StreakShield>>(
  (ref) => [for (final s in ref.watch(shieldsProvider).value ?? const <StreakShield>[]) if (s.usedForDay != null && !s.noticeSeen) s],
);

/// Store work at launch and on resume: the one-time starting balance, the starter real-life rewards, and spending a held streak
/// shield when a missed day would end the streak.
class StoreStartup {
  StoreStartup(this._ref);
  final Ref _ref;

  Future<void> run() async {
    final repo = _ref.read(storeRepositoryProvider);
    final now = _ref.read(clockProvider)();
    final history = await _ref.read(historyProvider.future);
    final db = _ref.read(databaseProvider);
    final imported = [for (final r in await db.select(db.importedSessions).get()) r.startedAt];
    final starts = [...streakWorkoutStarts(history), ...imported];
    await repo.credits.grantStartingBalance(pastWorkouts: starts.length, at: now);
    await repo.ensureStarterRewards(now);
    await consumeShields(starts, now);
    await repo.refundRetiredGear(now);
    await repo.collectPhoenixShield(now);
    final earned = await repo.collectAwayIncome(now);
    if (earned > 0) _ref.read(awayIncomeProvider.notifier).set(earned);
  }

  Future<List<String>> consumeShields(List<DateTime> starts, DateTime now) async {
    if (starts.isEmpty) return const [];
    final last = starts.reduce((a, b) => a.isAfter(b) ? a : b);
    return _ref.read(storeRepositoryProvider).consumeShieldsIfNeeded(lastWorkoutDay: last, now: now);
  }
}

final storeStartupProvider = Provider((ref) => StoreStartup(ref));

/// What the Tycoon Spotter just collected (Home shows it once, then clears it).
final awayIncomeProvider = NotifierProvider<AwayIncome, int>(AwayIncome.new);

class AwayIncome extends Notifier<int> {
  @override
  int build() => 0;

  void set(int credits) => state = credits;
  void clear() => state = 0;
}

/// Buying and equipping (the store screen and Settings → Appearance go through here).
class StoreActions {
  StoreActions(this._ref);
  final Ref _ref;

  StoreRepository get _repo => _ref.read(storeRepositoryProvider);
  DateTime get _now => _ref.read(clockProvider)();

  /// Buys [item] (throws [InsufficientCredits] or [StoreRefusal]). An item at a deal price must be today's deal at that price.
  Future<void> buy(StoreItem item) async {
    if (item.listPrice != null) {
      final deal = await _repo.dealOfDay(_now, StoreCatalog.all(ThemeRegistry.all));
      if (deal == null || deal.itemId != item.id || deal.apply(StoreCatalog.byId(item.id, ThemeRegistry.all)!).price != item.price) {
        _ref.invalidate(dealOfDayProvider);
        throw const StoreRefusal('That deal has ended');
      }
    }
    if (item.hasRequirement) {
      final level = _ref.read(levelProvider).level;
      final tier = _ref.read(ranksProvider).value?.overall?.tier.index;
      if (!item.meetsRequirement(level: level, overallTier: tier)) throw StoreRefusal(requirementText(item));
    }
    switch (item.kind) {
      case StoreItemKind.title:
      case StoreItemKind.cover:
      case StoreItemKind.border:
      case StoreItemKind.icon:
        await _repo.buyUnlock(item, at: _now);
      case StoreItemKind.theme:
        final pack = ThemeRegistry.byId(item.themeId);
        await _repo.buyUnlock(item, at: _now, bundledTop: pack.spotterOutfit);
      case StoreItemKind.mascot:
        await _repo.buyUnlock(item, at: _now);
      case StoreItemKind.cosmetic:
        final tier = _ref.read(ranksProvider).value?.overall?.tier.index ?? -1;
        if (item.minOverallTier != null && tier < item.minOverallTier!) throw const StoreRefusal('Reach an overall Diamond rank first');
        if (!item.inSeason(_now)) throw const StoreRefusal('Out of season');
        await _repo.buyUnlock(item, at: _now);
      case StoreItemKind.boost:
        await _repo.buyBoost(item, at: _now);
      case StoreItemKind.shield:
        await _repo.buyShield(item, at: _now);
    }
  }

  /// Equips an owned theme: the whole app redraws in it, and a premium pack dresses Spotter in its top.
  Future<void> equipTheme(String themeId) async {
    final pack = ThemeRegistry.byId(themeId);
    await _repo.equipTheme(pack.id);
    // Under the ego penalty the choice is saved and shown once the lock lifts.
    if (!(await _repo.egoPenalty()).tier.locksLooks) ActiveTheme.equip(pack);
    if (pack.spotterOutfit != null) {
      await _repo.setCosmetic(CosmeticSlot.top, pack.spotterOutfit);
    } else {
      final top = (await _repo.watchCosmetics().first)[CosmeticSlot.top];
      // A pack's top goes with its pack: switching to a plain palette takes it off.
      if (top != null && StoreCatalog.cosmetics.any((c) => c.id == top && c.bundledWith != null)) await _repo.setCosmetic(CosmeticSlot.top, null);
    }
  }

  Future<void> wear(CosmeticSlot slot, String? itemId) => _repo.setCosmetic(slot, itemId);

  /// Puts a title, cover or special border on the profile (null takes it off), or an icon set on the Home Screen.
  Future<void> equipProfile(StoreItemKind kind, String? itemId) async {
    final key = switch (kind) {
      StoreItemKind.title => StoreKeys.equippedTitle,
      StoreItemKind.cover => StoreKeys.equippedCover,
      StoreItemKind.border => StoreKeys.equippedBorder,
      StoreItemKind.icon => StoreKeys.appIcon,
      _ => throw ArgumentError(kind),
    };
    final db = _ref.read(databaseProvider);
    itemId == null ? await db.deleteSetting(key) : await db.putSetting(key, itemId);
    if (kind == StoreItemKind.icon) await _ref.read(appIconSyncProvider).run();
  }
}

/// `Level 40 · overall Platinum`: what an item asks for.
String requirementText(StoreItem i) => [
      if (i.minLevel != null) 'Level ${i.minLevel}',
      if (i.minOverallTier != null) 'overall ${tierLabelOf(i.minOverallTier!)}',
    ].join(' · ');

/// `Lv 40 · Platinum`: the short form for item cards.
String requirementShort(StoreItem i) => [
      if (i.minLevel != null) 'Lv ${i.minLevel}',
      if (i.minOverallTier != null) tierLabelOf(i.minOverallTier!),
    ].join(' · ');

String tierLabelOf(int index) => const ['Iron', 'Bronze', 'Silver', 'Gold', 'Platinum', 'Diamond', 'Champion', 'Olympian', 'Immortal'][index.clamp(0, 8)];

final storeActionsProvider = Provider((ref) => StoreActions(ref));


// ---- Deal of the day ----

/// Today's date (yyyy-MM-dd), changing at midnight.
final todayKeyProvider = Provider<String>((ref) {
  ref.watch(_minuteTickProvider);
  return dayKey(ref.watch(clockProvider)());
});

/// Today's deal (drawn on first look each day and kept).
final dealOfDayProvider = FutureProvider<DealOfDay?>((ref) {
  ref.watch(todayKeyProvider);
  // The ego penalty hides it.
  if (ref.watch(penaltyTierProvider).hidesDeal) return null;
  return ref.watch(storeRepositoryProvider).dealOfDay(ref.read(clockProvider)(), StoreCatalog.all(ThemeRegistry.all));
});

/// [item] at today's deal price when it is today's deal.
StoreItem withDeal(WidgetRef ref, StoreItem item) => ref.watch(dealOfDayProvider).value?.apply(item) ?? item;

/// What Spotter wears, from the equipped pieces [m]: every gear slot, the pack's top, and the special Spotter unless [withSkin] is
/// false.
MascotOutfit outfitOf(Map<CosmeticSlot, String> m, {bool withSkin = true}) => MascotOutfit(
      gear: {
        for (final e in m.entries)
          if (e.key != CosmeticSlot.top && e.key != CosmeticSlot.skin && StoreCatalog.gear.containsKey(e.value)) e.value,
      },
      top: m[CosmeticSlot.top],
      skin: withSkin ? m[CosmeticSlot.skin] : null,
    );
