import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart' show GuardrailBanner, GuardrailTone;
import '../../../core/widgets/game_ui.dart' show DayDotState, DayDots;
import '../../../router.dart';
import '../../cardio/data/cardio_plan_repository.dart';
import '../../cardio/data/cardio_schedule_providers.dart';
import '../../cardio/domain/session_text.dart';
import '../../coach/domain/suggestion_engine.dart';
import '../../gamification/domain/streaks.dart';
import '../../ranks/presentation/progress_screen.dart' show enterBodyweight;
import '../../ranks/presentation/rank_hero_card.dart';
import '../../readiness/presentation/readiness_card.dart';
import '../../recovery/presentation/recovery_card.dart';
import '../../workout/presentation/workout_actions.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bodyweight = ref.watch(latestBodyWeightProvider);
    final now = ref.watch(clockProvider)();
    final t = context.tokens;
    final mq = MediaQuery.of(context);
    var i = 0;
    Widget item(Widget w) => Entrance(index: i++, child: w);
    return Scaffold(
      // The header stays put (Settings is always one tap away); the cards scroll under it.
      body: Column(children: [
        Padding(padding: EdgeInsets.fromLTRB(t.screenMargin, mq.padding.top + 12, t.screenMargin, 8), child: _Header(now: now)),
        Expanded(
          child: RefreshIndicator(
            color: t.mint,
            backgroundColor: t.raised,
            onRefresh: () => ref.read(healthSyncProvider.notifier).sync(),
            child: ListView(
              padding: EdgeInsets.fromLTRB(t.screenMargin, 8, t.screenMargin, mq.padding.bottom + 24),
              children: [
                item(const _RankHero()),
                SizedBox(height: t.gap),
                item(const _WorkoutCard()),
                SizedBox(height: t.gap),
                item(const IntrinsicHeight(
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Expanded(child: ReadinessStatCard()),
                    SizedBox(width: 12),
                    Expanded(child: _StreakCard()),
                  ]),
                )),
                SizedBox(height: t.gap),
                item(const ListCard(children: [_CardioRow(), RecoveryRow()])),
                if (bodyweight.hasValue && bodyweight.value == null) ...[
                  SizedBox(height: t.gap),
                  item(ListCard(children: [
                    ListRow(
                      icon: Icons.monitor_weight_outlined,
                      iconColor: AppColors.warning,
                      title: const Text('No bodyweight in Apple Health'),
                      subtitle: const Text('Tap to enter it so your lifts can be ranked.'),
                      onTap: () => enterBodyweight(context, ref),
                    ),
                  ])),
                ],
                const _EgoFlags(),
                SizedBox(height: t.gap),
                item(const _Quests()),
              ],
            ),
          ),
        ),
      ]),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.now});
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Today', style: AppType.largeTitle),
          Text(DateFormat('EEEE d MMMM').format(now), style: AppType.body.copyWith(color: t.textSecondary)),
        ]),
      ),
      SIconButton(icon: Icons.settings_outlined, label: 'Settings', size: 44, onPressed: () => context.push(Routes.settings)),
    ]);
  }
}

class _RankHero extends ConsumerWidget {
  const _RankHero();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ranks = ref.watch(ranksProvider);
    final level = ref.watch(levelProvider);
    if (ranks.isLoading && !ranks.hasValue) return const SkeletonCard(height: 190);
    return RankHeroCard(
      overall: ranks.value?.overall,
      level: level.level,
      levelProgress: level.progress,
      xpInto: level.xpIntoLevel,
      xpForNext: level.xpForNext,
      onTap: () => context.go(Routes.progress),
    );
  }
}

/// The next workout with one primary button: Resume, or Start the next routine.
class _WorkoutCard extends ConsumerWidget {
  const _WorkoutCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final active = ref.watch(activeSessionProvider).value;
    Widget card({required String label, required String title, String? sub, required Widget button, Widget? trailing}) => SCard(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [Expanded(child: SLabel(label)), ?trailing]),
            const SizedBox(height: 4),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.titleL.copyWith(fontSize: 26)),
            if (sub != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.body.copyWith(color: t.textSecondary))),
            const SizedBox(height: 16),
            button,
          ]),
        );
    if (active != null) {
      return card(
        label: 'In progress',
        title: active.session.name,
        button: SButton(
          key: const ValueKey('home-primary-action'),
          label: 'Resume workout',
          trailingIcon: Icons.play_circle_fill_rounded,
          onPressed: () => context.push(Routes.workout),
        ),
      );
    }
    final routines = ref.watch(routinesProvider).value ?? const [];
    final history = ref.watch(historyProvider).value;
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final lastRoutineId = history?.sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId;
    final next = nextRoutine(routines, lastRoutineId);
    if (next == null) {
      return card(
        label: 'Next workout',
        title: 'No routine yet',
        sub: 'Build one in Train.',
        button: SButton(key: const ValueKey('home-primary-action'), label: 'Create your first routine', icon: Icons.add_rounded, onPressed: () => context.go(Routes.train)),
      );
    }
    final sets = next.exercises.fold<int>(0, (a, e) => a + e.targetSets);
    final seconds = next.exercises.fold<int>(0, (a, e) => a + e.targetSets * (45 + e.restSeconds));
    final minutes = (seconds / 60 / 5).round() * 5;
    final names = next.exercises.map((e) => e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId).join(' · ');
    return card(
      label: 'Next workout',
      title: next.routine.name,
      sub: '${next.exercises.length} exercises · $sets sets${minutes > 0 ? ' · ~$minutes min' : ''}',
      trailing: Pressable(
        onTap: () => context.go(Routes.train),
        semanticLabel: 'Choose another workout',
        child: SizedBox(height: 44, child: Center(child: Text('Other', style: AppType.bodyS.copyWith(color: t.mint, fontWeight: FontWeight.w600)))),
      ),
      button: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SButton(
          key: const ValueKey('home-primary-action'),
          label: 'Start workout',
          trailingIcon: Icons.play_circle_fill_rounded,
          onPressed: next.exercises.isEmpty ? null : () => startWorkout(context, ref, routine: next),
        ),
        if (names.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(names, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: t.textSecondary))),
      ]),
    );
  }
}

class _EgoFlags extends ConsumerWidget {
  const _EgoFlags();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final freezes = ref.watch(activeFreezesProvider);
    if (freezes.isEmpty) return const SizedBox.shrink();
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final now = ref.watch(clockProvider)();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(padding: EdgeInsets.fromLTRB(4, 16, 4, 8), child: SLabel('Ego flags')),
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

  static String _daysLeft(DateTime until, DateTime now) {
    final d = (until.difference(now).inHours / 24).ceil();
    return d <= 1 ? '1 more day' : '$d more days';
  }
}

class _Quests extends ConsumerWidget {
  const _Quests();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final quests = ref.watch(questsProvider);
    return quests.when(
      loading: () => const SkeletonCard(height: 170),
      error: (e, _) => Text('$e'),
      data: (list) => SCard(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text('Weekly challenges', style: AppType.titleL.copyWith(fontSize: 20))),
            Text('+40 XP each', style: AppType.caption.copyWith(color: AppColors.xp, fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 6),
          for (final (i, q) in list.indexed) ...[
            if (i > 0) Divider(color: t.hairline),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(children: [
                Expanded(
                  flex: 5,
                  child: Text(q.quest.def.title,
                      maxLines: 2, style: AppType.body.copyWith(color: q.done ? t.textSecondary : t.text)),
                ),
                const SizedBox(width: 12),
                Expanded(flex: 3, child: SProgressBar(value: q.progress / q.quest.def.target, semanticLabel: q.quest.def.title)),
                const SizedBox(width: 12),
                q.done
                    ? Icon(Icons.check_circle_rounded, color: t.mint, size: 22)
                    : Text('${q.progress.clamp(0, q.quest.def.target)}/${q.quest.def.target}',
                        softWrap: false, style: AppType.body.copyWith(fontWeight: FontWeight.w600, fontFeatures: AppType.tabular)),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

/// Setting: the day (yyyy-MM-dd) of the last workout of the streak whose loss was already announced.
const _lostSeenKey = 'streak_lost_seen';

class _StreakCard extends ConsumerStatefulWidget {
  const _StreakCard();

  @override
  ConsumerState<_StreakCard> createState() => _StreakCardState();
}

class _StreakCardState extends ConsumerState<_StreakCard> {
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
    showAppSnack(context, DayStreak.lostMessage);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final days = ref.watch(dayStreakProvider);
    if (days != null && days.lost) WidgetsBinding.instance.addPostFrameCallback((_) => _announceLoss(days));
    final history = ref.watch(historyProvider).value;
    final now = ref.watch(clockProvider)();
    if (days == null || history == null) return const SkeletonCard(height: 132);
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
    return StatCard(
      key: const ValueKey('streak-card'),
      value: CountUpText(days.days, key: const ValueKey('day-streak')),
      label: 'day streak',
      chipIcon: Icons.local_fire_department_rounded,
      chipColor: t.streak,
      onTap: () => context.go(Routes.profile),
      detail: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          days.days > 0 && !days.earnedToday
              ? 'Longest ${days.longestDays} days · today counts when you finish a workout'
              : 'Longest ${days.longestDays} days',
          maxLines: 3,
        ),
        const SizedBox(height: 4),
        Text(text, key: const ValueKey('streak-safety'), maxLines: 3, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
      ]),
      footer: DayDots(states: [for (var i = 0; i < 7; i++) stateFor(addDays(monday, i))]),
    );
  }
}

/// Cardio on Home: today's session with a one-line why, and the lifting prediction; or the setup prompt.
class _CardioRow extends ConsumerWidget {
  const _CardioRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Offstage (another tab is showing): subscribe to nothing. A paused subscription on this deep provider chain would be
    // resumed in the middle of a build and Riverpod could not refresh it there.
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final spec = ref.watch(cardioPlanSpecProvider);
    if (!spec.hasValue) return const SizedBox.shrink();
    final plan = ref.watch(cardioPlanProvider);
    final view = ref.watch(todayViewProvider);
    final s = view.session;
    final lift = view.lift;
    String title, sub;
    if (plan == null) {
      title = 'Build your cardio plan';
      sub = 'A few questions, then an adaptive plan built on heart-rate zones.';
    } else if (view.alreadyDone) {
      title = 'Cardio done today';
      sub = 'Nice work.';
    } else if (s != null) {
      title = 'Today: ${sessionTitle(s)}';
      sub = s.shortWhy;
    } else if (view.isLegDay) {
      title = 'Rest day: ${lift?.routineName ?? 'Legs'} is likely today';
      sub = 'Leg days are cardio rest days.';
    } else {
      title = 'No cardio today';
      sub = lift == null ? 'Tap to see your week.' : 'Likely lifting: ${lift.routineName}.';
    }
    return ListRow(
      key: const ValueKey('home-cardio'),
      icon: view.alreadyDone ? Icons.check_circle_rounded : Icons.directions_run_rounded,
      iconColor: view.alreadyDone ? AppColors.primary : null,
      title: Text(title, key: const ValueKey('home-cardio-title'), maxLines: 2, overflow: TextOverflow.ellipsis),
      subtitle: Text(sub),
      maxSubtitleLines: 2,
      onTap: () => context.go(Routes.cardio),
    );
  }
}
