import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/domain/history.dart';
import '../../../core/domain/units.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../coach/presentation/deload_card.dart';
import '../../companion/presentation/home_spotter.dart';
import '../../gamification/domain/streaks.dart';
import '../../gamification/presentation/fire_streak.dart';
import '../../ranks/presentation/progress_screen.dart' show enterBodyweight;
import '../../ranks/presentation/rank_badge.dart';
import '../../readiness/domain/readiness.dart';
import '../../readiness/presentation/readiness_card.dart';
import '../../recovery/domain/recovery.dart';
import '../../recovery/presentation/recovery_card.dart';
import '../../store/data/reward_providers.dart';
import '../../store/data/store_providers.dart' show egoPenaltyProvider;
import '../../store/domain/ego_penalty.dart' show PenaltyTier;
import '../../store/presentation/ego_meter.dart';
import '../../store/presentation/spotter_sheet.dart';
import '../../store/presentation/store_widgets.dart' show AwayIncomeNotice, ShieldUsedNotice;
import '../../workout/data/routine_repository.dart' show RoutineWithExercises;
import '../../workout/data/session_repository.dart' show ActiveSession;
import '../../workout/domain/set_kinds.dart';
import '../../workout/presentation/workout_actions.dart';

/// Credits, the store, the season and challenges arrive after three finished workouts: first you train, then there is something to play with.
final gameOpenProvider = Provider<bool>((ref) => (ref.watch(historyProvider).value?.sessions.length ?? 0) >= 3);

/// Today: what to do now. The workout is the screen; under it the week, your rank and your body, one line each. Anything else speaks up
/// only when it has something to say.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider)();
    final t = context.tokens;
    return Scaffold(
      body: RefreshIndicator(
        onRefresh: () => ref.read(healthSyncProvider.notifier).sync(),
        child: ListView(
          padding: EdgeInsets.fromLTRB(20, 12 + MediaQuery.paddingOf(context).top, 20, 28 + MediaQuery.paddingOf(context).bottom),
          // They arrive one after the other (once: coming back to the tab does not replay it).
          children: [
            Text(DateFormat('EEEE d MMMM').format(now), style: AppType.body.copyWith(color: t.textSecondary)),
            const SizedBox(height: 12),
            Entrance(index: 0, child: HomeSpotter(key: const ValueKey('home-spotter'), onTap: () => showSpotterSheet(context))),
            const ShieldUsedNotice(),
            const AwayIncomeNotice(),
            const SizedBox(height: 12),
            const Entrance(index: 1, child: _Workout()),
            const DeloadCard(),
            const _EgoNotice(),
            const SizedBox(height: 28),
            const Entrance(index: 2, child: _Week()),
            const Entrance(index: 3, child: _Rank()),
            const Entrance(index: 4, child: _Body()),
            const Entrance(index: 5, child: _Challenges()),
          ],
        ),
      ),
    );
  }
}

/// A line on the ground that opens something: a picture, a title, a sentence. A hairline above, no box.
class _Line extends StatelessWidget {
  const _Line({super.key, required this.leading, required this.title, this.text, this.below, this.onTap, this.titleColor});
  final Widget leading;
  final String title;
  final String? text;
  final Widget? below;
  final VoidCallback? onTap;
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: onTap,
      haptic: true,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 18),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.outline))),
        child: Row(children: [
          SizedBox(width: 64, child: Center(child: leading)),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Swap(id: title, child: Text(title, style: AppType.titleL.copyWith(color: titleColor ?? t.text))),
              if (text != null) Padding(padding: const EdgeInsets.only(top: 2), child: Swap(id: text!, child: Text(text!, style: AppType.bodyS.copyWith(height: 1.35, color: t.textSecondary)))),
              ?below,
            ]),
          ),
          if (onTap != null) Padding(padding: const EdgeInsets.only(left: 8), child: Icon(Icons.chevron_right_rounded, color: t.textTertiary)),
        ]),
      ),
    );
  }
}

/// The one thing to do: go back to the running workout, start the next one, or make the first one.
class _Workout extends ConsumerWidget {
  const _Workout();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(activeSessionProvider);
    final active = session.value;
    final planned = ref.watch(routinesProvider).value;
    final history = ref.watch(historyProvider).value;
    // Nothing is offered until it is known what to offer.
    final ready = active != null || (session.hasValue && planned != null && history != null);
    final (id, child) = active != null ? ('resume', _running(context, active)) : _next(context, ref, planned ?? const [], history);
    return StableSlot(id: 'home-action', estimate: 420, child: ready ? Swap(id: id, duration: Motion.medium, child: child) : null);
  }

  Widget _title(BuildContext context, String title, String text) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.displayXL.copyWith(height: 0.98, color: context.tokens.text)),
        const SizedBox(height: 6),
        Text(text, style: AppType.body.copyWith(color: context.tokens.textSecondary)),
      ]);

  Widget _running(BuildContext context, ActiveSession active) {
    final sets = [for (final e in active.exercises) for (final s in e.sets) if (s.isWorkingSet) s];
    final done = sets.where((s) => s.completed).length;
    return Builder(
      builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _title(context, active.session.name, sets.isEmpty ? 'Running' : '$done of ${sets.length} sets done'),
        const SizedBox(height: 20),
        LoadingBar(loaded: done, total: sets.length, height: 72),
        const SizedBox(height: 20),
        BigButton(
          key: const ValueKey('home-primary-action'),
          label: 'Back to the workout',
          onPressed: () {
            workoutPlace.from(context);
            context.push(Routes.workout);
          },
        ),
      ]),
    );
  }

  (String, Widget) _next(BuildContext context, WidgetRef ref, List<RoutineWithExercises> routines, TrainingHistory? history) {
    final t = context.tokens;
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final last = history?.sessions.reversed.where((s) => s.routineId != null).firstOrNull;
    final next = nextRoutine(routines, last?.routineId);
    final latest = history?.sessions.lastOrNull;
    final today = latest != null && dateOnly(latest.startedAt) == dateOnly(ref.watch(clockProvider)());
    if (next == null) {
      return (
        'create',
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title(context, 'No plan yet', 'Pick one of mine or build your own. Or just start, and add exercises as you go.'),
          const SizedBox(height: 20),
          BigButton(key: const ValueKey('home-primary-action'), label: 'Choose a plan', onPressed: () => context.go(Routes.train)),
          SizedBox(height: 48, child: TextButton(onPressed: () => startWorkout(context, ref), child: const Text('Just start'))),
        ]),
      );
    }
    final sets = next.exercises.fold(0, (n, e) => n + e.targetSets);
    final minutes = next.exercises.isEmpty ? 0 : (next.exercises.fold(0, (n, e) => n + e.targetSets * (40 + e.restSeconds)) / 60 + next.exercises.length).round();
    const most = 6;
    final shown = next.exercises.length > most ? most - 1 : next.exercises.length;
    return (
      'next-${next.routine.id}-$today',
      Builder(
        builder: (context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _title(
            context,
            next.routine.name,
            [if (today) 'Done for today. This one is next' else if (next.exercises.isEmpty) 'No exercises in it yet', if (!today && sets > 0) '$sets sets, about $minutes minutes'].join(),
          ),
          const SizedBox(height: 16),
          for (final e in next.exercises.take(shown))
            Pressable(
              onTap: () => context.push(Routes.exercise(e.exerciseId)),
              child: Container(
                constraints: const BoxConstraints(minHeight: 46),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.outline))),
                child: Row(children: [
                  Expanded(child: Text(e.displayName ?? catalog[e.exerciseId]?.name ?? e.exerciseId, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(color: t.text))),
                  const SizedBox(width: 12),
                  Text('${e.targetSets} × ${e.repMin == e.repMax ? e.repMin : '${e.repMin}–${e.repMax}'}', style: AppType.number.copyWith(fontSize: 20, color: t.textSecondary)),
                ]),
              ),
            ),
          if (shown < next.exercises.length)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.outline))),
              child: Text('and ${next.exercises.length - shown} more', style: AppType.body.copyWith(color: t.textSecondary)),
            ),
          const SizedBox(height: 12),
          if (today)
            SButton(key: const ValueKey('home-primary-action'), label: 'Start anyway', variant: SButtonVariant.secondary, onPressed: next.exercises.isEmpty ? null : () => startWorkout(context, ref, routine: next))
          else
            BigButton(
              key: const ValueKey('home-primary-action'),
              label: next.exercises.isEmpty ? 'Add exercises' : 'Start',
              onPressed: () => next.exercises.isEmpty ? context.push(Routes.routine(next.routine.id)) : startWorkout(context, ref, routine: next),
            ),
          SizedBox(height: 48, child: TextButton(key: const ValueKey('home-other'), onPressed: () => context.go(Routes.train), child: const Text('Another workout'))),
        ]),
      ),
    );
  }
}

/// Said only when ego is costing something: a penalty that runs, or a lift whose suggestions are held back.
class _EgoNotice extends ConsumerWidget {
  const _EgoNotice();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final freezes = ref.watch(activeFreezesProvider);
    final penalty = ref.watch(egoPenaltyProvider).value;
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final now = ref.watch(clockProvider)();
    return SmoothColumn(children: [
      if (penalty != null && penalty.tier != PenaltyTier.none)
        Padding(key: const ValueKey('ego-penalty-card'), padding: const EdgeInsets.only(top: 16), child: EgoMeterCard(state: penalty)),
      for (final f in freezes.values)
        Padding(
          key: ValueKey('freeze-${f.exerciseId}'),
          padding: const EdgeInsets.only(top: 12),
          child: GuardrailBanner(
            tone: GuardrailTone.egoFlag,
            title: '${catalog[f.exerciseId]?.name ?? f.exerciseId}: held for ${_daysLeft(f.until, now)}, 5% below ${formatKg(f.baseWeight)} $unitLabel',
            details: f.reason,
          ),
        ),
    ]);
  }

  static String _daysLeft(DateTime until, DateTime now) {
    final d = (until.difference(now).inHours / 24).ceil();
    return d <= 1 ? '1 more day' : '$d more days';
  }
}

/// Setting: the day (yyyy-MM-dd) of the last workout of the streak whose loss was already announced.
const _lostSeenKey = 'streak_lost_seen';

/// The week, day by day, and the streak it adds to.
class _Week extends ConsumerStatefulWidget {
  const _Week();

  @override
  ConsumerState<_Week> createState() => _WeekState();
}

class _WeekState extends ConsumerState<_Week> {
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
    return StableSlot(id: 'home-streak', estimate: 140, child: days == null || history == null ? null : _view(context, days, history, now));
  }

  Widget _view(BuildContext context, DayStreak days, TrainingHistory history, DateTime now) {
    final t = context.tokens;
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

    final text = switch (days.safety) {
      StreakSafety.trainedToday => 'You trained today. Two rest days are fine.',
      StreakSafety.safe => 'Rest today if you like. Two in a row are fine.',
      StreakSafety.oneRestDay => 'One rest day used, one left.',
      StreakSafety.lastChance => 'Train today or it starts over.',
      StreakSafety.none => 'Your first workout starts it.',
      StreakSafety.lost => DayStreak.lostMessage,
    };
    return Pressable(
      key: const ValueKey('streak-card'),
      onTap: () => context.go(Routes.profile),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 20),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: AppColors.outline))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            StreakIcon(days: days.days, size: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                RollingText(days.days == 1 ? '1 day' : '${days.days} days', textKey: const ValueKey('day-streak'), style: AppType.titleL.copyWith(color: t.text)),
                Swap(
                  id: days.safety,
                  child: Text(text, key: const ValueKey('streak-safety'), style: AppType.bodyS.copyWith(color: days.safety == StreakSafety.lastChance ? t.danger : t.textSecondary)),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 16),
          DayDots(states: [for (var i = 0; i < 7; i++) stateFor(addDays(monday, i))]),
        ]),
      ),
    );
  }
}

/// Your rank, one line: the emblem, the name, how far to the next.
class _Rank extends ConsumerWidget {
  const _Rank();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final ranks = ref.watch(ranksProvider);
    final weight = ref.watch(latestBodyWeightProvider);
    final overall = ranks.value?.overall;
    if (ranks.isLoading && !ranks.hasValue) return const StableSlot(id: 'home-hero', estimate: 100, child: null);
    // Nothing to compare the lifts with: that is the first thing to fix.
    if (overall == null && weight.hasValue && weight.value == null) {
      return _Line(
        key: const ValueKey('home-weigh-in'),
        leading: const RankBadge(score: null, size: BadgeSize.small, width: 56),
        title: 'Add your body weight',
        text: 'Your rank compares what you lift with what you weigh.',
        onTap: () => enterBodyweight(context, ref),
      );
    }
    final color = overall == null ? t.textSecondary : AppColors.ink(tierColors[overall.tier.index]);
    return _Line(
      key: const ValueKey('home-rank-ladder'),
      leading: Tilt(child: Hero(tag: rankLadderHero, flightShuttleBuilder: rankBadgeFlight, child: RankBadge(score: overall, size: BadgeSize.small, width: 64))),
      title: overall?.label ?? 'No rank yet',
      titleColor: overall == null ? null : color,
      text: overall == null ? 'Squat, bench, row or press: your first ranked set places you.' : null,
      below: overall == null ? null : Padding(padding: const EdgeInsets.only(top: 10), child: RrBar(progress: overall.divisionProgress, color: tierColors[overall.tier.index], tier: overall.tier, rr: overall.rr)),
      onTap: () => context.push(Routes.ladder),
    );
  }
}

/// How rested you are, from last night (when Health knows) and from your last workouts. Opens the details.
class _Body extends ConsumerWidget {
  const _Body();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = context.tokens;
    final r = ref.watch(todayReadinessProvider);
    final rec = ref.watch(recoveryProvider);
    final known = r != null && r.missing.length < 3 && r.score != null;
    final tired = rec == null ? const <String>[] : [for (final b in [RecoveryBand.fatigued, RecoveryBand.recovering]) if (rec.inBand(b).isNotEmpty) muscleNames(rec.inBand(b))];
    if (!known && tired.isEmpty) return const Reveal(child: null);
    final calibrating = known && r.calibrating;
    return Reveal(
      child: _Line(
        key: const ValueKey('home-body'),
        leading: known
            ? SRing(
                value: r.score! / 100,
                size: 56,
                stroke: 5,
                color: calibrating ? t.textSecondary : bandColor(r.band),
                child: Text('${r.score}', style: AppType.number.copyWith(fontSize: 22, color: t.text)),
              )
            : Icon(Icons.accessibility_new_rounded, size: 36, color: t.textSecondary),
        title: !known
            ? 'Still recovering'
            : calibrating
                ? 'Getting to know you'
                : readinessWords(r.band),
        text: tired.isNotEmpty ? 'Still working on ${tired.join(', ')}.' : (calibrating ? 'Day ${r.baselineDays} of ${ReadinessCalculator.calibrationDays} of learning what is normal for you.' : 'Everything you trained is ready again.'),
        onTap: () => showAppSheet<void>(
          context: context,
          builder: (_) => const AppSheet(title: 'How rested you are', children: [ReadinessCard(), SizedBox(height: 28), RecoveryCard(), SizedBox(height: 12)]),
        ),
      ),
    );
  }
}

class _Challenges extends ConsumerWidget {
  const _Challenges();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(gameOpenProvider)) return const Reveal(child: null);
    final t = context.tokens;
    final quests = ref.watch(questClaimsProvider);
    if (quests == null || quests.isEmpty) return const Reveal(child: null);
    final ready = quests.where((q) => q.claimable).length;
    final done = quests.where((q) => q.q.done).length;
    return Reveal(
      child: _Line(
        key: const ValueKey('home-challenges'),
        leading: SRing(value: done / quests.length, size: 56, stroke: 5, child: Text('$done/${quests.length}', style: AppType.number.copyWith(fontSize: 20, color: t.text))),
        title: ready > 0 ? (ready == 1 ? 'A reward is waiting' : '$ready rewards are waiting') : 'Challenges',
        text: quests.where((q) => !q.q.done).map((q) => q.q.quest.def.title).firstOrNull ?? 'All done this week.',
        onTap: () => context.push(Routes.challenges),
      ),
    );
  }
}
