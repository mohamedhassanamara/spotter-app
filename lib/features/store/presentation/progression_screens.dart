import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/ui/ui.dart';
import '../data/reward_providers.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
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
