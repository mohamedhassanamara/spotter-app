import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../companion/application/companion_controller.dart' show currentCompanionSettingsProvider;
import '../../companion/rig/mascot_pose.dart';
import '../../companion/rig/mascot_view.dart';
import '../data/claims_repository.dart';
import '../data/reward_providers.dart';
import '../data/store_providers.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'cosmetic_art.dart';
import 'item_cards.dart';
import 'profile_cosmetics.dart';
import 'purchase_flow.dart';
import 'reward_widgets.dart';
import 'store_screen.dart' show StoreShelf;

enum InventoryShelf { boosts, spotters, gear, themes, icons, titles, covers, borders }

/// Everything won and owned: your Spotter as it is dressed, then what there is to use and to wear, one category at a time.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  InventoryShelf? _shelf;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final held = ref.watch(inventoryProvider), have = ref.watch(ownedItemsProvider);
    final ready = (held.hasValue || held.hasError) && (have.hasValue || have.hasError);
    final counts = <Consumable, int>{};
    for (final i in held.value ?? const <InventoryItem>[]) {
      final c = Consumable.byId(i.itemId);
      if (c != null) counts[c] = (counts[c] ?? 0) + 1;
    }
    final owned = have.value ?? const <String>{};
    final items = <InventoryShelf, List<StoreItem>>{for (final s in InventoryShelf.values) s: []};
    for (final id in {...owned, for (final i in [...StoreCatalog.themes(ThemeRegistry.all), ...StoreCatalog.appIcons]) if (isOwned(i, owned)) i.id}) {
      final i = StoreCatalog.byId(id, ThemeRegistry.all);
      final s = switch (i?.kind) {
        StoreItemKind.mascot => InventoryShelf.spotters,
        StoreItemKind.cosmetic => InventoryShelf.gear,
        StoreItemKind.theme => InventoryShelf.themes,
        StoreItemKind.title => InventoryShelf.titles,
        StoreItemKind.cover => InventoryShelf.covers,
        StoreItemKind.border => InventoryShelf.borders,
        StoreItemKind.icon => InventoryShelf.icons,
        _ => null,
      };
      if (s != null) items[s]!.add(i!);
    }
    for (final l in items.values) {
      l.sort((a, b) => b.tierRarity.index.compareTo(a.tierRarity.index));
    }
    int n(InventoryShelf s) => s == InventoryShelf.boosts ? counts.values.fold(0, (a, b) => a + b) : items[s]!.length;
    // Opens where there is something; from then on only a tap changes it.
    if (ready) _shelf ??= InventoryShelf.values.firstWhere((s) => n(s) > 0, orElse: () => InventoryShelf.boosts);
    final shelf = _shelf;
    Shelf<InventoryShelf> tab(InventoryShelf s, String label, Widget art, Color color) => (id: s, label: label, art: art, color: color, count: n(s));
    return Scaffold(
      key: const ValueKey('inventory-screen'),
      appBar: AppBar(title: const Text('Inventory')),
      body: shelf == null
          ? const SkeletonList()
          : CustomScrollView(slivers: [
              SliverPadding(padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 6), sliver: const SliverToBoxAdapter(child: _Loadout())),
              SliverToBoxAdapter(
                child: ShelfBar<InventoryShelf>(
                  keyPrefix: 'inventory-tab',
                  picked: shelf,
                  onPick: (s) => setState(() => _shelf = s),
                  shelves: [
                    tab(InventoryShelf.boosts, 'Boosts', ShelfArt.boosts, AppColors.xp),
                    tab(InventoryShelf.spotters, 'Spotters', ShelfArt.spotters, AppColors.credit),
                    if (StoreFlags.spotterCosmetics) tab(InventoryShelf.gear, 'Gear', ShelfArt.gear, AppColors.hold),
                    tab(InventoryShelf.themes, 'Themes', ShelfArt.themes, AppColors.primary),
                    tab(InventoryShelf.icons, 'App icon', ShelfArt.icons, AppColors.credit),
                    tab(InventoryShelf.titles, 'Titles', ShelfArt.titles, AppColors.credit),
                    tab(InventoryShelf.covers, 'Covers', ShelfArt.covers, AppColors.streak),
                    tab(InventoryShelf.borders, 'Borders', ShelfArt.borders, AppColors.hold),
                  ],
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(t.screenMargin, 6, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
                sliver: SliverToBoxAdapter(
                  child: Swap(id: (shelf, n(shelf) == 0), child: shelf == InventoryShelf.boosts ? _BoostShelf(counts) : _WearShelf(shelf, items[shelf]!)),
                ),
              ),
            ]),
    );
  }
}

/// Your Spotter with everything it has on, before your cover, and what the outfit gives.
class _Loadout extends ConsumerWidget {
  const _Loadout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final concept = ref.watch(currentCompanionSettingsProvider).character;
    final worn = ref.watch(equippedCosmeticsProvider).value ?? const {};
    final look = ref.watch(profileLookProvider).value ?? const ProfileLook();
    final skin = StoreCatalog.mascots.where((m) => m.id == worn[CosmeticSlot.skin]).firstOrNull;
    final pieces = [for (final e in worn.entries) if (e.key != CosmeticSlot.skin) e.value];
    final gear = GearBonus.total(pieces);
    final light = skin == null ? t.mint : stageColor(skin);
    Widget line(IconData icon, String title, String text) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 14, color: AppColors.credit)),
            const SizedBox(width: 6),
            Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '$title  ', style: const TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: text)]), style: AppType.caption.copyWith(color: t.text))),
          ]),
        );
    return SCard(
      key: const ValueKey('inventory-loadout'),
      padding: EdgeInsets.zero,
      accent: light,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(t.cardRadius - 1),
        child: Stack(children: [
          if (look.cover != null) ...[
            Positioned.fill(child: CoverArt(id: look.cover!)),
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: LinearGradient(colors: [t.card.withValues(alpha: 0.15), t.card.withValues(alpha: 0.88), t.card.withValues(alpha: 0.94)], stops: const [0, 0.45, 1])),
              ),
            ),
          ],
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(
                width: 146,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 164),
                  child: look.cover == null
                      ? Stage(color: light, floor: true, child: Center(child: MascotView(concept: concept, state: MascotState.hyped, size: 136, outfit: outfitOf(worn))))
                      : Center(child: MascotView(concept: concept, state: MascotState.hyped, size: 136, outfit: outfitOf(worn))),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 14, 14, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    SLabel('Your Spotter'),
                    const SizedBox(height: 2),
                    RollingText(skin?.name ?? concept.label, style: AppType.title.copyWith(fontSize: 19)),
                    if (look.title != null) Padding(padding: const EdgeInsets.only(top: 1), child: TitleText(look.title!, size: 14)),
                    const SizedBox(height: 4),
                    if (skin?.perk case final p?) line(Icons.auto_awesome_rounded, p.label, p.blurb),
                    line(Icons.fitness_center_rounded, 'Gear', gear.isEmpty ? 'No bonus on yet' : '${gear.label} a workout'),
                  ]),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Nothing in a category yet: where it comes from, and the way there.
class _Nothing extends StatelessWidget {
  const _Nothing({required this.title, required this.message, required this.shelf});
  final String title, message;
  final StoreShelf shelf;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 36, 16, 24),
      child: Column(children: [
        Text(title, textAlign: TextAlign.center, style: AppType.titleL.copyWith(fontSize: 20)),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: t.textSecondary)),
        const SizedBox(height: 18),
        _ToStore(shelf, label: 'See them in the store'),
      ]),
    );
  }
}

class _ToStore extends StatelessWidget {
  const _ToStore(this.shelf, {required this.label});
  final StoreShelf shelf;
  final String label;

  @override
  Widget build(BuildContext context) => SButton(key: const ValueKey('inventory-to-store'), label: label, icon: Icons.storefront_rounded, variant: SButtonVariant.secondary, onPressed: () => context.push(Routes.storeAt(shelf.name)));
}

/// Boosts and shields to use, the rarest first.
class _BoostShelf extends ConsumerWidget {
  const _BoostShelf(this.counts);
  final Map<Consumable, int> counts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boost = ref.watch(activeBoostProvider), held = ref.watch(heldShieldsProvider);
    final now = ref.watch(clockProvider)();
    final items = counts.keys.toList()..sort((a, b) => b.rarity.index != a.rarity.index ? b.rarity.index.compareTo(a.rarity.index) : a.index.compareTo(b.index));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Reveal(
        child: boost == null && held == 0
            ? null
            : Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  if (boost != null) Pill('×${boost.multiplier % 1 == 0 ? boost.multiplier.toInt() : boost.multiplier} XP · ${boost.remainingLabel(now)}', icon: Icons.bolt_rounded, color: AppColors.xp),
                  if (held > 0) Pill('$held of ${StoreCatalog.maxShields} shields held', icon: Icons.shield_rounded, color: AppColors.streak),
                ]),
              ),
      ),
      if (items.isEmpty)
        const _Nothing(title: 'No boosts to use', message: 'Level rewards and season chests put XP boosts and streak shields here.', shelf: StoreShelf.boosts)
      else
        ShelfGrid(children: [for (final c in items) _BoostTile(c, counts[c]!)]),
    ]);
  }
}

class _BoostTile extends ConsumerWidget {
  const _BoostTile(this.c, this.count);
  final Consumable c;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens, color = c.isBoost ? rarityColor(c.rarity) : AppColors.hold;
    return SCard(
      key: ValueKey('inventory-${c.id}'),
      onTap: () => _useSheet(context, ref, c, count),
      padding: EdgeInsets.zero,
      accent: color,
      semanticLabel: '${c.label}, $count held',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.vertical(top: Radius.circular(t.cardRadius - 1)),
          child: SizedBox(
            height: ItemStage.stageHeight,
            child: Stack(fit: StackFit.expand, children: [
              Stage(color: color, child: Center(child: ConsumableArt(color: color, boost: c.isBoost, multiplier: c.multiplier, size: 78))),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.background.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(Radii.pill)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('×', style: AppType.bodyS.copyWith(color: t.textSecondary)),
                    RollingText('$count', style: AppType.title.copyWith(fontSize: 15)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(c.isBoost ? 'XP boost' : 'Streak shield', style: AppType.title.copyWith(fontSize: 15)),
              const SizedBox(height: 2),
              Text(c.isBoost ? '${c.workouts} workout${c.workouts == 1 ? '' : 's'}' : 'Covers one missed day', style: AppType.caption.copyWith(fontSize: 12, color: t.textSecondary)),
              const Spacer(),
              const SizedBox(height: 10),
              Container(
                constraints: const BoxConstraints(minHeight: 36),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: t.mint, borderRadius: BorderRadius.circular(12)),
                child: Text(c.isBoost ? 'Use' : 'Hold', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w800, color: t.onMint)),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// What is owned of a category: a tap puts it on, another takes it off.
class _WearShelf extends StatelessWidget {
  const _WearShelf(this.shelf, this.items);
  final InventoryShelf shelf;
  final List<StoreItem> items;

  @override
  Widget build(BuildContext context) {
    final (String name, StoreShelf to, String how) = switch (shelf) {
      InventoryShelf.spotters => ('special Spotters', StoreShelf.spotters, 'Tap to switch, again for the original.'),
      InventoryShelf.gear => ('gear', StoreShelf.gear, 'One piece per spot, all worn at once. Tap to put on or take off.'),
      InventoryShelf.themes => ('themes', StoreShelf.themes, 'Tap to change the whole app.'),
      InventoryShelf.icons => ('app icons', StoreShelf.icons, 'Spotter on your Home Screen. Tap to switch.'),
      InventoryShelf.titles => ('titles', StoreShelf.profile, 'Shown under your name. Tap to put on or take off.'),
      InventoryShelf.covers => ('covers', StoreShelf.profile, 'Across the top of your Profile. Tap to put on or take off.'),
      _ => ('borders', StoreShelf.profile, 'Around your picture. Tap to put on or take off.'),
    };
    if (items.isEmpty) return _Nothing(title: 'No $name yet', message: 'Bought with credits, free at high levels and ranks, or from level rewards and season chests.', shelf: to);
    Widget card(StoreItem i) => LiveItemCard(i, key: ValueKey('owned-${i.id}'));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ShelfIntro(how),
      if (shelf == InventoryShelf.spotters || shelf == InventoryShelf.icons)
        for (final i in items) Padding(padding: const EdgeInsets.only(bottom: 12), child: card(i))
      else
        ShelfGrid(children: [for (final i in items) card(i)]),
      const SizedBox(height: 16),
      _ToStore(to, label: 'More in the store'),
    ]);
  }
}

/// What it does, and the button that uses it.
Future<void> _useSheet(BuildContext context, WidgetRef ref, Consumable c, int count) => showAppSheet<void>(
      context: context,
      builder: (ctx) => AppSheet(title: c.label, subtitle: '$count held · ${c.rarity.label}', children: [
        Text(
          c.isBoost
              ? 'Your next ${c.workouts == 1 ? 'workout earns' : '${c.workouts} workouts earn'} ×${c.multiplier} XP. XP and level only. One boost at a time.'
              : 'Joins your held shields (up to ${StoreCatalog.maxShields}): it covers one missed day that would end your streak, by itself.',
          style: AppType.body.copyWith(color: ctx.tokens.textSecondary),
        ),
        const SizedBox(height: 18),
        SButton(
          key: const ValueKey('inventory-use'),
          label: c.isBoost ? 'Start it now' : 'Hold it',
          onPressed: () async {
            try {
              await ref.read(rewardActionsProvider).use(c.id);
              Haptics.celebrate();
              if (ctx.mounted) Navigator.of(ctx).pop();
            } on ClaimRefusal catch (e) {
              if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(e.message)));
            }
          },
        ),
      ]),
    );
