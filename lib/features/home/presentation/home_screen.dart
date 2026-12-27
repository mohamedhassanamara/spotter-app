import '../../gamification/presentation/fire_streak.dart';
import '../../companion/presentation/home_spotter.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/domain/history.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/entrance.dart';
import '../../../core/ui/smooth.dart';
import '../../../core/ui/overlays.dart';
import '../../../core/ui/pressable.dart';
import '../../../core/ui/surfaces.dart' show IconChip, ListCard, ListRow, SLabel;
import '../../../core/ui/tilt.dart';
import '../../library/presentation/exercise_thumb.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../cardio/data/cardio_live.dart';
import '../../cardio/data/cardio_plan.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/domain/session_text.dart' show sessionTitle;
import '../../cardio/domain/engine_rank.dart';
import '../../cardio/presentation/engine_orb.dart';
import '../../coach/domain/suggestion_engine.dart';
import '../../coach/presentation/deload_card.dart';
import '../../gamification/domain/streaks.dart';
import '../../gamification/domain/xp.dart' show LevelInfo;
import '../../gamification/presentation/level_borders_sheet.dart';
import '../../gamification/presentation/level_frame.dart';
import '../../ranks/presentation/progress_screen.dart' show enterBodyweight;
import '../../ranks/domain/ranks.dart' show RankScore;
import '../../ranks/presentation/rank_badge.dart';
import '../../ranks/presentation/rank_hero_card.dart';
import '../../readiness/presentation/readiness_card.dart';
import '../../recovery/presentation/recovery_card.dart';
import '../../store/data/reward_providers.dart';
import '../../store/data/store_providers.dart' show egoPenaltyProvider;
import '../../store/domain/rewards.dart';
import '../../store/presentation/reward_widgets.dart';
import '../../store/presentation/ego_meter.dart';
import '../../store/presentation/spotter_sheet.dart';
import '../../store/presentation/store_widgets.dart' show AwayIncomeNotice, CreditsChip, DailyTasksCard, ShieldUsedNotice;
import '../../workout/data/routine_repository.dart' show RoutineWithExercises;
import '../../workout/presentation/workout_actions.dart';
import '../../../core/platform/platform_words.dart';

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
            Reveal(
              child: !(bodyweight.hasValue && bodyweight.value == null)
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: GameCard(
                        accent: AppColors.warning,
                        onTap: () => enterBodyweight(context, ref),
                        child: Row(children: [
                          Icon(Icons.monitor_weight_outlined, color: AppColors.warning),
                          const SizedBox(width: 12),
                          Expanded(child: Text('No bodyweight in ${PlatformWords.health}. Tap to enter it so your lifts can be ranked.')),
                        ]),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
            const Entrance(index: 1, child: ReadinessCard()),
            const SizedBox(height: 12),
            const Entrance(index: 1, child: _PrimaryAction()),
            const ShieldUsedNotice(),
            const AwayIncomeNotice(),
            const SizedBox(height: 12),
            const Entrance(index: 2, child: _EgoFlags()),
            const SizedBox(height: 4),
            const Entrance(index: 3, child: RecoveryCard()),
            const Entrance(index: 3, child: DeloadCard()),
            const SizedBox(height: 12),
            const Entrance(index: 4, child: _Streak()),
            const SizedBox(height: 12),
            const Entrance(index: 4, child: _EngineCard()),
            const Entrance(index: 5, child: DailyTasksCard()),
            // The weekly challenges close the page.
            const Entrance(index: 6, child: _Quests()),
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
    // Rank and level arrive together: neither is ever shown as "Unranked" or "Level 1" while it is still loading.
    final loading = (ranks.isLoading && !ranks.hasValue) || ref.watch(totalXpProvider.select((x) => x.isLoading && !x.hasValue));
    return StableSlot(id: 'home-hero', estimate: 226, child: loading ? null : _card(context, overall, level, color));
  }

  Widget _card(BuildContext context, RankScore? overall, LevelInfo level, Color color) {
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
                child: Tilt(child: Hero(tag: rankLadderHero, flightShuttleBuilder: rankBadgeFlight, child: RankBadge(score: overall, size: BadgeSize.medium, width: 80))),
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
                    Swap(
                      id: overall?.label ?? '',
                      child: Text(
                        overall?.label ?? 'Unranked',
                        style: AppType.displayL.copyWith(fontSize: 28, color: overall == null ? AppColors.textSecondary : AppColors.ink(color)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Swap(
                      id: overall != null,
                      child: overall != null
                          ? RrBar(progress: overall.divisionProgress, color: color, tier: overall.tier, rr: overall.rr)
                          : Text('Log a ranked lift to place on the ladder.', style: TextStyle(color: AppColors.textSecondary)),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      key: const ValueKey('home-see-ladder'),
                      padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
                      decoration: BoxDecoration(color: AppColors.textPrimary.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(Radii.pill)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text('See the ladder', style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                        const SizedBox(width: 2),
                        Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textPrimary),
                      ]),
                    ),
                  ],
                ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // The level opens its borders, as on Profile (the card around it opens Progress).
          Pressable(
            key: const ValueKey('home-level'),
            semanticLabel: 'Level ${level.level}, ${(level.progress * 100).round()}% to level ${level.level + 1}. See level borders',
            onTap: () => showLevelBordersSheet(context, level: level.level),
            child: Row(
            children: [
              LevelFrame(
                level: level.level,
                size: 54,
                childSize: 38,
                child: LevelBadge(level: level.level, size: 38),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    RollingText('Level ${level.level}', style: AppType.title.copyWith(fontSize: 16)),
                    const SizedBox(width: 8),
                    Expanded(
                      child: RollingText(
                        '${level.xpIntoLevel} / ${level.xpForNext} XP',
                        align: TextAlign.end,
                        style: AppType.bodyS.copyWith(fontSize: 13, color: AppColors.textSecondary, fontFeatures: AppType.tabular),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 6),
                  RrBar(progress: level.progress, color: AppColors.xp, trailing: '${(level.progress * 100).round()}%'),
                ]),
              ),
            ],
          ),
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
    final session = ref.watch(activeSessionProvider);
    final active = session.value;
    final planned = ref.watch(routinesProvider).value;
    final history = ref.watch(historyProvider).value;
    // Nothing is offered until it is known what to offer: a running workout, the next routine, or creating the first one.
    final ready = active != null || (session.hasValue && planned != null && history != null);
    final (id, child) = active != null ? ('resume', _resume(active.session.name)) : _next(context, ref, planned ?? const [], history);
    return StableSlot(id: 'home-action', estimate: 178, child: ready ? Swap(id: id, duration: Motion.medium, child: child) : null);
  }

  // The logger grows out of the card that was tapped.
  Widget _resume(String name) => Builder(
        builder: (context) => BigButton(
          label: 'Resume $name',
          icon: Icons.play_arrow_rounded,
          onPressed: () {
            workoutPlace.from(context);
            context.push(Routes.workout);
          },
        ),
      );

  (String, Widget) _next(BuildContext context, WidgetRef ref, List<RoutineWithExercises> routines, TrainingHistory? history) {
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final lastRoutineId = history?.sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId;
    final next = nextRoutine(routines, lastRoutineId);
    if (next == null) {
      return ('create', BigButton(label: 'Create your first routine', icon: Icons.add_rounded, onPressed: () => context.go(Routes.train)));
    }
    // The next workout as a card of its own: what it is, what is in it, and the one mint button of the screen.
    final card = GameCard(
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
            // Builder: the logger grows out of this card, whichever routine is picked.
            Builder(
              builder: (context) => TextButton(
                key: const ValueKey('home-other'),
                onPressed: () => _pickOther(context, ref, routines, next),
                child: const Text('Change'),
              ),
            ),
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
    return ('next-${next.routine.id}', card);
  }

  /// Any other routine, or an empty workout, started right from Home.
  Future<void> _pickOther(BuildContext context, WidgetRef ref, List<RoutineWithExercises> routines, RoutineWithExercises next) async {
    final picked = await showAppSheet<({RoutineWithExercises? routine})>(
      context: context,
      builder: (context) => AppSheet(title: 'What are you training?', children: [
        ListCard(children: [
          for (final r in routines)
            if (r.routine.id != next.routine.id && r.exercises.isNotEmpty)
              ListRow(
                key: ValueKey('home-pick-${r.routine.id}'),
                leading: const IconChip(icon: Icons.play_arrow_rounded, size: 34),
                title: Text(r.routine.name),
                subtitle: Text('${r.exercises.length} exercise${r.exercises.length == 1 ? '' : 's'}'),
                onTap: () => Navigator.of(context).pop((routine: r)),
              ),
          ListRow(
            key: const ValueKey('home-pick-empty'),
            leading: IconChip(icon: Icons.bolt_rounded, color: AppColors.textSecondary, size: 34),
            title: const Text('Empty workout'),
            subtitle: const Text('Add exercises as you go'),
            onTap: () => Navigator.of(context).pop((routine: null)),
          ),
        ]),
      ]),
    );
    if (picked == null || !context.mounted) return;
    await startWorkout(context, ref, routine: picked.routine);
  }
}

class _EgoFlags extends ConsumerWidget {
  const _EgoFlags();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final freezes = ref.watch(activeFreezesProvider);
    final penalty = ref.watch(egoPenaltyProvider).value;
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Always there, so everyone knows the rules before they cost anything.
        Padding(
          key: const ValueKey('ego-penalty-card'),
          padding: const EdgeInsets.only(bottom: 8),
          child: StableSlot(id: 'home-ego', estimate: 214, child: penalty == null ? null : EgoMeterCard(state: penalty)),
        ),
        SmoothColumn(children: [
          for (final f in freezes.values)
            Padding(
              key: ValueKey('freeze-${f.exerciseId}'),
              padding: const EdgeInsets.only(bottom: 8),
              child: GuardrailBanner(
                tone: GuardrailTone.egoFlag,
                title: '${catalog[f.exerciseId]?.name ?? f.exerciseId}: frozen ${_daysLeft(f.until, now)}, '
                    'suggestions 5% below ${formatKg(f.baseWeight)} kg',
                details: f.reason,
              ),
            ),
        ]),
      ],
    );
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
                          lockedLabel: 'CLAIM',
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StableSlot(id: 'home-streak', estimate: 128, child: days == null || history == null ? null : _card(context, days, history, now)),
      ],
    );
  }

  Widget _card(BuildContext context, DayStreak days, TrainingHistory history, DateTime now) {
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
      StreakSafety.trainedToday => ('Trained today, streak safe', AppColors.green),
      StreakSafety.safe => ('Safe today. Train to add a day', AppColors.green),
      StreakSafety.oneRestDay => ('1 rest day used, still safe', AppColors.warning),
      StreakSafety.lastChance => ('Train today or the streak resets', AppColors.danger),
      StreakSafety.none => ('Your next workout starts a new streak', AppColors.textSecondary),
      StreakSafety.lost => (DayStreak.lostMessage, AppColors.danger),
    };
    return GameCard(
          key: const ValueKey('streak-card'),
          onTap: () => context.go(Routes.profile),
          accent: days.days > 0 ? color : null,
          child: Column(
            children: [
              Row(
                children: [
                  StreakIcon(days: days.days, size: 36),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      RollingText('${days.days}-day streak', textKey: const ValueKey('day-streak'), style: AppType.title),
                      Swap(
                        id: days.safety,
                        child: Text(text, key: const ValueKey('streak-safety'), style: AppType.bodyS.copyWith(fontSize: 13, color: color, fontWeight: FontWeight.w600)),
                      ),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, size: 22, color: AppColors.textSecondary),
                ],
              ),
              const SizedBox(height: 12),
              DayDots(states: [for (var i = 0; i < 7; i++) stateFor(addDays(monday, i))]),
            ],
          ),
        );
  }
}


/// Cardio on Home: the Engine rank, and with a plan what today asks for. Nothing without a VO2 max and without a plan.
class _EngineCard extends ConsumerStatefulWidget {
  const _EngineCard();

  @override
  ConsumerState<_EngineCard> createState() => _EngineCardState();
}

class _EngineCardState extends ConsumerState<_EngineCard> {
  EngineRank? _rank;
  String? _today;
  bool _done = false;

  @override
  Widget build(BuildContext context) {
    // Offstage (another tab is showing): subscribe to nothing, and keep the last rank so the card is still there on the way back.
    if (TickerMode.valuesOf(context).enabled) {
      final snapshot = ref.watch(cardioSnapshotProvider);
      if (snapshot.hasValue) {
        final pct = snapshot.value?.vo2Percentile;
        _rank = pct == null ? null : engineRankFromPercentile(pct);
      }
      final live = ref.watch(cardioLiveProvider).value;
      if (live != null) {
        _today = '${live.run.title}, running now';
      } else if (ref.watch(cardioPlanSpecProvider).value == null) {
        _today = null;
      } else {
        final d = ref.watch(cardioTodayProvider);
        _done = d.session == null && d.doneToday;
        _today = d.session != null ? 'Today: ${sessionTitle(d.session!.session)}' : d.doneToday ? 'Done for today' : d.open.isNotEmpty ? 'Still open: ${sessionTitle(d.open.first.session)}' : 'No cardio today';
      }
    }
    final rank = _rank, today = _today;
    return Reveal(
      child: rank == null && today == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GameCard(
                key: const ValueKey('home-engine'),
                onTap: () => context.go(Routes.cardio),
                child: Row(children: [
                  if (rank != null) Swap(id: rank.name, sized: false, child: EngineOrbPlaceholder(rank: rank, size: 48)) else IconChip(icon: Icons.directions_run_rounded, size: 48),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(rank == null ? 'Cardio' : 'Engine', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                      if (rank != null) Swap(
                        id: rank.name,
                        child: Text(rank.name, key: const ValueKey('home-engine-name'), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                      ),
                      if (today != null)
                        Row(children: [
                          Flexible(child: Text(today, key: const ValueKey('home-cardio-today'), maxLines: 1, overflow: TextOverflow.ellipsis, style: rank == null ? AppType.title : AppType.bodyS.copyWith(color: AppColors.textSecondary))),
                          if (_done) ...[const SizedBox(width: 4), Icon(Icons.check_circle_rounded, size: 16, color: AppColors.primary)],
                        ]),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ]),
              ),
            ),
    );
  }
}
