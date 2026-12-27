import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../core/widgets/game_ui.dart' show SkeletonList;
import '../../../router.dart';
import '../../gamification/domain/achievement_tracks.dart';
import '../../gamification/presentation/achievement_badge.dart';
import '../../store/data/reward_providers.dart';
import '../../store/domain/rewards.dart';
import '../../store/presentation/reward_widgets.dart';
import '../../store/presentation/store_widgets.dart' show CreditAmount;

/// Credits waiting on a track's steps.
int _due(AchievementTrack t, Map<String, AchievementClaim> claims) => t.steps.fold(0, (a, s) => a + (claims[s.def.key]?.due ?? 0));

/// The track closest to its next stage (one that has begun moving).
AchievementTrack? _closest(List<AchievementTrack> tracks) {
  AchievementTrack? best;
  for (final t in tracks) {
    if (t.next != null && t.next!.progress > (best?.next!.progress ?? 0)) best = t;
  }
  return best;
}

/// Profile's card: the badges worn (or the furthest ones), the stage nearest to being reached, and what waits to be claimed.
class AchievementsCard extends ConsumerWidget {
  const AchievementsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = ref.watch(achievementTracksProvider);
    return StableSlot(id: 'achievements-card', estimate: 236, child: tracks == null ? null : _card(context, ref, tracks));
  }

  Widget _card(BuildContext context, WidgetRef ref, List<AchievementTrack> tracks) {
    final t = context.tokens;
    final claims = ref.watch(achievementClaimsProvider);
    final due = tracks.fold(0, (a, x) => a + _due(x, claims));
    final worn = ref.watch(equippedTracksProvider);
    final best = [...tracks]..sort((a, b) => (b.stage / b.stages).compareTo(a.stage / a.stages));
    final shown = [...worn, for (final x in best) if (!worn.any((w) => w.id == x.id)) x].take(3);
    final near = _closest(tracks);
    return SCard(
      key: const ValueKey('achievements-card'),
      onTap: () => context.push(Routes.achievements),
      semanticLabel: 'Achievements',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text('Achievements', style: AppType.title)),
          if (due > 0) ...[CreditAmount(due), const SizedBox(width: 4), Text('to claim', style: AppType.bodyS.copyWith(color: t.mint, fontWeight: FontWeight.w700))],
          Icon(Icons.chevron_right_rounded, color: t.textSecondary),
        ]),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [for (final x in shown) Expanded(child: NamedBadge(track: x, size: 84))]),
        if (near != null) ...[
          const SizedBox(height: 14),
          Text('Closest: ${near.next!.def.description}', maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(color: t.textSecondary)),
          const SizedBox(height: 8),
          SProgressBar(value: near.next!.progress),
        ],
      ]),
    );
  }
}

/// Every achievement once, each levelling up through its stages. A tap shows its stages, what they pay, and puts it on My Card.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final tracks = ref.watch(achievementTracksProvider);
    final claims = ref.watch(achievementClaimsProvider);
    if (tracks == null) return Scaffold(appBar: AppBar(title: const Text('Achievements')), body: const SkeletonList());
    final reached = tracks.fold(0, (a, x) => a + x.stage), all = tracks.fold(0, (a, x) => a + x.stages);
    final due = tracks.fold(0, (a, x) => a + _due(x, claims));
    final worn = {for (final x in ref.watch(equippedTracksProvider)) x.id};
    return Scaffold(
      key: const ValueKey('achievements-screen'),
      appBar: AppBar(title: const Text('Achievements')),
      body: CustomScrollView(slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(t.screenMargin, 4, t.screenMargin, 16),
          sliver: SliverToBoxAdapter(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                RollingText('$reached', textKey: const ValueKey('achievements-count'), style: AppType.displayL),
                const SizedBox(width: 8),
                Text('of $all stages reached', style: AppType.bodyS.copyWith(color: t.textSecondary)),
              ]),
              const SizedBox(height: 10),
              SProgressBar(value: all == 0 ? 0 : reached / all, height: 8),
              // All that waits in one tap; each stage still gets its own line in the wallet.
              Reveal(
                child: due == 0
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: SButton(
                          key: const ValueKey('achievements-claim-all'),
                          label: 'Claim ${NumberFormat.decimalPattern().format(due)} credits',
                          icon: Icons.redeem_rounded,
                          onPressed: () => runClaim(context, () => ref.read(rewardActionsProvider).claimAllAchievements(), title: 'Achievements claimed'),
                        ),
                      ),
              ),
            ]),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(t.screenMargin, 0, t.screenMargin, 32 + MediaQuery.paddingOf(context).bottom),
          sliver: SliverGrid.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, mainAxisExtent: 178),
            itemCount: tracks.length,
            itemBuilder: (context, i) => _TrackTile(track: tracks[i], due: _due(tracks[i], claims), worn: worn.contains(tracks[i].id)),
          ),
        ),
      ]),
    );
  }
}

class _TrackTile extends StatelessWidget {
  const _TrackTile({required this.track, required this.due, required this.worn});
  final AchievementTrack track;
  final int due;
  final bool worn;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return SCard(
      key: ValueKey('achievement-${track.id}'),
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      onTap: () => showAppSheet<void>(context: context, builder: (_) => _TrackSheet(id: track.id)),
      semanticLabel: '${track.name}, stage ${track.stage} of ${track.stages}${due > 0 ? ', $due credits to claim' : ''}',
      child: Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          AchievementBadge(track: track, size: 82),
          Positioned(
            right: -10,
            top: -6,
            child: PopBadge(
              child: due == 0
                  ? null
                  : Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: AppColors.credit, borderRadius: BorderRadius.circular(10)),
                      child: Text('+$due', style: AppType.label.copyWith(fontSize: 10, letterSpacing: 0, fontWeight: FontWeight.w900, color: AppColors.onPrimary)),
                    ),
            ),
          ),
          if (worn) Positioned(left: -10, top: -4, child: Icon(Icons.push_pin_rounded, size: 16, color: t.mint)),
        ]),
        const Spacer(),
        Text(track.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(fontSize: 13, fontWeight: FontWeight.w700, color: track.started ? t.text : t.textSecondary)),
        const SizedBox(height: 2),
        Text(track.complete ? 'Complete' : 'Stage ${track.stage} of ${track.stages}', style: AppType.caption.copyWith(color: track.complete ? t.mint : t.textSecondary)),
        const SizedBox(height: 8),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: SProgressBar(value: track.next?.progress ?? 1, height: 4)),
      ]),
    );
  }
}

class _TrackSheet extends ConsumerWidget {
  const _TrackSheet({required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final track = ref.watch(achievementTracksProvider)?.where((x) => x.id == id).firstOrNull;
    if (track == null) return const SizedBox.shrink();
    final claims = ref.watch(achievementClaimsProvider);
    final worn = ref.watch(equippedTracksProvider);
    final on = worn.any((x) => x.id == id), full = worn.length >= maxEquippedBadges;
    return AppSheet(
      children: [
        Center(child: AchievementBadge(track: track, size: 168)),
        const SizedBox(height: 10),
        Text(track.name, textAlign: TextAlign.center, style: AppType.titleL),
        const SizedBox(height: 2),
        Text(
          track.complete ? 'Every stage reached' : track.started ? 'Stage ${track.stage} of ${track.stages} · ${track.current!.def.title}' : 'Not earned yet',
          textAlign: TextAlign.center,
          style: AppType.bodyS.copyWith(color: t.textSecondary),
        ),
        const SizedBox(height: 16),
        for (final (i, s) in track.steps.indexed) _StepRow(track: track, index: i, step: s, claim: claims[s.def.key]),
        const SizedBox(height: 14),
        if (track.started)
          SButton(
            key: const ValueKey('achievement-equip'),
            label: on ? 'Take off My Card' : full ? 'My Card has three badges: change them' : 'Put on My Card',
            icon: on ? Icons.remove_circle_outline_rounded : Icons.push_pin_rounded,
            variant: on || full ? SButtonVariant.secondary : SButtonVariant.primary,
            onPressed: () {
              if (full && !on) {
                Navigator.of(context).pop();
                context.push(Routes.myCard);
              } else {
                ref.read(rewardActionsProvider).toggleBadge(id);
              }
            },
          ),
      ],
    );
  }
}

/// One stage: what it asks, when it was reached or how far it is, and its credits.
class _StepRow extends ConsumerWidget {
  const _StepRow({required this.track, required this.index, required this.step, required this.claim});
  final AchievementTrack track;
  final int index;
  final TrackStep step;
  final AchievementClaim? claim;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final at = step.unlockedAt;
    final isNext = index == track.stage;
    final due = claim?.due ?? 0;
    return Padding(
      key: ValueKey('achievement-step-${step.def.key}'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        AchievementBadge(track: track, stage: at == null ? 0 : index + 1, size: 44, pips: false),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(step.def.title, style: AppType.body.copyWith(fontWeight: FontWeight.w700, color: at != null || isNext ? t.text : t.textSecondary)),
            Text(step.def.description, style: AppType.caption.copyWith(color: t.textSecondary)),
            if (at != null)
              Text('Reached ${DateFormat('d MMM yyyy').format(at)}', style: AppType.caption.copyWith(color: t.mint, fontWeight: FontWeight.w600))
            else if (isNext)
              Padding(padding: const EdgeInsets.only(top: 6), child: SProgressBar(value: step.progress, height: 5)),
          ]),
        ),
        const SizedBox(width: 12),
        if (due > 0)
          ClaimButton(
            key: ValueKey('achievement-claim-${step.def.key}'),
            claimable: true,
            claimed: false,
            onClaim: () => runClaim(context, () => ref.read(rewardActionsProvider).claimAchievement(step.def, claim!), title: step.def.title),
          )
        else if (at != null)
          Icon(Icons.check_circle_rounded, size: 20, color: t.mint)
        else
          CreditAmount(achievementCredits(step.def)),
      ]),
    );
  }
}
