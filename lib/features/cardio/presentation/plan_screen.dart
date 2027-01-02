import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../data/cardio_plan.dart';
import '../domain/plan_models.dart';
import '../domain/cardio_goal.dart';
import '../domain/schedule.dart';
import '../domain/session_text.dart';
import '../domain/week_model.dart';
import '../domain/week_report.dart';
import '../../ranks/presentation/ladder_pill.dart';
import 'run_widgets.dart';

/// The whole plan: where it is, its phases, and every week with its sessions (this week open).
class CardioPlanScreen extends ConsumerStatefulWidget {
  const CardioPlanScreen({super.key});

  @override
  ConsumerState<CardioPlanScreen> createState() => _CardioPlanScreenState();
}

class _CardioPlanScreenState extends ConsumerState<CardioPlanScreen> {
  int? _open;

  /// The phase that is explained; the current one until another is tapped.
  String? _phase;

  Future<void> _menu() async {
    final pick = await showAppSheet<String>(
      context: context,
      builder: (ctx) => AppSheet(title: 'Your plan', children: [
        SButton(key: const ValueKey('plan-days'), label: 'Change days', variant: SButtonVariant.secondary, onPressed: () => Navigator.pop(ctx, '?only=days')),
        const SizedBox(height: 10),
        SButton(key: const ValueKey('plan-machines'), label: 'Change machines', variant: SButtonVariant.secondary, onPressed: () => Navigator.pop(ctx, '?only=machines')),
        const SizedBox(height: 10),
        SButton(key: const ValueKey('plan-change'), label: 'New goal, new plan', variant: SButtonVariant.secondary, onPressed: () => Navigator.pop(ctx, '')),
        const SizedBox(height: 10),
        SButton(key: const ValueKey('plan-end'), label: 'End this plan', variant: SButtonVariant.destructive, onPressed: () => Navigator.pop(ctx, 'end')),
      ]),
    );
    if (!mounted || pick == null) return;
    if (pick != 'end') return unawaited(context.push('${Routes.cardioSetup}$pick'));
    final yes = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppDialog(
        stacked: true,
        title: 'End this plan?',
        message: 'The sessions you did, their XP and your achievements stay.',
        actions: [
          SButton(key: const ValueKey('plan-end-yes'), label: 'End it', variant: SButtonVariant.destructive, background: ctx.tokens.track, onPressed: () => Navigator.pop(ctx, true)),
          SButton(label: 'Keep going', onPressed: () => Navigator.pop(ctx, false)),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await ref.read(cardioPlanControllerProvider).end();
    if (mounted) context.go(Routes.cardio);
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(cardioPlanProvider);
    if (plan == null) return Scaffold(appBar: AppBar(), body: const SizedBox());
    final t = context.tokens, all = ref.watch(scheduledSessionsProvider), today = ref.watch(todayProvider);
    final now = currentWeekIndex(plan, today), open = _open ?? now, done = planProgress(all), first = ref.watch(cardioPlanSpecProvider).value?.firstDay ?? plan.start, started = !today.isBefore(first);
    final goals = ref.watch(cardioPlanSpecProvider).value?.questionnaire.healthGoals ?? const <HealthGoal>{};
    final phase = plan.phases.where((p) => p.name == _phase).firstOrNull ?? plan.phases.where((p) => now >= p.firstWeek && now <= p.lastWeek).firstOrNull ?? plan.phases.first;
    return Scaffold(
      appBar: AppBar(title: const Text('Cardio plan'), actions: [TextButton(key: const ValueKey('plan-menu'), onPressed: _menu, child: const Text('Change')), const SizedBox(width: 8)]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        Text(plan.title, key: const ValueKey('plan-title'), style: AppType.titleL.copyWith(fontSize: 28)),
        if (goals.length > 1) Padding(padding: const EdgeInsets.only(top: 4), child: Text(goals.map((g) => g.label).join(', '), key: const ValueKey('plan-goals'), style: AppType.bodyS.copyWith(color: t.textSecondary))),
        const SizedBox(height: 4),
        Text('${started ? 'Week $now of ${plan.weeks.length}' : 'Starts ${DateFormat('EEEE d MMMM').format(first)}'} · ${done.done} of ${done.planned} sessions done', key: const ValueKey('plan-progress'), style: AppType.bodyS.copyWith(color: t.textSecondary)),
        const SizedBox(height: 14),
        SCard(
          key: const ValueKey('plan-phases'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PhaseBar(phases: plan.phases, weeks: plan.weeks.length, week: now, picked: phase, onPick: (p) => setState(() => _phase = p.name)),
            const SizedBox(height: 12),
            Swap(
              id: phase.name,
              child: Text('${weeksText(phase)}. ${phase.purpose}', key: const ValueKey('plan-phase-text'), style: AppType.bodyS.copyWith(color: t.textSecondary)),
            ),
          ]),
        ),
        const SizedBox(height: 4),
        for (final w in plan.weeks)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _Week(
              plan: plan,
              week: w,
              days: [for (final s in all) if (s.session.week == w.index) s],
              today: today,
              open: open == w.index,
              isNow: started && now == w.index,
              startable: now == w.index,
              onTap: () => setState(() => _open = open == w.index ? 0 : w.index),
            ),
          ),
      ]),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.plan, required this.week, required this.days, required this.today, required this.open, required this.isNow, required this.startable, required this.onTap});
  final CardioPlan plan;
  final PlanWeek week;
  final List<ScheduledSession> days;
  final DateTime today;
  final bool open, isNow;

  /// The week to train in: this one, or the first one while the plan has yet to begin.
  final bool startable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, done = days.where((d) => d.done).length;
    return SCard(
      key: ValueKey('plan-week-${week.index}'),
      onTap: onTap,
      accent: isNow ? AppColors.primary : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Week ${week.index}${isNow ? ', this week' : ''}', style: AppType.title),
              Text(
                '${DateFormat('d MMM').format(plan.weekStart(week.index))} · ${week.phase}${week.isEasy ? ' · easier week' : ''} · ${formatMinutes(days.fold(0, (a, d) => a + d.session.seconds) ~/ 60)}',
                style: AppType.caption.copyWith(color: t.textSecondary, fontSize: 13),
              ),
            ]),
          ),
          if (done > 0) Text('$done/${days.length}', style: AppType.title.copyWith(color: AppColors.ink(AppColors.primary))),
          AnimatedRotation(turns: open ? 0.5 : 0, duration: motion(context, Motion.fast), child: Icon(Icons.expand_more_rounded, color: t.textTertiary)),
        ]),
        Reveal(
          child: !open
              ? null
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (week.note != null) Padding(padding: const EdgeInsets.only(top: 10), child: Text(week.note!, style: AppType.bodyS.copyWith(color: t.textSecondary))),
                  for (final d in days) SessionLine(day: d, today: today, first: d == days.where((x) => x.openOn(today)).firstOrNull, onTap: startable && d.openOn(today) && !(d.session.isGoalEvent && d.date.isAfter(today)) ? () => context.push(Routes.cardioPrep(d.session.key)) : null),
                  if (weekHasReport(days, today))
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: Pressable(key: ValueKey('plan-report-${week.index}'), onTap: () => context.push(Routes.cardioWeek(week.index)), child: const LadderPill(label: 'See the report')),
                    ),
                ]),
        ),
      ]),
    );
  }
}

/// One planned session in a list: its day, what it is, and where it stands.
class SessionLine extends StatelessWidget {
  const SessionLine({super.key, required this.day, required this.today, this.onTap, this.first = false});
  final ScheduledSession day;
  final DateTime today;

  /// Opens it, ready to start: the open sessions of this week.
  final VoidCallback? onTap;

  /// The one to do next.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, s = day.session, status = day.statusOn(today);
    final (icon, color) = switch (status) {
      PlanStatus.done => (Icons.check_circle_rounded, AppColors.primary),
      PlanStatus.missed => (Icons.error_outline_rounded, AppColors.warning),
      PlanStatus.skipped => (Icons.remove_circle_outline_rounded, t.textTertiary),
      PlanStatus.planned => (Icons.circle_outlined, day.date == today ? AppColors.primary : t.textTertiary),
    };
    final line = Padding(
      key: ValueKey('line-${s.key}'),
      padding: const EdgeInsets.only(top: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: MediaQuery.textScalerOf(context).scale(40), child: Text(day.date == today ? 'Today' : dayShort(day.date), maxLines: 1, softWrap: false, style: AppType.bodyS.copyWith(color: t.textSecondary, fontWeight: FontWeight.w600))),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sessionTitle(s), style: AppType.body.copyWith(fontWeight: FontWeight.w600, color: status == PlanStatus.skipped ? t.textSecondary : null)),
            Text(sessionInstruction(s), style: AppType.bodyS.copyWith(color: t.textSecondary)),
          ]),
        ),
        const SizedBox(width: 8),
        if (onTap != null && first) Icon(Icons.play_circle_rounded, key: const ValueKey('plan-next'), size: 26, color: AppColors.primary, semanticLabel: 'Do it now') else if (onTap != null && status == PlanStatus.planned) Icon(Icons.chevron_right_rounded, size: 26, color: t.textTertiary) else Icon(icon, size: 22, color: color, semanticLabel: status.name),
      ]),
    );
    return onTap == null ? line : Pressable(onTap: onTap, child: line);
  }
}
