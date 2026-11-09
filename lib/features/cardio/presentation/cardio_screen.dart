import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/dates.dart';
import '../../../core/providers.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_plan_repository.dart';
import '../data/cardio_replan_runner.dart';
import '../data/cardio_session_repository.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_lift_providers.dart';
import '../data/cardio_schedule_providers.dart';
import '../data/cardio_zones.dart';
import '../data/cardio_session_actions.dart';
import '../../watch/data/watch_providers.dart';
import '../../workout/presentation/workout_actions.dart' show showWatchRunningDialog;
import '../domain/engine_rank.dart';
import '../domain/plan_generator.dart';
import '../domain/plan_models.dart';
import '../domain/adjustments.dart';
import '../domain/schedule.dart';
import '../domain/session_text.dart';
import 'engine_orb.dart';

/// The Cardio tab: Today, This week, Engine, My plan.
class CardioScreen extends ConsumerStatefulWidget {
  const CardioScreen({super.key});

  @override
  ConsumerState<CardioScreen> createState() => _CardioScreenState();
}

class _CardioScreenState extends ConsumerState<CardioScreen> {
  var _guideShown = false;
  var _replanChecked = false;

  @override
  Widget build(BuildContext context) {
    // Another tab is showing: subscribe to nothing (see the Home card).
    if (!TickerMode.valuesOf(context).enabled) return const SizedBox.shrink();
    final spec = ref.watch(cardioPlanSpecProvider);
    final plan = ref.watch(cardioPlanProvider);
    final settings = ref.watch(currentCardioSettingsProvider);
    final settingsLoaded = ref.watch(cardioSettingsProvider).hasValue;
    // The one-time explainer, the first time the tab shows a plan.
    if (plan != null && settingsLoaded && !settings.guideSeen && !_guideShown) {
      _guideShown = true;
      final router = GoRouter.of(context);
      final controller = ref.read(cardioSettingsControllerProvider);
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await controller.setGuideSeen();
        if (mounted) router.push(Routes.cardioGuide);
      });
    }
    if (plan != null && !_replanChecked && ref.watch(finishedCardioRecordsProvider).hasValue) {
      _replanChecked = true;
      final runner = ref.read(cardioReplanRunnerProvider);
      WidgetsBinding.instance.addPostFrameCallback((_) => runner.run());
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cardio'),
        actions: [
          IconButton(key: const ValueKey('cardio-info'), tooltip: 'How your plan works', icon: const Icon(Icons.info_outline_rounded), onPressed: () => context.push(Routes.cardioGuide)),
          const SizedBox(width: 4),
        ],
      ),
      body: !spec.hasValue
          ? const SizedBox.shrink()
          : plan == null
              ? _NoPlan()
              : ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + MediaQuery.paddingOf(context).bottom), children: [
                  const SectionHeader('Today'),
                  const _TodayCard(),
                  const SectionHeader('This week'),
                  const _PlanUpdateNote(),
                  const _WeekRows(),
                  const SectionHeader('Engine'),
                  const _EngineCard(),
                  const SectionHeader('My plan'),
                  _MyPlanCard(plan: plan),
                  const _RecentSessions(),
                ]),
    );
  }
}

class _NoPlan extends StatelessWidget {
  @override
  Widget build(BuildContext context) => ListView(padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.paddingOf(context).bottom), children: [
        GameCard(
          accent: AppColors.warning,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Build your cardio plan', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20)),
            const SizedBox(height: 6),
            const Text('A few questions, then a plan that tells you exactly what to do each day and adapts to how you get on.', style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            FilledButton(key: const ValueKey('cardio-setup'), onPressed: () => context.push(Routes.cardioSetup), child: const Text('Get started')),
          ]),
        ),
        const SectionHeader('Engine'),
        const _EngineCard(),
      ]);
}

class _TodayCard extends ConsumerWidget {
  const _TodayCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(todayViewProvider);
    final snap = ref.watch(cardioSnapshotProvider).value;
    final settings = ref.watch(currentCardioSettingsProvider);
    final ctrl = ref.read(cardioSettingsControllerProvider);
    final now = dateOnly(ref.watch(clockProvider)());
    final spec = ref.watch(cardioPlanSpecProvider).value;
    final activeRec = ref.watch(activeCardioProvider).value;
    final active = activeRec != null && activeRec.row.planKey == view.scheduled?.session.key ? activeRec : null;

    Widget legCorrection({required bool doingLegs}) => Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            key: ValueKey(doingLegs ? 'cardio-doing-legs' : 'cardio-not-legs'),
            onPressed: () => ctrl.setLegOverride(now, doingLegs ? true : false),
            child: Text(doingLegs ? 'Doing legs today?' : 'Not doing legs today?'),
          ),
        );

    if (view.alreadyDone) {
      return const GameCard(key: ValueKey('cardio-today'), child: Text('Cardio done for today. Nice work.', key: ValueKey('cardio-today-title')));
    }
    final s = view.session;
    if (s == null) {
      final next = ref.watch(scheduledSessionsProvider).where((x) => x.date.isAfter(now) && !x.done).firstOrNull;
      final title = view.rest
          ? 'Rest day'
          : view.isLegDay
              ? 'Rest day: ${view.lift?.routineName ?? 'Legs'} is likely today'
              : 'No cardio today';
      return GameCard(
        key: const ValueKey('cardio-today'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, key: const ValueKey('cardio-today-title'), style: AppType.titleL),
          if (view.rest && view.adjustment != null) Padding(padding: const EdgeInsets.only(top: 4), child: Text(view.adjustment!, style: const TextStyle(color: AppColors.textSecondary))),
          if (view.isLegDay) const Padding(padding: EdgeInsets.only(top: 4), child: Text('Leg days are cardio rest days: your legs need the recovery.', style: TextStyle(color: AppColors.textSecondary))),
          if (next != null) ...[
            const SizedBox(height: 6),
            Text('Next: ${DateFormat('EEEE').format(next.date)} · ${sessionTitle(next.session)}', style: const TextStyle(color: AppColors.textSecondary)),
          ],
          if (view.isLegDay) legCorrection(doingLegs: false) else legCorrection(doingLegs: true),
          if (view.isLegDay && next != null && spec != null)
            OutlinedButton(
              key: const ValueKey('cardio-legday-spin'),
              onPressed: () => startCardioSession(context, ref, ScheduledSession(session: legDaySuggestion(next.session, spec.questionnaire), date: now, nominal: now, moved: true, reason: 'Leg day: a short, very easy spin.')),
              child: const Text('Short easy spin anyway'),
            ),
        ]),
      );
    }
    final zones = snap == null ? null : zonesFor(snap, settings, s.modality);
    return GameCard(
      key: const ValueKey('cardio-today'),
      accent: AppColors.warning,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(sessionTitle(s), key: const ValueKey('cardio-today-title'), style: AppType.titleL),
        Text(s.modality.label, style: const TextStyle(color: AppColors.textSecondary)),
        if (view.adjustment != null)
          Padding(padding: const EdgeInsets.only(top: 6), child: Text(view.adjustment!, key: const ValueKey('cardio-today-adjustment'), style: const TextStyle(color: AppColors.warning, fontSize: 13))),
        const SizedBox(height: 10),
        _Line(Icons.directions_run_rounded, 'What', sessionInstruction(s)),
        _Line(Icons.speed_rounded, 'How hard', zones == null ? 'Reading your heart-rate ranges…' : howHard(s, zones), key: const ValueKey('cardio-today-hard')),
        _Line(Icons.timer_outlined, 'How long', '${s.minutes} min including warm-up and cool-down'),
        const SizedBox(height: 6),
        Text(s.shortWhy, style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
        const SizedBox(height: 12),
        if (active != null)
          SizedBox(width: double.infinity, child: FilledButton(key: const ValueKey('cardio-resume'), onPressed: () => context.push(Routes.cardioFollow(active.row.id)), child: const Text('Phone-only session: open')))
        else
        SizedBox(width: double.infinity, child: FilledButton(key: const ValueKey('cardio-start'), onPressed: () => startCardioSession(context, ref, ScheduledSession(session: view.scheduled!.session, date: now, nominal: view.scheduled!.nominal, moved: view.scheduled!.moved, reason: view.scheduled!.reason)), child: const Text('Start'))),
        if (!view.isLegDay) legCorrection(doingLegs: true),
      ]),
    );
  }
}

/// Opens the prep screen (machine picker) for [s].
void startCardioSession(BuildContext context, WidgetRef ref, ScheduledSession s) {
  if (ref.read(watchWorkoutRunningProvider)) {
    showWatchRunningDialog(context);
    return;
  }
  ref.read(cardioDraftProvider.notifier).set(s);
  context.push(Routes.cardioPrep);
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.label, this.text, {super.key});
  final IconData icon;
  final String label;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: AppColors.textSecondary),
          const SizedBox(width: 8),
          Expanded(child: Text.rich(TextSpan(children: [TextSpan(text: '$label  ', style: const TextStyle(fontWeight: FontWeight.w800)), TextSpan(text: text)]))),
        ]),
      );
}

/// The last few finished sessions, each with the emoji it was rated with.
class _RecentSessions extends ConsumerWidget {
  const _RecentSessions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = [...(ref.watch(finishedCardioRecordsProvider).value ?? const <CardioRecord>[])].reversed.take(3).toList();
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionHeader('Recent'),
      AppCard(
        key: const ValueKey('cardio-recent'),
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          for (final r in rows)
            ListTile(
              key: ValueKey('cardio-recent-${r.row.id}'),
              dense: true,
              leading: Text(r.rating?.emoji ?? '·', key: ValueKey('cardio-recent-emoji-${r.row.id}'), style: const TextStyle(fontSize: 26)),
              title: Text(sessionTitle(r.planned)),
              subtitle: Text(DateFormat('EEE d MMM').format(r.row.startedAt)),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(Routes.cardioDetails(r.row.id)),
            ),
        ]),
      ),
    ]);
  }
}

class _PlanUpdateNote extends ConsumerWidget {
  const _PlanUpdateNote();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = ref.watch(planUpdateNoteProvider);
    if (note == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GameCard(
        key: const ValueKey('cardio-plan-updated'),
        accent: AppColors.accent,
        padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
        child: Row(children: [
          const Icon(Icons.sync_rounded, color: AppColors.accent, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(note, style: const TextStyle(fontSize: 13))),
          IconButton(key: const ValueKey('cardio-plan-updated-dismiss'), icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => ref.read(planUpdateNoteProvider.notifier).clear()),
        ]),
      ),
    );
  }
}

class _WeekRows extends ConsumerWidget {
  const _WeekRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = dateOnly(ref.watch(clockProvider)());
    final rows = <({DateTime date, IconData icon, String text, String? sub, bool lift})>[
      for (final s in ref.watch(weekAheadProvider))
        if (s.date != now) (date: s.date, icon: Icons.directions_run_rounded, text: sessionTitle(s.session), sub: s.moved ? s.reason : s.session.shortWhy, lift: false),
      for (final l in ref.watch(predictedLiftsProvider))
        if (l.date != now) (date: l.date, icon: Icons.fitness_center_rounded, text: 'Likely: ${l.routineName}${l.isLeg ? ' (leg day)' : ''}', sub: l.isLeg ? 'No cardio on this day' : null, lift: true),
    ]..sort((a, b) => a.date.compareTo(b.date));
    if (rows.isEmpty) return const AppCard(child: Text('Nothing else planned in the next 7 days.', key: ValueKey('cardio-week-empty')));
    return AppCard(
      key: const ValueKey('cardio-week'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (final r in rows)
          ListTile(
            dense: true,
            leading: Icon(r.icon, color: r.lift ? AppColors.accent : AppColors.warning),
            title: Text(r.text),
            subtitle: r.sub == null ? null : Text(r.sub!),
            trailing: Text(DateFormat('EEE d').format(r.date), style: const TextStyle(color: AppColors.textSecondary)),
          ),
      ]),
    );
  }
}

class _EngineCard extends ConsumerWidget {
  const _EngineCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pct = ref.watch(cardioSnapshotProvider).value?.vo2Percentile;
    final rank = pct == null ? null : engineRankFromPercentile(pct);
    return GameCard(
      key: const ValueKey('cardio-engine'),
      onTap: () => context.push(Routes.cardioEngine),
      child: Row(children: [
        if (rank != null) EngineOrbPlaceholder(rank: rank) else const SizedBox(width: 72, height: 72, child: Icon(Icons.local_fire_department_outlined, size: 40, color: AppColors.textTertiary)),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(rank?.name ?? 'No Engine yet', key: const ValueKey('cardio-engine-name'), style: AppType.titleL),
            Text(rank == null ? 'Needs a VO2 max in Apple Health' : '${rank.heat.round()}° / 100° to the next level', style: const TextStyle(color: AppColors.textSecondary)),
          ]),
        ),
        const Icon(Icons.chevron_right_rounded),
      ]),
    );
  }
}

class _MyPlanCard extends ConsumerWidget {
  const _MyPlanCard({required this.plan});
  final CardioPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = dateOnly(ref.watch(clockProvider)());
    final spec = ref.watch(cardioPlanSpecProvider).value;
    final q = spec?.questionnaire;
    final week = (now.difference(plan.start).inDays ~/ 7 + 1).clamp(1, plan.weeks.length);
    // The length range is recalculated every week from the step actually reached.
    final events = spec?.events ?? const [];
    final reachedStep = events.isEmpty ? plan.startLevel : (events.last.seedStep ?? plan.startLevel);
    final done = week - 1;
    final remaining = q != null && q.raceGoal != null ? planLengthRange(q.raceGoal!, reachedStep, q.runAbility, q.sessionsPerWeek) : null;
    final range = remaining == null ? null : (lo: done + remaining.lo, hi: done + remaining.hi);
    final lengthText = range == null
        ? '${plan.weeks.length}-week cycle'
        : range.lo == range.hi
            ? 'About ${range.lo} weeks'
            : 'About ${range.lo}–${range.hi} weeks, depending on how you adapt';
    final changed = [for (final e in events.where((e) => e.fromWeek == week)) ...e.notes];
    final goalDone = (ref.watch(finishedCardioRecordsProvider).value ?? const []).any((r) => r.row.isGoalEvent);
    return GameCard(
      key: const ValueKey('cardio-myplan'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(plan.title.split(' · ').first, style: AppType.titleL),
        const SizedBox(height: 4),
        Text(lengthText, key: const ValueKey('cardio-length'), style: const TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 10),
        SProgressBar(value: (week - 1) / plan.weeks.length, height: 6, semanticLabel: 'Plan progress'),
        const SizedBox(height: 4),
        Text('Week $week of ${plan.weeks.length}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        if (changed.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('What changed this week', style: AppType.label.copyWith(color: AppColors.textSecondary)),
          for (final n in changed) Padding(padding: const EdgeInsets.only(top: 2), child: Text('• $n', key: const ValueKey('cardio-what-changed'), style: const TextStyle(fontSize: 13))),
        ],
        if (goalDone) ...[
          const SizedBox(height: 10),
          const Text('Goal complete. What\'s next?', key: ValueKey('cardio-goal-done'), style: TextStyle(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          FilledButton(key: const ValueKey('cardio-next-goal'), onPressed: () => context.push(Routes.cardioSetup), child: const Text('Choose your next goal')),
        ],
        const SizedBox(height: 10),
        Row(children: [
          OutlinedButton(key: const ValueKey('cardio-full-plan'), onPressed: () => context.push(Routes.cardioPlan), child: const Text('Full plan')),
          const SizedBox(width: 8),
          TextButton(key: const ValueKey('cardio-edit'), onPressed: () => context.push(Routes.cardioSetup), child: const Text('Edit goal / regenerate')),
        ]),
      ]),
    );
  }
}
