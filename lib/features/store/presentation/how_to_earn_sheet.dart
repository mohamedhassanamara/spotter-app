import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../data/store_providers.dart';
import '../domain/credit_rules.dart';
import '../domain/rewards.dart';
import '../domain/store_catalog.dart';
import 'store_widgets.dart';

Future<void> showHowToEarn(BuildContext context) => showAppSheet<void>(context: context, builder: (_) => const HowToEarnSheet());

/// "How to earn": every rule with its credits, the daily cap, what never pays, and the weekly target (a setting).
class HowToEarnSheet extends ConsumerWidget {
  const HowToEarnSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final target = ref.watch(weeklyTargetProvider).value ?? CreditRules.defaultWeeklyTargetWorkouts;
    String scaled(int base) => '$base–${(base * CreditRules.tierScale(8)).round()}';
    final rows = <(IconData, String, String, String)>[
      (Icons.fitness_center_rounded, 'Finish a workout', 'At least ${CreditRules.minWorkingSets} working sets', '${CreditRules.workout}'),
      (Icons.task_alt_rounded, 'Daily tasks', 'Three a day, done in a workout; claim each on Home (plus 25–60 XP)', '2–5'),
      (Icons.directions_run_rounded, 'Cardio from Health', '${CreditRules.cardioMinMinutes} min or more', '${CreditRules.cardio}'),
      (Icons.event_available_rounded, 'Weekly target', '$target workouts, Monday to Sunday', '${CreditRules.weeklyTarget}'),
      (Icons.emoji_events_rounded, 'Personal record', 'Up to ${CreditRules.maxPrsPaid} per workout', '${CreditRules.pr}'),
      (Icons.trending_up_rounded, 'Lift ranks up', 'New division / new tier', '${scaled(CreditRules.exerciseDivision)} / ${scaled(CreditRules.exerciseTier)}'),
      (Icons.accessibility_new_rounded, 'Muscle ranks up', 'New division / new tier', '${scaled(CreditRules.muscleDivision)} / ${scaled(CreditRules.muscleTier)}'),
      (Icons.military_tech_rounded, 'Overall rank up', 'New division / new tier', '${scaled(CreditRules.overallDivision)} / ${scaled(CreditRules.overallTier)}'),
      (Icons.local_fire_department_rounded, 'Streak milestones', CreditRules.streakMilestones.keys.map((d) => '$d').join(' · '), '${CreditRules.streakMilestones.values.first}–${CreditRules.streakMilestones.values.last}'),
      (Icons.flag_rounded, 'Weekly challenge', 'Claim on Home: easy / medium / hard (plus ${QuestDifficulty.easy.xp}–${QuestDifficulty.hard.xp} XP)',
          '${QuestDifficulty.easy.credits}–${QuestDifficulty.hard.credits}'),
      (Icons.workspace_premium_rounded, 'Achievement', 'Claim on Profile: more for harder ones, any time after unlocking', '15–200'),
      (Icons.replay_rounded, 'Comeback', 'First workout after ${CreditRules.comebackDays}+ days off', '${CreditRules.comeback}'),
      (Icons.military_tech_rounded, 'Level rewards', 'Every 5 levels: credits, XP boosts, shields, titles (claim on Profile)', 'up to 500'),
      (Icons.inventory_2_rounded, 'Season chests', 'Four a season, by days trained; open when the season ends', '50–300'),
      (Icons.date_range_rounded, 'Target streak', 'Weekly target hit 2+ weeks in a row: ${CreditRules.targetRunPerWeek} per week in the run (up to ${CreditRules.targetRunMaxWeeks})',
          '${CreditRules.targetRunPerWeek * 2}–${CreditRules.targetRunPerWeek * CreditRules.targetRunMaxWeeks}'),
      (Icons.calendar_month_rounded, 'Monthly goal', '${CreditRules.monthlyWorkouts} workouts in a calendar month', '${CreditRules.monthly}'),
      (Icons.favorite_rounded, 'Cardio week', '${CreditRules.cardioWeekMinutes} minutes of cardio in a week', '${CreditRules.cardioWeek}'),
      (Icons.savings_rounded, 'Tycoon Spotter', 'While it\'s equipped: ${MascotPerks.tycoonPerHour} per hour away, ${MascotPerks.tycoonPerDay} a day at most', 'up to ${MascotPerks.tycoonPerDay}'),
    ];
    return AppSheet(
      title: 'How to earn',
      subtitle: 'Credits pay for showing up and for real progress. Higher tiers pay more.',
      children: [
        ListCard(children: [
          for (final r in rows)
            ListRow(
              icon: r.$1,
              iconColor: t.mint,
              title: Text(r.$2),
              subtitle: Text(r.$3),
              maxSubtitleLines: 2,
              chevron: false,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                const CoinIcon(size: 14),
                const SizedBox(width: 4),
                Text(r.$4, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, fontFeatures: AppType.tabular)),
              ]),
            ),
        ]),
        const SizedBox(height: 14),
        SCard(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Weekly target', style: AppType.title),
                const SizedBox(height: 2),
                Text('Workouts per week for the weekly reward', style: AppType.caption.copyWith(color: t.textSecondary)),
              ]),
            ),
            SIconButton(
              icon: Icons.remove_rounded,
              label: 'Fewer',
              filled: false,
              onPressed: target <= 1 ? null : () => ref.read(storeRepositoryProvider).setWeeklyTarget(target - 1),
            ),
            SizedBox(width: 28, child: Text('$target', key: const ValueKey('weekly-target'), textAlign: TextAlign.center, style: AppType.number)),
            SIconButton(
              icon: Icons.add_rounded,
              label: 'More',
              filled: false,
              onPressed: target >= 7 ? null : () => ref.read(storeRepositoryProvider).setWeeklyTarget(target + 1),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        _Note(
          icon: Icons.speed_rounded,
          text: 'Daily cap: ${CreditRules.dailyCap} credits a day from the everyday rules. New tiers, achievements and streak milestones are never capped.',
        ),
        const _Note(
          icon: Icons.block_rounded,
          text: 'Never paid: sets, minutes or kilos (more junk volume earns nothing), following suggestions, or ego sets. A workout with an ego flag still earns its finish reward, nothing more.',
        ),
        const _Note(
          icon: Icons.history_rounded,
          text: 'A workout logged afterwards earns the finish reward only. Deleting a workout takes its credits back (shown in your wallet).',
        ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: context.tokens.textSecondary),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppType.bodyS.copyWith(color: context.tokens.textSecondary))),
        ]),
      );
}
