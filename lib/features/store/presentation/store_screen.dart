import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../../profile/presentation/hub_art.dart';
import '../data/store_providers.dart';
import '../domain/boosts_shields.dart';
import '../domain/deal_of_day.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'item_cards.dart';
import 'how_to_earn_sheet.dart';
import 'purchase_flow.dart';
import 'rewards_screens.dart';
import 'store_widgets.dart';

/// The store's categories.
enum StoreShelf { today, spotters, gear, themes, icons, profile, boosts, rewards }

/// The store, one category at a time: what is on today, special Spotters, gear, themes, the Profile's looks, boosts and my own rewards.
/// Reached from Profile, Home's credits chip and the inventory (which opens it at a category).
class StoreScreen extends ConsumerStatefulWidget {
  const StoreScreen({super.key, this.shelf});

  /// The category to open at (a [StoreShelf] name).
  final String? shelf;

  @override
  ConsumerState<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends ConsumerState<StoreScreen> {
  late StoreShelf _shelf = StoreShelf.values.where((s) => s.name == widget.shelf && (s != StoreShelf.gear || StoreFlags.spotterCosmetics)).firstOrNull ?? StoreShelf.today;

  static List<Shelf<StoreShelf>> get _shelves => [
        (id: StoreShelf.today, label: 'For you', art: const HubArt(HubObject.store, size: 42), color: AppColors.primary, count: null),
        (id: StoreShelf.spotters, label: 'Spotters', art: ShelfArt.spotters, color: AppColors.credit, count: null),
        if (StoreFlags.spotterCosmetics) (id: StoreShelf.gear, label: 'Gear', art: ShelfArt.gear, color: AppColors.hold, count: null),
        (id: StoreShelf.themes, label: 'Themes', art: ShelfArt.themes, color: AppColors.primary, count: null),
        (id: StoreShelf.icons, label: 'App icon', art: ShelfArt.icons, color: AppColors.credit, count: null),
        (id: StoreShelf.profile, label: 'Profile', art: ShelfArt.borders, color: AppColors.hold, count: null),
        (id: StoreShelf.boosts, label: 'Boosts', art: ShelfArt.boosts, color: AppColors.xp, count: null),
        (id: StoreShelf.rewards, label: 'My rewards', art: const HubArt(HubObject.gift, size: 42), color: AppColors.streak, count: null),
      ];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      key: const ValueKey('store-screen'),
      appBar: AppBar(
        title: const Text('Store'),
        actions: [
          // The balance stays in sight in every category; For you has it large.
          if (_shelf != StoreShelf.today) const PopIn(child: _BalanceChip()),
          SizedBox(width: t.screenMargin - 4),
        ],
      ),
      body: CustomScrollView(key: const ValueKey('store-scroll'), slivers: [
        SliverToBoxAdapter(child: ShelfBar<StoreShelf>(shelves: _shelves, picked: _shelf, keyPrefix: 'store-tab', onPick: (s) => setState(() => _shelf = s))),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(t.screenMargin, 6, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
          sliver: SliverToBoxAdapter(
            child: Swap(
              id: _shelf,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: switch (_shelf) {
                StoreShelf.today => [
                    const Entrance(index: 0, child: _BalanceCard()),
                    const _ActiveBoostAndShields(),
                    const _DealOfTheDay(),
                    _Highlights(onAll: (s) => setState(() => _shelf = s)),
                  ],
                StoreShelf.spotters => const [_SpottersShelf()],
                StoreShelf.gear => const [_GearShelf()],
                StoreShelf.themes => const [_ThemesShelf()],
                StoreShelf.icons => const [AppIconShelf()],
                StoreShelf.profile => const [
                    _ProfileSection(kind: StoreItemKind.title, title: 'Titles', blurb: 'Shown under your name on Profile and My Card.'),
                    SizedBox(height: 14),
                    _ProfileSection(kind: StoreItemKind.cover, title: 'Covers', blurb: 'The picture across the top of your Profile and My Card.'),
                    SizedBox(height: 14),
                    _ProfileSection(kind: StoreItemKind.border, title: 'Borders', blurb: 'A frame around your picture.'),
                  ],
                StoreShelf.boosts => const [_BoostsShelf()],
                StoreShelf.rewards => const [MyRewardsSection()],
              }),
            ),
          ),
        ),
      ]),
    );
  }
}

/// The balance in the app bar; opens the wallet.
class _BalanceChip extends ConsumerWidget {
  const _BalanceChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens, balance = ref.watch(creditsBalanceProvider).value;
    return Pressable(
      key: const ValueKey('store-balance-chip'),
      onTap: () => context.push(Routes.wallet),
      semanticLabel: 'Wallet, ${balance ?? 0} credits',
      child: SizedBox(
        height: 48,
        child: Center(
          widthFactor: 1,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.pill)),
            child: balance == null ? const CoinIcon(size: 16) : CreditAmount(balance, animate: true),
          ),
        ),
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
      accent: AppColors.credit,
      glow: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const CoinIcon(size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              // (Until it is known: a space, never a wrong 0.)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: balance == null ? Text(' ', style: AppType.displayXL) : CountUpText(balance, duration: Motion.emphasized, format: (v) => formatCredits(v.round()), style: AppType.displayXL.copyWith(color: t.text)),
              ),
              Text('Earned by training. No real money, ever.', style: AppType.caption.copyWith(color: t.textSecondary)),
            ]),
          ),
        ]),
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

/// Opens a theme's live preview, or starts the purchase of anything else.
void _open(BuildContext context, WidgetRef ref, StoreItem i) => i.themeId != null ? context.push(Routes.storePreview(i.themeId!)) : acquireOrEquip(context, ref, i, equipped: false);

/// Today's picks: what the balance is enough for right now, then the big ones to save for.
class _Highlights extends ConsumerWidget {
  const _Highlights({required this.onAll});
  final ValueChanged<StoreShelf> onAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value, balance = ref.watch(creditsBalanceProvider).value;
    final now = ref.watch(clockProvider)();
    ref.watch(levelProvider);
    ref.watch(ranksProvider);
    if (owned == null || balance == null) return const SizedBox.shrink();
    final deal = ref.watch(dealOfDayProvider).value?.itemId;
    final all = [
      for (final i in [...StoreCatalog.mascots, ...StoreCatalog.themes(ThemeRegistry.all), if (StoreFlags.spotterCosmetics) ...StoreCatalog.cosmetics, ...StoreCatalog.borders, ...StoreCatalog.covers, ...StoreCatalog.titles, ...StoreCatalog.appIcons])
        if (i.id != deal && !isOwned(i, owned) && !i.rewardOnly && i.bundledWith == null && i.inSeason(now)) i,
    ];
    // The best of each kind first, so the picks are not four of the same.
    final free = [for (final i in all) if (lockReason(ref, i) == null && (i.freeUnlock || i.price <= balance)) i]
      ..sort((a, b) => a.freeUnlock != b.freeUnlock ? (a.freeUnlock ? -1 : 1) : b.price.compareTo(a.price));
    final kinds = <StoreItemKind>{}, picks = <StoreItem>[
      for (final i in free) if (kinds.add(i.kind)) i,
    ];
    for (final i in free) {
      if (picks.length >= 4) break;
      if (!picks.contains(i)) picks.add(i);
    }
    final big = [for (final i in all) if (i.mythic || i.tierRarity == Rarity.legendary && i.kind == StoreItemKind.theme) if (!picks.contains(i)) i]..sort((a, b) => b.price.compareTo(a.price));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (picks.isNotEmpty) ...[
        const SizedBox(height: 6),
        const SectionTitle('You can get these now'),
        const ShelfIntro('You have the credits, or the level, for them.'),
        // Special Spotters have a wide card of their own.
        ShelfGrid(children: [
          for (final i in picks.take(4))
            ItemCard(
              key: ValueKey('store-pick-${i.id}'),
              item: i,
              note: i.perk?.label ?? StoreCatalog.gear[i.id]?.label ?? _kindName(i.kind),
              onTap: () => _open(context, ref, i),
            ),
        ]),
      ],
      if (big.isNotEmpty) ...[
        const SizedBox(height: 6),
        const SectionTitle('Worth saving for'),
        const SizedBox(height: 10),
        SizedBox(
          height: ItemStage.stageHeight + 36 + MediaQuery.textScalerOf(context).scale(102),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: big.length,
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, n) => SizedBox(
              width: 184,
              child: ItemCard(key: ValueKey('featured-${big[n].id}'), item: big[n], locks: lockParts(ref, big[n]), note: big[n].perk?.label ?? _kindName(big[n].kind), onTap: () => _open(context, ref, big[n])),
            ),
          ),
        ),
      ],
      const SizedBox(height: 18),
      SButton(key: const ValueKey('store-browse'), label: 'Browse all Spotters', variant: SButtonVariant.secondary, onPressed: () => onAll(StoreShelf.spotters)),
    ]);
  }

  static String _kindName(StoreItemKind k) => switch (k) {
        StoreItemKind.theme => 'Theme',
        StoreItemKind.cosmetic => 'Gear',
        StoreItemKind.mascot => 'Special Spotter',
        StoreItemKind.title => 'Title',
        StoreItemKind.cover => 'Profile cover',
        StoreItemKind.border => 'Border',
        StoreItemKind.icon => 'App icon',
        _ => '',
      };
}

/// Special Spotters: a new look for whichever character is picked, an aura, and a perk while equipped. One at a time.
class _SpottersShelf extends ConsumerWidget {
  const _SpottersShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ShelfIntro('A new look for your Spotter, with a power while it is on. Tap an owned one to switch, again for the original.', owned: StoreCatalog.mascots.where((m) => owned.contains(m.id)).length, of: StoreCatalog.mascots.length),
      for (final m in StoreCatalog.mascots)
        Padding(padding: const EdgeInsets.only(bottom: 12), child: LiveItemCard(withDeal(ref, m), key: ValueKey('store-item-${m.id}'))),
    ]);
  }
}

class _GearShelf extends ConsumerWidget {
  const _GearShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final now = ref.watch(clockProvider)();
    final items = [
      for (final c in StoreCatalog.cosmetics)
        if ((c.bundledWith == null || owned.contains(c.id)) && (c.inSeason(now) || owned.contains(c.id))) withDeal(ref, c),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ShelfIntro('One piece per spot, all worn at once. Bonuses count per workout, up to +${GearBonus.maxXpPct}% XP and +${GearBonus.maxCredits} credits in all. A special Spotter hides gear, but the bonuses stay.', owned: items.where((c) => owned.contains(c.id)).length, of: items.length),
      ShelfGrid(children: [for (final c in items) LiveItemCard(c, key: ValueKey('store-item-${c.id}'))]),
    ]);
  }
}

class _ThemesShelf extends ConsumerWidget {
  const _ThemesShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final themes = [for (final i in StoreCatalog.themes(ThemeRegistry.all)) withDeal(ref, i)];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ShelfIntro('The whole app in new colors. Tap one to try it before you buy.', owned: themes.where((i) => isOwned(i, owned)).length, of: themes.length),
      ShelfGrid(children: [
        for (final i in themes) 
          // Yours: the button does what it says. The rest are tried on first.
          LiveItemCard(i, key: ValueKey('store-item-${i.id}'), onTap: isOwned(i, owned) && ActiveTheme.equipped.id != i.themeId ? null : () => context.push(Routes.storePreview(i.themeId!))),
      ]),
    ]);
  }
}

/// The icon on the Home Screen: Spotter's own, or one that follows the overall rank.
class AppIconShelf extends StatelessWidget {
  const AppIconShelf({super.key});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const ShelfIntro('Spotter on your Home Screen. All but Spotter\'s own follow your overall rank by themselves, after a workout.'),
        for (final i in StoreCatalog.appIcons) Padding(padding: const EdgeInsets.only(bottom: 12), child: LiveItemCard(i, key: ValueKey('store-item-${i.id}'))),
      ]);
}

class _BoostsShelf extends ConsumerWidget {
  const _BoostsShelf();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(activeBoostProvider), shields = ref.watch(heldShieldsProvider), now = ref.watch(clockProvider)();
    final full = shields >= StoreCatalog.maxShields;
    void buy(StoreItem i) => runPurchase(context, ref, PurchaseSubject.item(i));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const ShelfIntro('Boosts raise XP and level only, never ranks. One runs at a time, and it starts when you buy it.'),
      ShelfGrid(children: [
        for (final i in StoreCatalog.boosts)
          ItemCard(
            key: ValueKey('store-item-${i.id}'),
            item: i,
            note: b != null && b.itemId == i.id ? 'Running: ${b.remainingLabel(now)}' : 'Starts right away',
            busy: b == null ? null : (b.itemId == i.id ? 'Running' : 'One at a time'),
            onTap: b != null ? null : () => buy(i),
          ),
        ItemCard(
          key: const ValueKey('store-item-shield'),
          item: StoreCatalog.shield,
          note: 'Covers one missed day. $shields of ${StoreCatalog.maxShields} held',
          busy: full ? 'Full' : null,
          onTap: full ? null : () => buy(StoreCatalog.shield),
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
    return StableSlot(id: 'store-deal', estimate: 330, child: deal.isLoading && !deal.hasValue ? null : Reveal(child: _deal(context, ref, deal.value)));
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
    final c = stageColor(item), balance = ref.watch(creditsBalanceProvider).value;
    final canBuy = balance != null && balance >= item.price;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionTitle('Deal of the day'),
      const SizedBox(height: 10),
      SCard(
        key: const ValueKey('deal-of-the-day'),
        accent: bought ? t.mint : c,
        padding: EdgeInsets.zero,
        semanticLabel: '${item.name}, ${deal.percent} percent off',
        onTap: bought ? null : () => _open(context, ref, item),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(t.cardRadius - 1),
          child: CustomPaint(
            painter: _DealLight(c, t.card),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                    flex: 11,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Icon(Icons.schedule_rounded, size: 14, color: t.textSecondary),
                        const SizedBox(width: 5),
                        Flexible(child: Text(bought ? 'A new one at midnight' : ends, style: AppType.caption.copyWith(color: t.textSecondary, fontFeatures: AppType.tabular))),
                      ]),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(children: [
                            TextSpan(text: '${deal.percent}%'),
                            TextSpan(text: ' OFF', style: AppType.title.copyWith(fontSize: 20, fontWeight: FontWeight.w900, color: AppColors.credit)),
                          ]),
                          maxLines: 1,
                          style: AppType.displayXL.copyWith(fontSize: 50, height: 1.05, color: AppColors.credit),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(item.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 19)),
                      const SizedBox(height: 2),
                      Text(item.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: t.textSecondary)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  Expanded(flex: 10, child: SizedBox(height: 164, child: FittedBox(child: _dealArt(item)))),
                ]),
                const SizedBox(height: 14),
                Swap(
                  id: (bought, canBuy),
                  child: bought
                      ? Pill('Bought today', icon: Icons.check_rounded, color: t.mint)
                      : canBuy
                          ? _DealButton(item)
                          : ItemAction(item),
                ),
              ]),
            ),
          ),
        ),
      ),
    ]);
  }

  /// The whole Spotter wearing it, or the theme as a small screen held at an angle.
  static Widget _dealArt(StoreItem i) => switch (i.kind) {
        StoreItemKind.theme => Transform.rotate(angle: 0.07, child: SizedBox(width: 172, child: ThemeSwatch(pack: ThemeRegistry.byId(i.themeId), height: 136))),
        StoreItemKind.mascot => SkinPreview(item: i, size: 164),
        _ => CosmeticPreview(item: i, size: 164),
      };
}

/// The deal's price, when there is enough for it: the old one struck through, the new one, and what that saves.
class _DealButton extends StatelessWidget {
  const _DealButton(this.item);
  final StoreItem item;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, was = item.listPrice ?? item.price;
    final text = AppType.title.copyWith(fontSize: 17, color: t.onMint, fontFeatures: AppType.tabular);
    final small = AppType.bodyS.copyWith(color: t.onMint.withValues(alpha: 0.72), fontWeight: FontWeight.w700, fontFeatures: AppType.tabular);
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: t.mint, borderRadius: BorderRadius.circular(14)),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('Get it for ', style: text),
          const CoinIcon(size: 20),
          const SizedBox(width: 5),
          Text(formatCredits(item.price), style: text),
          const SizedBox(width: 9),
          Text(formatCredits(was), style: small.copyWith(decoration: TextDecoration.lineThrough, decorationColor: small.color)),
        ]),
      ),
    );
  }
}

/// The light behind the deal: rays in the item's color opening behind it, on the right.
class _DealLight extends CustomPainter {
  const _DealLight(this.color, this.base);
  final Color color, base;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size, o = Offset(size.width * 0.75, 96), reach = size.width;
    canvas.drawRect(r, Paint()..color = Color.alphaBlend(color.withValues(alpha: 0.07), base));
    final light = Rect.fromCircle(center: o, radius: reach * 0.72);
    final rays = Path();
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = (i + 0.25) * 2 * math.pi / n, b = a + math.pi / n;
      rays
        ..moveTo(o.dx, o.dy)
        ..lineTo(o.dx + math.cos(a) * reach, o.dy + math.sin(a) * reach)
        ..lineTo(o.dx + math.cos(b) * reach, o.dy + math.sin(b) * reach)
        ..close();
    }
    canvas.drawPath(rays, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.26), color.withValues(alpha: 0)]).createShader(light));
    canvas.drawRect(r, Paint()..shader = RadialGradient(colors: [color.withValues(alpha: 0.42), color.withValues(alpha: 0.12), color.withValues(alpha: 0)], stops: const [0, 0.45, 1]).createShader(light));
  }

  @override
  bool shouldRepaint(_DealLight old) => old.color != color || old.base != base;
}

/// Titles, covers or special borders: bought, claimed free (level and rank), or mythic (bought, with a level and a rank).
class _ProfileSection extends ConsumerWidget {
  const _ProfileSection({required this.kind, required this.title, required this.blurb});
  final StoreItemKind kind;
  final String title, blurb;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final items = switch (kind) { StoreItemKind.title => StoreCatalog.titles, StoreItemKind.cover => StoreCatalog.covers, _ => StoreCatalog.borders };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionTitle(title, padding: const EdgeInsets.fromLTRB(4, 4, 4, 0)),
      ShelfIntro(blurb, owned: items.where((i) => owned.contains(i.id)).length, of: items.length),
      ShelfGrid(children: [for (final i in items) LiveItemCard(withDeal(ref, i), key: ValueKey('store-item-${i.id}'))]),
    ]);
  }
}
