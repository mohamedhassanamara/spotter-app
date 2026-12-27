import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/widgets/common.dart';
import '../../../core/db/database.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../data/claims_repository.dart';
import '../data/reward_providers.dart';
import '../data/store_providers.dart';
import '../domain/boosts_shields.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'cosmetic_art.dart';
import 'profile_cosmetics.dart';
import 'reward_widgets.dart';
import 'store_widgets.dart';

// ───────────────────────────── Level rewards ─────────────────────────────

/// Profile's level card: the level, XP to the next, and a CLAIM button for the checkpoints reached (or "Nothing to claim");
/// the ? opens every checkpoint.
class LevelRewardsCard extends ConsumerWidget {
  const LevelRewardsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final level = ref.watch(levelProvider);
    final cps = ref.watch(levelCheckpointsProvider);
    final ready = cps.where((c) => c.claimable).length;
    final next = cps.where((c) => !c.reached).firstOrNull;
    return SCard(
      key: const ValueKey('level-rewards-card'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.diamond_outlined, color: AppColors.xp),
          const SizedBox(width: 8),
          Text('Level rewards', style: AppType.title),
          const Spacer(),
          IconButton(
            key: const ValueKey('level-rewards-info'),
            tooltip: 'All level rewards',
            icon: Icon(Icons.help_outline_rounded, color: t.textSecondary),
            onPressed: () => showLevelRewards(context),
          ),
        ]),
        Text(
          next == null ? 'Level ${level.level}' : 'Next reward at level ${next.level}: ${next.reward.describe((id) => StoreCatalog.nameOf(id, ThemeRegistry.all))}',
          style: AppType.bodyS.copyWith(color: t.textSecondary),
        ),
        // The button is there when there is something to claim.
        Reveal(
          child: ready == 0
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: SButton(
                    key: const ValueKey('level-claim'),
                    label: 'Claim $ready reward${ready == 1 ? '' : 's'}',
                    icon: Icons.redeem_rounded,
                    onPressed: () => runClaim(context, () => ref.read(rewardActionsProvider).claimAllLevels(), title: 'Level rewards'),
                  ),
                ),
        ),
      ]),
    );
  }
}

Future<void> showLevelRewards(BuildContext context) => showAppSheet<void>(context: context, builder: (_) => const _LevelRewardsSheet());

class _LevelRewardsSheet extends ConsumerWidget {
  const _LevelRewardsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cps = ref.watch(levelCheckpointsProvider);
    final level = ref.watch(levelProvider).level;
    final firstOpen = cps.indexWhere((c) => !c.claimed);
    return AppSheet(
      title: 'Level rewards',
      subtitle: 'A reward every $levelStep levels to $levelTrackEnd: credits, XP boosts, streak shields and titles. After $levelTrackEnd, a big one every $levelStep levels. Items go to your inventory.',
      children: [
        SizedBox(
          height: 156,
          child: ListView.separated(
            key: const ValueKey('level-rewards-track'),
            scrollDirection: Axis.horizontal,
            controller: ScrollController(initialScrollOffset: (firstOpen < 0 ? cps.length - 4 : firstOpen).clamp(0, 999) * 116.0),
            itemCount: cps.length + (cps.last.level <= levelTrackEnd ? 1 : 0),
            separatorBuilder: (_, _) => const SizedBox(width: 12),
            itemBuilder: (_, i) => i < cps.length ? _CheckpointTile(cp: cps[i], current: level) : const _RepeatTile(),
          ),
        ),
        const SizedBox(height: 16),
        Consumer(builder: (context, ref, _) {
          final ready = ref.watch(levelCheckpointsProvider).where((c) => c.claimable).length;
          return SButton(
            key: const ValueKey('level-sheet-claim'),
            label: ready == 0 ? 'Got it' : 'Claim $ready',
            onPressed: ready == 0
                ? () => Navigator.of(context).pop()
                : () => runClaim(context, () => ref.read(rewardActionsProvider).claimAllLevels(), title: 'Level rewards'),
          );
        }),
      ],
    );
  }
}

class _CheckpointTile extends ConsumerWidget {
  const _CheckpointTile({required this.cp, required this.current});
  final LevelCheckpoint cp;
  final int current;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final r = cp.reward;
    final color = cp.claimable ? t.mint : (cp.reached ? t.textSecondary : AppColors.outline);
    return SizedBox(
      width: 104,
      child: Column(children: [
        Pressable(
          key: ValueKey('checkpoint-${cp.level}'),
          onTap: cp.claimable ? () => runClaim(context, () => ref.read(rewardActionsProvider).claimLevel(cp.level), title: 'Level ${cp.level}') : null,
          child: AnimatedContainer(
            duration: motion(context, Motion.medium),
            height: 112,
            decoration: BoxDecoration(
              color: t.raised,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: color, width: cp.claimable ? 2 : 1),
              boxShadow: cp.claimable ? [BoxShadow(color: t.mint.withValues(alpha: 0.35), blurRadius: 12)] : null,
            ),
            child: Stack(children: [
              Center(
                child: Opacity(
                  opacity: cp.reached ? 1 : 0.55,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (r.unlocks.isNotEmpty)
                      Icon(Icons.workspace_premium_rounded, color: AppColors.warning, size: 30)
                    else if (r.items.isNotEmpty && r.credits == 0)
                      ConsumableBadge(r.items.first, size: 30)
                    else
                      const CoinIcon(size: 30),
                    const SizedBox(height: 6),
                    Text(
                      r.credits > 0 ? '${r.credits}' : (Consumable.byId(r.items.first)?.label.split(' · ').first ?? ''),
                      style: AppType.title.copyWith(fontSize: 15),
                    ),
                    if (r.credits > 0 && (r.items.isNotEmpty || r.unlocks.isNotEmpty))
                      Text('+${r.items.length + r.unlocks.length} more', style: AppType.caption.copyWith(color: t.textSecondary)),
                  ]),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Swap(
                  id: (cp.claimed, cp.reached),
                  sized: false,
                  child: cp.claimed
                      ? Icon(Icons.check_rounded, color: t.mint, size: 20)
                      : cp.reached
                          ? const SizedBox.square(dimension: 20)
                          : Icon(Icons.lock_outline_rounded, color: t.textTertiary, size: 16),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 8),
        Text('Lv. ${cp.level}', style: AppType.title.copyWith(fontSize: 15, color: cp.level <= current ? t.text : t.textSecondary)),
      ]),
    );
  }
}

/// The end of the track: what every checkpoint after level 100 gives.
class _RepeatTile extends StatelessWidget {
  const _RepeatTile();

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final legendary = rarityColor(Rarity.legendary);
    return SizedBox(
      width: 104,
      child: Column(children: [
        Container(
          key: const ValueKey('checkpoint-repeat'),
          height: 112,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [legendary.withValues(alpha: 0.22), t.raised],
            ),
            border: Border.all(color: legendary.withValues(alpha: 0.6)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const CoinIcon(size: 30),
            const SizedBox(height: 6),
            Text('${levelRepeatReward.credits}', style: AppType.title.copyWith(fontSize: 15)),
            Text('+ ×3 XP, shield', maxLines: 1, style: AppType.caption.copyWith(fontSize: 11, color: t.textSecondary)),
          ]),
        ),
        const SizedBox(height: 8),
        Text('Every 5 after', style: AppType.caption.copyWith(color: t.textSecondary)),
      ]),
    );
  }
}

// ───────────────────────────── Inventory ─────────────────────────────

/// Everything won and owned: items to use (by rarity, like a game's bag), then titles, covers, borders, themes and Spotters to wear.
class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  int _tab = 0;
  static const _tabs = ['Items', 'Titles', 'Covers', 'Borders', 'Looks'];

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Scaffold(
      key: const ValueKey('inventory-screen'),
      appBar: AppBar(title: const Text('Inventory')),
      body: Column(children: [
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: t.screenMargin, vertical: 8),
            children: [
              for (var i = 0; i < _tabs.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: ValueKey('inventory-tab-${_tabs[i]}'),
                    label: Text(_tabs[i]),
                    selected: _tab == i,
                    onSelected: (_) => setState(() => _tab = i),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Swap(id: _tab, fill: true, child: switch (_tab) {
            0 => const _ItemsTab(),
            1 => const _OwnedTab(kind: _OwnedKind.titles),
            2 => const _OwnedTab(kind: _OwnedKind.covers),
            3 => const _OwnedTab(kind: _OwnedKind.borders),
            _ => const _OwnedTab(kind: _OwnedKind.looks),
          }),
        ),
      ]),
    );
  }
}

class _ItemsTab extends ConsumerWidget {
  const _ItemsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(inventoryProvider);
    if (!loaded.hasValue && !loaded.hasError) return const SkeletonList();
    final held = loaded.value ?? const <InventoryItem>[];
    final counts = <String, int>{};
    for (final i in held) {
      counts[i.itemId] = (counts[i.itemId] ?? 0) + 1;
    }
    final boost = ref.watch(activeBoostProvider);
    // The last one of a kind is used up: the shelf cross-fades to what is left.
    return Swap(id: (counts.keys.toList()..sort()).join(','), fill: true, child: _shelf(context, ref, counts, boost));
  }

  Widget _shelf(BuildContext context, WidgetRef ref, Map<String, int> counts, BoostState? boost) {
    final t = context.tokens;
    if (counts.isEmpty) {
      return const EmptyState(icon: Icons.inventory_2_outlined, title: 'Nothing here yet', message: 'Level rewards and season chests put XP boosts and streak shields in your inventory.');
    }
    final byRarity = <Rarity, List<Consumable>>{};
    for (final id in counts.keys) {
      final c = Consumable.byId(id);
      if (c != null) (byRarity[c.rarity] ??= []).add(c);
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 32),
      children: [
        Reveal(
          child: boost == null ? null : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Pill('A ×${boost.multiplier} boost is running · ${boost.remainingLabel(ref.watch(clockProvider)())}', icon: Icons.bolt_rounded, color: AppColors.xp),
          )),
        for (final r in Rarity.values.reversed)
          if (byRarity[r] != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
              child: Text(r.label, style: AppType.titleL.copyWith(color: rarityColor(r))),
            ),
            Divider(color: AppColors.outline, height: 1),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 12, children: [
              for (final c in byRarity[r]!) _InventoryTile(c: c, count: counts[c.id]!),
            ]),
          ],
      ],
    );
  }
}

class _InventoryTile extends ConsumerWidget {
  const _InventoryTile({required this.c, required this.count});
  final Consumable c;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final color = rarityColor(c.rarity);
    return Pressable(
      key: ValueKey('inventory-${c.id}'),
      onTap: () => _useSheet(context, ref),
      child: Container(
        width: 104,
        height: 116,
        decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withValues(alpha: 0.6))),
        child: Stack(children: [
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(c.isBoost ? Icons.bolt_rounded : Icons.shield_rounded, size: c.isBoost ? 38 : 44, color: color),
              const SizedBox(height: 4),
              Text(c.isBoost ? '×${c.multiplier! % 1 == 0 ? c.multiplier!.toInt() : c.multiplier}' : 'Shield',
                  style: AppType.title.copyWith(fontSize: 15, color: color)),
              if (c.isBoost)
                Text('${c.workouts} workout${c.workouts == 1 ? '' : 's'}', style: AppType.caption.copyWith(color: t.textSecondary)),
            ]),
          ),
          Positioned(right: 10, top: 6, child: RollingText('$count', style: AppType.titleL.copyWith(fontSize: 20))),
        ]),
      ),
    );
  }

  Future<void> _useSheet(BuildContext context, WidgetRef ref) => showAppSheet<void>(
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
}

enum _OwnedKind { titles, covers, borders, looks }

class _OwnedTab extends ConsumerWidget {
  const _OwnedTab({required this.kind});
  final _OwnedKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final owned = ref.watch(ownedItemsProvider).value ?? const <String>{};
    final look = ref.watch(profileLookProvider).value ?? const ProfileLook();
    final cosmetics = ref.watch(equippedCosmeticsProvider).value ?? const {};
    final actions = ref.read(storeActionsProvider);
    final items = <StoreItem>[
      for (final id in owned)
        if (StoreCatalog.byId(id, ThemeRegistry.all) case final i?)
          if (switch (kind) {
            _OwnedKind.titles => i.kind == StoreItemKind.title,
            _OwnedKind.covers => i.kind == StoreItemKind.cover,
            _OwnedKind.borders => i.kind == StoreItemKind.border,
            _OwnedKind.looks => i.kind == StoreItemKind.theme || i.kind == StoreItemKind.mascot,
          })
            i,
    ]..sort((a, b) => b.tierRarity.index.compareTo(a.tierRarity.index));
    if (items.isEmpty) {
      return const EmptyState(icon: Icons.style_outlined, title: 'None yet', message: 'Get them in the store, free at high levels and ranks, or from level rewards and season chests.');
    }
    bool equipped(StoreItem i) => switch (i.kind) {
          StoreItemKind.title => look.title == i.id,
          StoreItemKind.cover => look.cover == i.id,
          StoreItemKind.border => look.border == i.id,
          StoreItemKind.theme => ActiveTheme.equipped.id == i.themeId,
          _ => cosmetics[CosmeticSlot.skin] == i.id,
        };
    return ListView(
      padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 32),
      children: [
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SCard(
              key: ValueKey('owned-${i.id}'),
              accent: equipped(i) ? t.mint : rarityColor(i.tierRarity),
              padding: const EdgeInsets.all(12),
              onTap: () async {
                Haptics.select();
                final on = equipped(i);
                switch (i.kind) {
                  case StoreItemKind.title || StoreItemKind.cover || StoreItemKind.border:
                    await actions.equipProfile(i.kind, on ? null : i.id);
                  case StoreItemKind.theme:
                    if (!on) await actions.equipTheme(i.themeId!);
                  default:
                    await actions.wear(CosmeticSlot.skin, on ? null : i.id);
                }
              },
              child: Row(children: [
                SizedBox(
                  width: 110,
                  height: 64,
                  child: Center(
                    child: switch (i.kind) {
                      StoreItemKind.title => FittedBox(child: TitleText(i.id)),
                      StoreItemKind.cover => ClipRRect(borderRadius: BorderRadius.circular(10), child: SizedBox(width: 110, height: 62, child: CoverArt(id: i.id))),
                      StoreItemKind.border => ProfileAvatar(size: 62, borderId: i.id, photoPath: look.photo, name: look.name),
                      StoreItemKind.theme => ThemeSwatch(pack: ThemeRegistry.byId(i.themeId), height: 60),
                      _ => SkinPreview(item: i, size: 62),
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(i.name, style: AppType.title),
                    const SizedBox(height: 4),
                    RarityTag(i.tierRarity),
                  ]),
                ),
                Swap(id: equipped(i), alignment: Alignment.centerRight, child: equipped(i) ? Pill('Equipped', icon: Icons.check_rounded, color: t.mint) : Text('Equip', style: AppType.bodyS.copyWith(color: t.mint, fontWeight: FontWeight.w800))),
              ]),
            ),
          ),
      ],
    );
  }
}
