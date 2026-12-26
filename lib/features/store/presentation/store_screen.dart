import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/theme_pack.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../../companion/rig/mascot_pose.dart';
import '../data/reward_providers.dart';
import '../data/store_providers.dart';
import '../domain/boosts_shields.dart';
import '../domain/deal_of_day.dart';
import '../../../core/theme/rarity_palette.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'cosmetic_art.dart';
import 'profile_cosmetics.dart';
import 'reward_widgets.dart';
import 'how_to_earn_sheet.dart';
import 'purchase_flow.dart';
import 'rewards_screens.dart';
import 'store_widgets.dart';

/// The store: the credits balance, then Featured, Themes, Spotter, Boosts and My rewards. Reached from Profile and Home's credits chip.
class StoreScreen extends ConsumerWidget {
  const StoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final now = ref.watch(clockProvider)();
    final themes = [for (final i in StoreCatalog.themes(ThemeRegistry.all)) withDeal(ref, i)];
    final equippedTheme = ActiveTheme.equipped.id;
    final featured = [
      ...themes.where((i) => ThemeRegistry.byId(i.themeId).mythic && !owned.contains(i.id)),
      ...themes.where((i) => ThemeRegistry.byId(i.themeId).tier == ThemeTier.legendary && !owned.contains(i.id)),
      ...themes.where((i) => ThemeRegistry.byId(i.themeId).premium && !owned.contains(i.id)),
      ...StoreCatalog.cosmetics.where((c) => c.season != null && c.inSeason(now) && !owned.contains(c.id)).map((c) => withDeal(ref, c)),
    ];
    return Scaffold(
      key: const ValueKey('store-screen'),
      appBar: AppBar(
        title: const Text('Store'),
        actions: [
          IconButton(tooltip: 'Wallet history', icon: const Icon(Icons.receipt_long_rounded), onPressed: () => context.push(Routes.wallet)),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
        children: [
          const Entrance(index: 0, child: _BalanceCard()),
          const _ActiveBoostAndShields(),
          const _DealOfTheDay(),
          if (featured.isNotEmpty) ...[
            const SectionTitle('Featured'),
            const SizedBox(height: 10),
            SizedBox(
              height: 214,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: featured.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) => _FeaturedCard(item: featured[i]),
              ),
            ),
          ],
          const SectionTitle('Themes'),
          const SizedBox(height: 10),
          _Grid(children: [
            for (final i in themes)
              _ItemCard(
                key: ValueKey('store-item-${i.id}'),
                item: i,
                visual: ThemeSwatch(pack: ThemeRegistry.byId(i.themeId), height: 104),
                owned: isOwned(i, owned),
                equipped: equippedTheme == i.themeId,
                requirements: isOwned(i, owned) ? null : lockParts(ref, i),
                badge: i.freeUnlock
                    ? 'Free unlock'
                    : switch (ThemeRegistry.byId(i.themeId).tier) {
                        ThemeTier.premium => 'Premium',
                        ThemeTier.legendary => 'Legendary',
                        ThemeTier.mythic => 'Mythic',
                        _ => null,
                      },
                onTap: () => context.push(Routes.storePreview(i.themeId!)),
              ),
          ]),
          if (StoreFlags.spotterCosmetics) const _SpotterSection(),
          const _MascotsSection(),
          const _ProfileSection(kind: StoreItemKind.title, title: 'Titles', blurb: 'Shown under your name on Profile and My Card. Owned: tap to wear, tap again to take off.'),
          const _ProfileSection(kind: StoreItemKind.cover, title: 'Profile covers', blurb: 'The picture across the top of your Profile and My Card.'),
          const _ProfileSection(kind: StoreItemKind.border, title: 'Special borders', blurb: 'A frame around your picture on Profile and My Card.'),
          const SectionTitle('Boosts'),
          const SizedBox(height: 10),
          const _BoostsSection(),
          const MyRewardsSection(),
        ],
      ),
    );
  }
}

class _BalanceCard extends ConsumerWidget {
  const _BalanceCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final balance = ref.watch(creditsBalanceProvider).value;
    return SCard(
      key: const ValueKey('store-balance'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SLabel('Credits'),
        const SizedBox(height: 6),
        Row(children: [
          const CoinIcon(size: 34),
          const SizedBox(width: 10),
          // (Until it is known: a space, never a wrong 0.)
          balance == null ? Text(' ', style: AppType.displayXL) : CountUpText(balance, duration: Motion.emphasized, format: (v) => formatCredits(v.round()), style: AppType.displayXL.copyWith(color: t.text)),
        ]),
        const SizedBox(height: 4),
        Text('Earned by training. No real money, ever.', style: AppType.caption.copyWith(color: t.textSecondary)),
        const SizedBox(height: 14),
        Row(children: [
          Expanded(child: SButton(key: const ValueKey('how-to-earn'), label: 'How to earn', compact: true, variant: SButtonVariant.secondary, onPressed: () => showHowToEarn(context))),
          const SizedBox(width: 10),
          Expanded(child: SButton(label: 'Wallet', compact: true, variant: SButtonVariant.secondary, icon: Icons.receipt_long_rounded, onPressed: () => context.push(Routes.wallet))),
        ]),
      ]),
    );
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
        if (boost != null) Pill('×${_mult(boost.multiplier)} XP · ${boost.remainingLabel(now)}', key: const ValueKey('active-boost'), icon: Icons.bolt_rounded, color: AppColors.xp),
        if (shields > 0) Pill('$shields of ${StoreCatalog.maxShields} shields held', key: const ValueKey('held-shields'), icon: Icons.shield_rounded, color: AppColors.streak),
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
        return Wrap(spacing: 12, runSpacing: 12, children: [for (final ch in children) SizedBox(width: w, child: ch)]);
      });
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({super.key, required this.item, required this.visual, required this.onTap, this.owned = false, this.equipped = false, this.requirements, this.badge, this.note});
  final StoreItem item;
  final Widget visual;
  final VoidCallback onTap;
  final bool owned, equipped;
  final List<(String, bool)>? requirements;
  final String? badge;

  /// A line under the name: a piece's small bonus.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SCard(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      accent: equipped ? t.mint : null,
      semanticLabel: item.name,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Stack(children: [
          Center(child: visual),
          if (item.listPrice != null && !owned) Positioned(top: 6, left: 6, child: DealBadge(item.percentOff)),
          if (badge != null)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: badge == 'Mythic' ? null : (badge == 'Free unlock' ? AppColors.primary : AppColors.credit),
                  gradient: badge == 'Mythic' ? const LinearGradient(colors: RarityPalette.mythicSheen) : null,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(badge!, style: AppType.label.copyWith(fontSize: 12, color: AppColors.onPrimary)),
              ),
            ),
        ]),
        const SizedBox(height: 10),
        Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 15)),
        if (note != null) ...[
          const SizedBox(height: 2),
          Row(children: [
            Icon(Icons.auto_awesome_rounded, size: 12, color: AppColors.credit),
            const SizedBox(width: 4),
            Expanded(child: Text(note!, key: ValueKey('gear-bonus-${item.id}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(fontSize: 12, color: t.textSecondary))),
          ]),
        ],
        const SizedBox(height: 6),
        Align(alignment: Alignment.centerLeft, child: ItemStateTag(price: item.price, listPrice: item.listPrice, owned: owned, equipped: equipped, requirements: requirements)),
      ]),
    );
  }
}

class _FeaturedCard extends ConsumerWidget {
  const _FeaturedCard({required this.item});
  final StoreItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final pack = item.themeId == null ? null : ThemeRegistry.byId(item.themeId);
    return SizedBox(
      width: 280,
      child: SCard(
        key: ValueKey('featured-${item.id}'),
        padding: const EdgeInsets.all(12),
        onTap: () => pack != null ? context.push(Routes.storePreview(pack.id)) : runPurchase(context, ref, PurchaseSubject.item(item)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: pack != null
                ? Row(children: [
                    Expanded(child: ThemeSwatch(pack: pack, height: 120)),
                    const SizedBox(width: 8),
                    if (pack.spotterOutfit != null)
                      CosmeticPreview(item: StoreCatalog.cosmetics.firstWhere((c) => c.id == pack.spotterOutfit), size: 92),
                  ])
                : Center(child: itemVisual(item, size: 110)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text(item.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title)),
            ItemStateTag(price: item.price, listPrice: item.listPrice),
          ]),
          const SizedBox(height: 2),
          Text(item.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: t.textSecondary)),
        ]),
      ),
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
      const SectionTitle('Spotter'),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
        child: Text('Gym gear, one piece per spot, so you can wear it all at once. Owned: tap to put on or take off. Each gives a small bonus (up to +${GearBonus.maxXpPct}% XP and +${GearBonus.maxCredits} credits a workout in all). A special Spotter hides gear, but the bonuses stay.', style: AppType.caption.copyWith(color: context.tokens.textSecondary)),
      ),
      _Grid(children: [
        for (final c in items)
          _ItemCard(
            key: ValueKey('store-item-${c.id}'),
            item: c,
            // The piece on its own, so each card shows what it adds.
            visual: CosmeticPreview(item: c, size: 104),
            owned: owned.contains(c.id),
            equipped: worn[c.slot] == c.id,
            badge: owned.contains(c.id) ? null : (c.mythic ? 'Mythic' : (c.freeUnlock ? 'Free unlock' : null)),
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
      const SectionTitle('Special Spotters'),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
        child: Text('A new look for your Spotter, with a power while it\'s on. Owned: tap to switch, tap again for the original.', style: AppType.caption.copyWith(color: t.textSecondary)),
      ),
      for (final m in [for (final m in StoreCatalog.mascots) withDeal(ref, m)])
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: SCard(
            key: ValueKey('store-item-${m.id}'),
            onTap: () => acquireOrEquip(context, ref, m, equipped: skin == m.id),
            accent: skin == m.id ? t.mint : (m.mythic ? rarityColor(Rarity.mythic) : null),
            glow: m.mythic && !owned.contains(m.id),
            semanticLabel: m.name,
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              SkinPreview(item: m, size: 88, state: skin == m.id ? MascotState.hyped : MascotState.idle),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  // The tag moves under the name when both don't fit ("Equipped" is wider than a price).
                  Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Text(m.name, style: AppType.title.copyWith(fontSize: 16)),
                    if (m.mythic) RarityTag(m.tierRarity),
                    if (m.freeUnlock && !owned.contains(m.id)) FreeUnlockTag(key: ValueKey('free-unlock-${m.id}')),
                    ItemStateTag(price: m.price, listPrice: m.listPrice, owned: owned.contains(m.id), equipped: skin == m.id, requirements: owned.contains(m.id) ? null : lockParts(ref, m)),
                  ]),
                  const SizedBox(height: 2),
                  Text(m.description, style: AppType.caption.copyWith(color: t.textSecondary)),
                  if (m.perk != null) ...[
                    const SizedBox(height: 6),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.auto_awesome_rounded, size: 14, color: AppColors.credit),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text.rich(TextSpan(children: [
                          TextSpan(text: '${m.perk!.label}. ', style: const TextStyle(fontWeight: FontWeight.w700)),
                          TextSpan(text: m.perk!.blurb),
                        ]), style: AppType.caption.copyWith(color: t.text)),
                      ),
                    ]),
                  ],
                ]),
              ),
            ]),
          ),
        ),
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
    return ListCard(children: [
      for (final i in StoreCatalog.boosts)
        ListRow(
          key: ValueKey('store-item-${i.id}'),
          leading: Text(i.emoji, style: const TextStyle(fontSize: 24)),
          title: Text(i.name),
          subtitle: Text(b != null && b.itemId == i.id ? 'Running: ${b.remainingLabel(now)}' : (b != null ? 'One boost at a time' : 'XP and level only')),
          chevron: false,
          trailing: ItemStateTag(price: i.price, locked: b != null ? 'Busy' : null),
          onTap: b != null ? null : () => runPurchase(context, ref, PurchaseSubject.item(i)),
        ),
      ListRow(
        key: const ValueKey('store-item-shield'),
        leading: Text(StoreCatalog.shield.emoji, style: const TextStyle(fontSize: 24)),
        title: Text(StoreCatalog.shield.name),
        subtitle: Text('$shields of ${StoreCatalog.maxShields} held · covers one missed day'),
        chevron: false,
        trailing: ItemStateTag(price: StoreCatalog.shield.price, locked: shields >= StoreCatalog.maxShields ? 'Full' : null),
        onTap: shields >= StoreCatalog.maxShields ? null : () => runPurchase(context, ref, PurchaseSubject.item(StoreCatalog.shield)),
      ),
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
    return StableSlot(id: 'store-deal', estimate: 176, child: deal.isLoading && !deal.hasValue ? null : Reveal(child: _deal(context, ref, deal.value)));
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
    final ends = left.inHours > 0 ? 'Ends in ${left.inHours} h ${left.inMinutes % 60} min' : 'Ends in ${left.inMinutes} min';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Deal of the day'),
      const SizedBox(height: 10),
      SCard(
        key: const ValueKey('deal-of-the-day'),
        accent: bought ? t.mint : AppColors.credit,
        glow: !bought,
        padding: const EdgeInsets.all(12),
        onTap: bought
            ? null
            : () => item.themeId != null ? context.push(Routes.storePreview(item.themeId!)) : runPurchase(context, ref, PurchaseSubject.item(item)),
        child: Row(children: [
          SizedBox(
            width: 116,
            height: 104,
            child: Stack(children: [
              Center(child: item.kind == StoreItemKind.theme ? ThemeSwatch(pack: ThemeRegistry.byId(item.themeId), height: 92) : itemVisual(item, size: 96)),
              Positioned(top: 0, left: 0, child: DealBadge(deal.percent, big: true)),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.title),
              const SizedBox(height: 4),
              Text(item.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: t.textSecondary)),
              const SizedBox(height: 8),
              Swap(
                id: bought,
                child: bought ? Pill('Bought today', icon: Icons.check_rounded, color: t.mint) : DealPrice(price: item.price, listPrice: item.listPrice!, big: true),
              ),
              const SizedBox(height: 6),
              Row(children: [
                Icon(Icons.schedule_rounded, size: 13, color: t.textSecondary),
                const SizedBox(width: 4),
                Text(bought ? 'A new deal at midnight' : ends, style: AppType.caption.copyWith(color: t.textSecondary)),
              ]),
            ]),
          ),
        ]),
      ),
    ]);
  }
}


/// Titles, covers or special borders: bought, claimed free (level and rank), or mythic (bought, with a level and a rank).
class _ProfileSection extends ConsumerWidget {
  const _ProfileSection({required this.kind, required this.title, required this.blurb});
  final StoreItemKind kind;
  final String title, blurb;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final look = ref.watch(profileLookProvider).value ?? const ProfileLook();
    final equippedId = switch (kind) { StoreItemKind.title => look.title, StoreItemKind.cover => look.cover, _ => look.border };
    final items = switch (kind) { StoreItemKind.title => StoreCatalog.titles, StoreItemKind.cover => StoreCatalog.covers, _ => StoreCatalog.borders };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(title),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
        child: Text(blurb, style: AppType.caption.copyWith(color: context.tokens.textSecondary)),
      ),
      _Grid(children: [
        for (final i in items)
          _ItemCard(
            key: ValueKey('store-item-${i.id}'),
            item: i,
            visual: SizedBox(
              height: 104,
              child: Center(
                child: switch (kind) {
                  StoreItemKind.title => TitlePlaque(i.id, width: 150),
                  StoreItemKind.cover => ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(width: 160, height: 96, child: CoverArt(id: i.id))),
                  _ => ProfileAvatar(size: 100, borderId: i.id, photoPath: look.photo, name: look.name),
                },
              ),
            ),
            owned: owned.contains(i.id),
            equipped: equippedId == i.id,
            requirements: owned.contains(i.id) ? null : lockParts(ref, i),
            badge: i.mythic ? 'Mythic' : (i.freeUnlock ? 'Free unlock' : null),
            onTap: () => acquireOrEquip(context, ref, i, equipped: equippedId == i.id),
          ),
      ]),
    ]);
  }
}
