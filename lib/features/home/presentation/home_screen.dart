import '../../companion/presentation/home_spotter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/entrance.dart';
import '../../../core/ui/surfaces.dart' show SLabel;
import '../../../core/ui/tilt.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/domain/engine_rank.dart';
import '../../cardio/presentation/engine_orb.dart';
import '../../coach/domain/suggestion_engine.dart';
import '../../coach/presentation/deload_card.dart';
import '../../gamification/domain/streaks.dart';
import '../../gamification/presentation/level_frame.dart';
import '../../ranks/presentation/progress_screen.dart' show enterBodyweight;
import '../../ranks/presentation/rank_badge.dart';
import '../../ranks/presentation/rank_hero_card.dart';
import '../../readiness/presentation/readiness_card.dart';
import '../../recovery/presentation/recovery_card.dart';
import '../../store/data/reward_providers.dart';
import '../../store/data/store_providers.dart' show egoPenaltyProvider;
import '../../../core/domain/training.dart';
import '../../gamification/domain/xp.dart';
import '../../store/domain/credit_rules.dart';
import '../../store/domain/ego_penalty.dart';
import '../../store/domain/rewards.dart';
import '../../store/presentation/reward_widgets.dart';
import '../../store/presentation/spotter_sheet.dart';
import '../../store/presentation/store_widgets.dart' show AwayIncomeNotice, CreditsChip, DailyTasksCard, ShieldUsedNotice;
import '../../workout/presentation/workout_actions.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bodyweight = ref.watch(latestBodyWeightProvider);
    final now = ref.watch(clockProvider)();
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 64,
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(DateFormat('EEEE').format(now).toUpperCase(), style: AppType.label.copyWith(color: AppColors.textSecondary)),
          Text(DateFormat('d MMMM').format(now), style: AppType.titleL),
        ]),
        actions: [
          const CreditsChip(),
          const SizedBox(width: 4),
          IconButton(
            tooltip: 'Settings',
            iconSize: 26,
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => context.push(Routes.settings),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.read(healthSyncProvider.notifier).sync(),
        child: ListView(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 28 + MediaQuery.paddingOf(context).bottom),
          // The cards arrive one after the other (once: coming back to the tab does not replay it).
          children: [
            Entrance(index: 0, child: HomeSpotter(key: const ValueKey('home-spotter'), onTap: () => showSpotterSheet(context))),
            const Entrance(index: 0, child: _HeroCard()),
            const ShieldUsedNotice(),
            const AwayIncomeNotice(),
            const SizedBox(height: 12),
            const Entrance(index: 1, child: ReadinessCard()),
            const SizedBox(height: 12),
            const Entrance(index: 2, child: RecoveryCard()),
            const Entrance(index: 2, child: DeloadCard()),
            if (bodyweight.hasValue && bodyweight.value == null) ...[
              const SizedBox(height: 12),
              GameCard(
                accent: AppColors.warning,
                onTap: () => enterBodyweight(context, ref),
                child: Row(children: [
                  Icon(Icons.monitor_weight_outlined, color: AppColors.warning),
                  SizedBox(width: 12),
                  Expanded(child: Text('No bodyweight in Apple Health. Tap to enter it so your lifts can be ranked.')),
                ]),
              ),
            ],
            const SizedBox(height: 16),
            const Entrance(index: 3, child: _EngineCard()),
            const SizedBox(height: 12),
            const Entrance(index: 3, child: _PrimaryAction()),
            const Entrance(index: 4, child: _EgoFlags()),
            const Entrance(index: 5, child: DailyTasksCard()),
            const Entrance(index: 5, child: _Quests()),
            const Entrance(index: 6, child: _Streak()),
          ],
        ),
      ),
    );
  }
}

class _HeroCard extends ConsumerWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ranks = ref.watch(ranksProvider);
    final level = ref.watch(levelProvider);
    final overall = ranks.value?.overall;
    final color = overall == null ? AppColors.unranked : tierColors[overall.tier.index];
    if (ranks.isLoading && !ranks.hasValue) return const Skeleton(height: 190, radius: Radii.card);
    return RankHeroFrame(
      tierColor: overall == null ? null : color,
      onTap: () => context.go(Routes.progress),
      child: Column(
        children: [
          Row(
            children: [
              // Press and hold the badge to pick it up and turn it in the light; tap the rank to see the whole ladder.
              GestureDetector(
                key: const ValueKey('home-rank-ladder'),
                onTap: () => context.push(Routes.ladder),
                child: Tilt(child: RankBadge(score: overall, size: BadgeSize.medium, width: 92)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => context.push(Routes.ladder),
                  child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('OVERALL RANK', style: AppType.label.copyWith(color: AppColors.textSecondary)),
                    const SizedBox(height: 2),
                    Text(
                      overall?.label ?? 'Unranked',
                      style: AppType.displayL.copyWith(fontSize: 28, color: overall == null ? AppColors.textSecondary : AppColors.ink(color)),
                    ),
                    const SizedBox(height: 10),
                    if (overall != null)
                      RrBar(progress: overall.divisionProgress, color: color, tier: overall.tier, rr: overall.rr)
                    else
                      Text('Log a ranked lift to place on the ladder.', style: TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    Row(children: [
                      Text('See the ladder', style: AppType.caption.copyWith(color: AppColors.textSecondary, fontWeight: FontWeight.w700)),
                      Icon(Icons.chevron_right_rounded, size: 16, color: AppColors.textSecondary),
                    ]),
                  ],
                ),
                ),
              ),
            ],
          ),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider()),
          Row(
            children: [
              LevelFrame(
                level: level.level,
                size: 72,
                childSize: 50,
                child: LevelBadge(level: level.level, size: 50),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Level ${level.level}', style: AppType.title),
                  Text(
                    '${level.xpIntoLevel} / ${level.xpForNext} XP to level ${level.level + 1}',
                    style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular),
                  ),
                ]),
              ),
              CountUpText(level.totalXp, suffix: ' XP', duration: const Duration(milliseconds: 700),
                  style: AppType.bodyS.copyWith(fontFamily: AppType.display, color: AppColors.xp, fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}

/// One primary button: Resume, or Start the next routine.
class _PrimaryAction extends ConsumerWidget {
  const _PrimaryAction();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeSessionProvider).value;
    if (active != null) {
      return BigButton(
        label: 'Resume ${active.session.name}',
        icon: Icons.play_arrow_rounded,
        onPressed: () => context.push(Routes.workout),
      );
    }
    final routines = ref.watch(routinesProvider).value ?? const [];
    final history = ref.watch(historyProvider).value;
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final lastRoutineId = history?.sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId;
    final next = nextRoutine(routines, lastRoutineId);
    if (next == null) {
      return BigButton(label: 'Create your first routine', icon: Icons.add_rounded, onPressed: () => context.go(Routes.train));
    }
    // The next workout as a card of its own: what it is, what is in it, and the one mint button of the screen.
    return GameCard(
      accent: AppColors.primary,
      glow: true,
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SLabel('Next workout', color: AppColors.primary),
                const SizedBox(height: 2),
                Text(next.routine.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.titleL),
              ]),
            ),
            TextButton(onPressed: () => context.go(Routes.train), child: const Text('Other')),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            ExerciseThumbStrip(exercises: [for (final e in next.exercises) ?catalog[e.exerciseId]], size: 38, max: 4),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                next.exercises.map((e) => e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId).join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppType.bodyS.copyWith(fontSize: 13, color: AppColors.textSecondary),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          BigButton(
            label: 'Start ${next.routine.name}',
            icon: Icons.play_arrow_rounded,
            onPressed: next.exercises.isEmpty ? null : () => startWorkout(context, ref, routine: next),
          ),
        ],
      ),
    );
  }
}

class _EgoFlags extends ConsumerWidget {
  const _EgoFlags();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final freezes = ref.watch(activeFreezesProvider);
    final penalty = ref.watch(egoPenaltyProvider).value ?? const EgoPenaltyState();
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Ego flags'),
        // Always there, so everyone knows the rules before they cost anything.
        Padding(
          key: const ValueKey('ego-penalty-card'),
          padding: const EdgeInsets.only(bottom: 8),
          child: GuardrailBanner(
            tone: penalty.points > 0 ? GuardrailTone.egoFlag : GuardrailTone.info,
            title: penalty.points > 0
                ? 'Ego lifting penalty: ${penalty.points}/${EgoPenaltyRules.maxPoints} · ${penalty.tier.label}'
                : 'Ego lifting penalty: 0/${EgoPenaltyRules.maxPoints} · tap to see how it works',
            details: _penaltyDetails(penalty),
          ),
        ),
        for (final f in freezes.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: GuardrailBanner(
              tone: GuardrailTone.egoFlag,
              title: '${catalog[f.exerciseId]?.name ?? f.exerciseId}: frozen ${_daysLeft(f.until, now)}, '
                  'suggestions 5% below ${formatKg(f.baseWeight)} kg',
              details: f.reason,
            ),
          ),
      ],
    );
  }

  static String _penaltyDetails(EgoPenaltyState p) {
    final tier = p.tier;
    final clear = EgoPenaltyRules.cleanWorkoutsBelow(p.points, PenaltyTier.xpCut);
    final next = PenaltyTier.values.where((t) => t.index > tier.index).firstOrNull;
    final toNext = next == null ? 0 : next.fromPoints - p.points;
    return [
      if (tier == PenaltyTier.none) 'No penalty. Keep it that way.' else 'Now: ${tier.effects.join(' · ')}.',
      if (next != null) '$toNext more ego set${toNext == 1 ? '' : 's'}: ${next.label.toLowerCase()}.',
      if (clear > 0) 'About $clear clean workout${clear == 1 ? '' : 's'} to clear it.',
      '',
      'How it works',
      'Ego set: heavier than suggested and more than ${LoggedSet.egoRepSlack} rep below your range (target 10: 9 is fine, 8 is ego). '
          'Each one adds ${EgoPenaltyRules.perEgoSet} point, and points add up.',
      for (final t in PenaltyTier.values.skip(1)) '${t.fromPoints}+ points: ${t.label.toLowerCase()}.',
      'Each clean workout (${CreditRules.minWorkingSets}+ sets, no ego set) takes ${EgoPenaltyRules.cleanWorkoutRelief} point off, '
          '${EgoPenaltyRules.cleanWorkoutRelief + EgoPenaltyRules.cleanOverrideRelief} with a clean override.',
      'Clean override: heavier than suggested and still in your range. A real gain: +${XpRules.perCleanOverride} XP a set.',
    ].join('\n');
  }

  static String _daysLeft(DateTime until, DateTime now) {
    final d = (until.difference(now).inHours / 24).ceil();
    return d <= 1 ? '1 more day' : '$d more days';
  }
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
        if (error != null)
          Text('$error')
        else if (quests == null)
          const Skeleton(height: 170, radius: Radii.card)
        else
          GameCard(
            padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
            child: Column(
              children: [
                for (final q in quests)
                  Padding(
                    key: ValueKey('quest-${q.q.quest.row.id}'),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: (q.q.done ? AppColors.primary : AppColors.accent).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(q.q.done ? Icons.check_rounded : Icons.flag_rounded, color: q.q.done ? AppColors.primary : AppColors.accent, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Flexible(
                                  child: Text(
                                    q.q.quest.def.title,
                                    style: AppType.bodyS.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: q.claimed ? AppColors.textSecondary : AppColors.textPrimary,
                                      decoration: q.claimed ? TextDecoration.lineThrough : null,
                                    ),
                                  ),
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
                          lockedLabel: 'CLAIM',
                          onClaim: () => runClaim(context, () => ref.read(rewardActionsProvider).claimQuest(q), title: 'Challenge complete'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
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
      child: Text(d.name.toUpperCase(), style: AppType.label.copyWith(fontSize: 9, fontWeight: FontWeight.w900, color: color)),
    );
  }
}

/// Setting: the day (yyyy-MM-dd) of the last workout of the streak whose loss was already announced.
const _lostSeenKey = 'streak_lost_seen';

class _Streak extends ConsumerStatefulWidget {
  const _Streak();

  @override
  ConsumerState<_Streak> createState() => _StreakState();
}

class _StreakState extends ConsumerState<_Streak> {
  /// Day 4 and later: opening the app after the streak was lost says so once.
  Future<void> _announceLoss(DayStreak s) async {
    final last = s.lastWorkoutDay;
    if (!s.lost || last == null || !mounted) return;
    final db = ref.read(databaseProvider);
    final key = dayKey(last);
    if (await db.getSetting(_lostSeenKey) == key) return;
    if (!mounted) return;
    await db.putSetting(_lostSeenKey, key);
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text(DayStreak.lostMessage), duration: Duration(seconds: 4)));
  }

  @override
  Widget build(BuildContext context) {
    final days = ref.watch(dayStreakProvider);
    if (days != null && days.lost) WidgetsBinding.instance.addPostFrameCallback((_) => _announceLoss(days));
    final history = ref.watch(historyProvider).value;
    final now = ref.watch(clockProvider)();
    if (days == null || history == null) {
      return const Padding(padding: EdgeInsets.only(top: 22), child: Skeleton(height: 120, radius: Radii.card));
    }
    final monday = weekStart(now);
    final trained = {for (final s in history.inWeek(now)) dateOnly(s.startedAt)};
    final marks = ref.watch(streakMarksProvider);
    final today = dateOnly(now);
    DayDotState stateFor(DateTime d) {
      if (trained.contains(d) || marks[d] == StreakDayMark.workout) return DayDotState.trained;
      if (marks[d] == StreakDayMark.rest) return DayDotState.rest;
      if (d.isAfter(today)) return DayDotState.future;
      if (d == today) return DayDotState.today;
      return DayDotState.empty;
    }

    final (text, color) = switch (days.safety) {
      StreakSafety.trainedToday => ('Safe: trained today', AppColors.green),
      StreakSafety.safe => ('Safe: trained yesterday, no rest days used', AppColors.green),
      StreakSafety.oneRestDay => ('1 rest day used', AppColors.warning),
      StreakSafety.lastChance => ('Last chance: train today or the streak resets', AppColors.danger),
      StreakSafety.none => ('Your next workout starts a new streak', AppColors.textSecondary),
      StreakSafety.lost => (DayStreak.lostMessage, AppColors.danger),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionLabel('Streak'),
        GameCard(
          key: const ValueKey('streak-card'),
          onTap: () => context.go(Routes.profile),
          accent: days.days > 0 ? color : null,
          child: Column(
            children: [
              Row(
                children: [
                  Icon(Icons.local_fire_department_rounded, color: AppColors.warning, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${days.days}-day streak', key: const ValueKey('day-streak'), style: AppType.title),
                      Text(
                        days.days > 0 && !days.earnedToday
                            ? 'Longest ${days.longestDays} days · today counts when you finish a workout'
                            : 'Longest ${days.longestDays} days',
                        style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
                      ),
                    ]),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              DayDots(states: [for (var i = 0; i < 7; i++) stateFor(addDays(monday, i))]),
              const SizedBox(height: 10),
              Row(children: [
                Icon(
                  days.safety == StreakSafety.lastChance ? Icons.warning_amber_rounded : Icons.shield_outlined,
                  size: 18,
                  color: color,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(text, key: const ValueKey('streak-safety'), style: AppType.bodyS.copyWith(color: color, fontWeight: FontWeight.w700)),
                ),
              ]),
            ],
          ),
        ),
      ],
    );
  }
}


/// The Engine rank on Home, where the cardio card used to be. Nothing without a VO2 max (no rank, nothing to show).
class _EngineCard extends ConsumerWidget {
  const _EngineCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Offstage (another tab is showing): subscribe to nothing.
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final pct = ref.watch(cardioSnapshotProvider).value?.vo2Percentile;
    if (pct == null) return const SizedBox.shrink();
    final rank = engineRankFromPercentile(pct);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GameCard(
        key: const ValueKey('home-engine'),
        onTap: () => context.go(Routes.cardio),
        child: Row(children: [
          EngineOrbPlaceholder(rank: rank, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Engine', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Text(rank.name, key: const ValueKey('home-engine-name'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded),
        ]),
      ),
    );
  }
}
