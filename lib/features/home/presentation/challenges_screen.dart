import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../store/data/reward_providers.dart';
import '../../store/domain/rewards.dart';
import '../../store/presentation/reward_widgets.dart';
import '../../store/presentation/store_widgets.dart' show CreditsChip, DailyTasksCard;

/// Today's tasks and the week's challenges: a page of their own, one tap from Today.
class ChallengesScreen extends StatelessWidget {
  const ChallengesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Challenges'), actions: const [CreditsChip(), SizedBox(width: 16)]),
        body: ListView(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 28 + MediaQuery.paddingOf(context).bottom),
          children: const [DailyTasksCard(), _Quests()],
        ),
      );
}

class _Quests extends ConsumerWidget {
  const _Quests();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quests = ref.watch(questClaimsProvider);
    final error = ref.watch(questsProvider).error;
    final now = ref.watch(clockProvider)();
    final daysLeft = 7 - now.weekday + 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel('Weekly challenges',
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.timer_outlined, size: 16, color: AppColors.textSecondary),
              const SizedBox(width: 4),
              Text(daysLeft == 1 ? 'Last day' : '$daysLeft days', style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
            ])),
        StableSlot(
          id: 'home-quests',
          estimate: 268,
          child: error != null ? Text('$error') : (quests == null ? null : _card(context, ref, quests)),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, WidgetRef ref, List<QuestClaimState> quests) => GameCard(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: SmoothColumn(
              children: [
                for (final q in quests)
                  Padding(
                    key: ValueKey('quest-${q.q.quest.row.id}'),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        DoneTile(done: q.q.done, icon: Icons.flag_rounded, color: AppColors.accent, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Flexible(
                                  child: ClaimTitle(q.q.quest.def.title, claimed: q.claimed),
                                ),
                              ]),
                              const SizedBox(height: 6),
                              RrBar(
                                progress: q.q.progress / q.q.quest.def.target,
                                color: q.q.done ? AppColors.primary : AppColors.accent,
                                height: 7,
                                trailing: '${q.q.progress.clamp(0, q.q.quest.def.target)}/${q.q.quest.def.target}',
                              ),
                              const SizedBox(height: 6),
                              Row(children: [
                                _DifficultyTag(q.difficulty),
                                const SizedBox(width: 8),
                                Flexible(child: RewardChips(q.reward, dim: q.claimed, size: 12)),
                              ]),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        ClaimButton(
                          key: ValueKey('quest-claim-${q.q.quest.row.id}'),
                          claimable: q.claimable,
                          claimed: q.claimed,
                          lockedLabel: 'Claim',
                          onClaim: () => runClaim(context, () => ref.read(rewardActionsProvider).claimQuest(q), title: 'Challenge complete'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
}

class _DifficultyTag extends StatelessWidget {
  const _DifficultyTag(this.d);
  final QuestDifficulty d;

  @override
  Widget build(BuildContext context) {
    final color = switch (d) { QuestDifficulty.easy => AppColors.green, QuestDifficulty.medium => AppColors.warning, QuestDifficulty.hard => AppColors.danger };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(5)),
      child: Text(d.name, style: AppType.label.copyWith(fontSize: 12, fontWeight: FontWeight.w900, color: color)),
    );
  }
}

