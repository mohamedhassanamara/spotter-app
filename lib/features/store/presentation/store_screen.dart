import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../../companion/rig/mascot_pose.dart';
import '../data/reward_providers.dart';
import '../data/store_providers.dart';
import '../domain/boosts_shields.dart';
import '../domain/deal_of_day.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'cosmetic_art.dart';
import 'profile_cosmetics.dart';
import 'reward_widgets.dart';
import 'how_to_earn_sheet.dart';
import 'purchase_flow.dart';
import 'rewards_screens.dart';
import 'store_widgets.dart';

/// The shelves of the store.
enum StoreShelf {
  spotter('Spotter'),
  themes('Themes'),
  card('My Card'),
  extras('Extras');

  const StoreShelf(this.label);
  final String label;
}

/// The store: today's deal on a lit stage, then one shelf at a time. The balance sits in the corner and opens the wallet.
class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({super.key, this.shelf = StoreShelf.spotter});
  final StoreShelf shelf;

  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen> {
  late StoreShelf _shelf = widget.shelf;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      key: const ValueKey('store-screen'),
      appBar: AppBar(
        title: const Text('Store'),
        actions: [const _Balance(), SizedBox(width: t.screenMargin)],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          const _DealOfTheDay(),
          const _ActiveBoostAndShields(),
          const SizedBox(height: 16),
          SSegmented<StoreShelf>(
            segments: [for (final s in StoreShelf.values) SSegment(s, s.label, key: ValueKey('store-shelf-${s.name}'))],
            selected: _shelf,
            onChanged: (v) => setState(() => _shelf = v),
          ),
          Swap(
            id: _shelf,
            alignment: Alignment.topCenter,
            child: switch (_shelf) {
              StoreShelf.spotter => const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_MascotsSection(), if (StoreFlags.spotterCosmetics) _SpotterSection()]),
              StoreShelf.themes => const _ThemesSection(),
              StoreShelf.card => const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _ProfileSection(kind: StoreItemKind.cover, title: 'Covers'),
                  _ProfileSection(kind: StoreItemKind.border, title: 'Frames'),
                  _ProfileSection(kind: StoreItemKind.title, title: 'Titles'),
                ]),
              StoreShelf.extras => const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_BoostsSection(), MyRewardsSection()]),
            },
          ),
          const SizedBox(height: 20),
          PlainRow(
            key: const ValueKey('how-to-earn'),
            onTap: () => showHowToEarn(context),
            leading: const CoinIcon(size: 26),
            leadingWidth: 42,
            title: 'How you earn credits',
            detail: 'By training. They never cost real money.',
          ),
        ],
      ),
    );
  }
}

/// What you have to spend; opens the wallet.
class _Balance extends ConsumerWidget {
  const _Balance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final balance = ref.watch(creditsBalanceProvider).value;
    return Pressable(
      key: const ValueKey('store-balance'),
      onTap: () => context.push(Routes.wallet),
      semanticLabel: 'Wallet, ${balance ?? 0} credits',
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const CoinIcon(size: 22),
          const SizedBox(width: 8),
          // (Until it is known: a space, never a wrong 0.)
          Text(balance == null ? ' ' : formatCredits(balance), style: AppType.number.copyWith(color: context.tokens.text)),
        ]),
      ),
    );
  }
}

class _ThemesSection extends ConsumerWidget {
  const _ThemesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final equipped = ActiveTheme.equipped.id;
    final all = [for (final i in StoreCatalog.themes(ThemeRegistry.all)) withDeal(ref, i)];
    Widget shelf(String title, Iterable<StoreItem> items) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionTitle(title, padding: const EdgeInsets.fromLTRB(0, 24, 0, 12)),
          _Grid(children: [
            for (final i in items)
              _ItemCard(
                key: ValueKey('store-item-${i.id}'),
                item: i,
                visual: ThemeSwatch(pack: ThemeRegistry.byId(i.themeId), height: 128),
                bare: true,
                owned: isOwned(i, owned),
                equipped: equipped == i.themeId,
                requirements: isOwned(i, owned) ? null : lockParts(ref, i),
                onTap: () => context.push(Routes.storePreview(i.themeId!)),
              ),
          ]),
        ]);
    Iterable<StoreItem> of(ThemeTier tier) => all.where((i) => ThemeRegistry.byId(i.themeId).tier == tier);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (of(ThemeTier.mythic).isNotEmpty) shelf('Alive', of(ThemeTier.mythic)),
      if (of(ThemeTier.legendary).isNotEmpty) shelf('Change as you train', of(ThemeTier.legendary)),
      if (of(ThemeTier.premium).isNotEmpty) shelf('With their own shapes', of(ThemeTier.premium)),
      shelf('Colors', of(ThemeTier.simple)),
    ]);
  }
}

class _ActiveBoostAndShields extends ConsumerWidget {
  const _ActiveBoostAndShields();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boost = ref.watch(activeBoostProvider);
    final shields = ref.watch(heldShieldsProvider);
    final now = ref.watch(clockProvider)();
    return Reveal(child: boost == null && shields == 0 ? null : Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: [
        if (boost != null) Pill('×${_mult(boost.multiplier)} XP, ${boost.remainingLabel(now)}', key: const ValueKey('active-boost'), icon: Icons.bolt_rounded, color: AppColors.xp),
        if (shields > 0) Pill('$shields of ${StoreCatalog.maxShields} shields', key: const ValueKey('held-shields'), icon: Icons.shield_rounded, color: AppColors.streak),
      ]),
    ));
  }
}

String _mult(double m) => m == m.roundToDouble() ? m.toStringAsFixed(0) : m.toString();

class _Grid extends StatelessWidget {
  const _Grid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 12) / 2;
        return Wrap(spacing: 12, runSpacing: 22, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
      });
}

/// One thing on a shelf: its picture on a lit tile, its name, and its price or what you still need. What you wear has a chalk edge.
class _ItemCard extends StatelessWidget {
  const _ItemCard({super.key, required this.item, required this.visual, required this.onTap, this.owned = false, this.equipped = false, this.requirements, this.note, this.bare = false});
  final StoreItem item;
  final Widget visual;
  final VoidCallback onTap;
  final bool owned, equipped;
  final List<(String, bool)>? requirements;

  /// A line under the name: a piece's small bonus.
  final String? note;

  /// The picture is its own tile already.
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      semanticLabel: item.name,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          if (bare) visual else ItemStage(height: 128, color: item.mythic ? rarityColor(Rarity.mythic) : null, child: visual),
          if (equipped)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), border: Border.all(color: t.text, width: 2))),
              ),
            ),
          if (item.listPrice != null && !owned) Positioned(top: 8, left: 8, child: DealBadge(item.percentOff)),
        ]),
        const SizedBox(height: 10),
        Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 16)),
        if (note != null) Text(note!, key: ValueKey('gear-bonus-${item.id}'), maxLines: 5, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(color: t.textSecondary)),
        const SizedBox(height: 4),
        if (item.listPrice != null && !owned && requirements == null)
          FittedBox(fit: BoxFit.scaleDown, child: ItemStateTag(price: item.price, listPrice: item.listPrice))
        else
          ItemStateTag(fill: true, price: item.price, owned: owned, equipped: equipped, requirements: requirements),
      ]),
    );
  }
}

class _SpotterSection extends ConsumerWidget {
  const _SpotterSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final worn = ref.watch(equippedCosmeticsProvider).value ?? const {};
    final now = ref.watch(clockProvider)();
    ref.watch(levelProvider);
    ref.watch(ranksProvider);
    final items = [
      for (final c in StoreCatalog.cosmetics)
        if ((c.bundledWith == null || owned.contains(c.id)) && (c.inSeason(now) || owned.contains(c.id))) withDeal(ref, c),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Gear', padding: EdgeInsets.fromLTRB(0, 28, 0, 2)),
      Text('One piece per spot, all worn together. Each gives a small bonus.', style: AppType.bodyS.copyWith(color: context.tokens.textSecondary)),
      const SizedBox(height: 14),
      _Grid(children: [
        for (final c in items)
          _ItemCard(
            key: ValueKey('store-item-${c.id}'),
            item: c,
            // The piece on its own, so each card shows what it adds.
            visual: CosmeticPreview(item: c, size: 112),
            owned: owned.contains(c.id),
            equipped: worn[c.slot] == c.id,
            note: StoreCatalog.gear[c.id]?.label,
            requirements: owned.contains(c.id) ? null : lockParts(ref, c),
            onTap: () => acquireOrEquip(context, ref, c, equipped: worn[c.slot] == c.id),
          ),
      ]),
    ]);
  }
}

/// Special Spotters: a new look for whichever character is picked, an aura, and a perk while equipped. One at a time.
class _MascotsSection extends ConsumerWidget {
  const _MascotsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final skin = (ref.watch(equippedCosmeticsProvider).value ?? const {})[CosmeticSlot.skin];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Costumes', padding: EdgeInsets.fromLTRB(0, 24, 0, 2)),
      Text('One at a time. Each has a power while it is on.', style: AppType.bodyS.copyWith(color: t.textSecondary)),
      const SizedBox(height: 14),
      _Grid(children: [
        for (final m in [for (final m in StoreCatalog.mascots) withDeal(ref, m)])
          _ItemCard(
            key: ValueKey('store-item-${m.id}'),
            item: m,
            visual: SkinPreview(item: m, size: 112, state: skin == m.id ? MascotState.hyped : MascotState.idle),
            owned: owned.contains(m.id),
            equipped: skin == m.id,
            note: m.perk?.blurb,
            requirements: owned.contains(m.id) ? null : lockParts(ref, m),
            onTap: () => acquireOrEquip(context, ref, m, equipped: skin == m.id),
          ),
      ]),
    ]);
  }
}

class _BoostsSection extends ConsumerWidget {
  const _BoostsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boost = ref.watch(activeBoostProvider);
    final shields = ref.watch(heldShieldsProvider);
    final now = ref.watch(clockProvider)();
    final BoostState? b = boost;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('For your next workouts', padding: EdgeInsets.fromLTRB(0, 24, 0, 4)),
      Rows(children: [
        for (final i in StoreCatalog.boosts)
          PlainRow(
            key: ValueKey('store-item-${i.id}'),
            leading: Icon(Icons.bolt_rounded, color: AppColors.xp),
            leadingWidth: 42,
            title: i.name,
            detail: b != null && b.itemId == i.id ? 'Running: ${b.remainingLabel(now)}' : (b != null ? 'One boost at a time' : null),
            chevron: false,
            trailing: ItemStateTag(price: i.price, locked: b != null ? 'Busy' : null),
            onTap: b != null ? null : () => runPurchase(context, ref, PurchaseSubject.item(i)),
          ),
        PlainRow(
          key: const ValueKey('store-item-shield'),
          leading: Icon(Icons.shield_rounded, color: AppColors.hold),
          leadingWidth: 42,
          title: StoreCatalog.shield.name,
          detail: 'Saves your streak on one missed day. You hold $shields of ${StoreCatalog.maxShields}.',
          chevron: false,
          trailing: ItemStateTag(price: StoreCatalog.shield.price, locked: shields >= StoreCatalog.maxShields ? 'Full' : null),
          onTap: shields >= StoreCatalog.maxShields ? null : () => runPurchase(context, ref, PurchaseSubject.item(StoreCatalog.shield)),
        ),
      ]),
    ]);
  }
}

/// The reward row's cooldown state.
String? rewardCooldownText(RealReward r, DateTime? last, DateTime now) {
  final at = rewardAvailableAt(cooldownDays: r.cooldownDays, lastRedeemed: last);
  if (at == null || !now.isBefore(at)) return null;
  return cooldownLabel(at, now);
}


/// Today's deal: one item 10–50% off until midnight. Themes open their preview (at the deal price), the rest the purchase.
class _DealOfTheDay extends ConsumerWidget {
  const _DealOfTheDay();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deal = ref.watch(dealOfDayProvider);
    // Its place is kept while it loads: the page opens with everything below where it stays.
    return StableSlot(id: 'store-deal', estimate: 250, child: deal.isLoading && !deal.hasValue ? null : Reveal(child: _deal(context, ref, deal.value)));
  }

  Widget? _deal(BuildContext context, WidgetRef ref, DealOfDay? deal) {
    final t = context.tokens;
    final full = deal == null ? null : StoreCatalog.byId(deal.itemId, ThemeRegistry.all);
    if (deal == null || full == null) return null;
    final item = deal.apply(full);
    final bought = (ref.watch(ownedItemsProvider).value ?? const <String>{}).contains(item.id);
    final now = ref.watch(clockProvider)();
    ref.watch(todayKeyProvider);
    final left = DateTime(now.year, now.month, now.day + 1).difference(now);
    final ends = left.inHours > 0 ? '${left.inHours} h ${left.inMinutes % 60} min left' : '${left.inMinutes} min left';
    return Pressable(
      key: const ValueKey('deal-of-the-day'),
      onTap: bought
          ? null
          : () => item.themeId != null ? context.push(Routes.storePreview(item.themeId!)) : runPurchase(context, ref, PurchaseSubject.item(item)),
      semanticLabel: 'Today only: ${item.name}, ${item.price} credits',
      child: ItemStage(
        height: 250,
        color: AppColors.credit,
        child: Stack(children: [
          Positioned(
            right: 4,
            top: 0,
            bottom: 0,
            width: 180,
            child: Center(
              child: item.kind == StoreItemKind.theme
                  ? ThemeSwatch(pack: ThemeRegistry.byId(item.themeId), height: 170)
                  : FittedBox(fit: BoxFit.scaleDown, child: itemVisual(item, size: item.kind == StoreItemKind.title ? 110 : 190)),
            ),
          ),
          Positioned(
            left: 20,
            top: 20,
            bottom: 20,
            width: 168,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(bought ? 'Yours' : 'Today only', style: AppType.bodyS.copyWith(color: AppColors.credit, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Text(item.name, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.titleL.copyWith(fontSize: 32, height: 1.0)),
              const Spacer(),
              if (!bought) ...[
                FittedBox(fit: BoxFit.scaleDown, child: DealPrice(price: item.price, listPrice: item.listPrice!, big: true)),
                const SizedBox(height: 4),
              ],
              Text(bought ? 'A new one at midnight' : ends, style: AppType.bodyS.copyWith(color: t.textSecondary)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Titles, covers or special borders: bought, claimed free (level and rank), or mythic (bought, with a level and a rank).
class _ProfileSection extends ConsumerWidget {
  const _ProfileSection({required this.kind, required this.title});
  final StoreItemKind kind;
  final String title;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final look = ref.watch(profileLookProvider).value ?? const ProfileLook();
    final equippedId = switch (kind) { StoreItemKind.title => look.title, StoreItemKind.cover => look.cover, _ => look.border };
    final items = switch (kind) { StoreItemKind.title => StoreCatalog.titles, StoreItemKind.cover => StoreCatalog.covers, _ => StoreCatalog.borders };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(title, padding: const EdgeInsets.fromLTRB(0, 24, 0, 12)),
      _Grid(children: [
        for (final i in items)
          _ItemCard(
            key: ValueKey('store-item-${i.id}'),
            item: i,
            visual: SizedBox(
              height: 128,
              child: Center(
                child: switch (kind) {
                  StoreItemKind.title => TitlePlaque(i.id, width: 150),
                  StoreItemKind.cover => ClipRRect(borderRadius: BorderRadius.circular(18), child: SizedBox(width: 400, height: 128, child: CoverArt(id: i.id))),
                  _ => ProfileAvatar(size: 100, borderId: i.id, photoPath: look.photo, name: look.name),
                },
              ),
            ),
            bare: kind == StoreItemKind.cover,
            owned: owned.contains(i.id),
            equipped: equippedId == i.id,
            requirements: owned.contains(i.id) ? null : lockParts(ref, i),
            onTap: () => acquireOrEquip(context, ref, i, equipped: equippedId == i.id),
          ),
      ]),
    ]);
  }
}
