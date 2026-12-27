import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../../../router.dart';
import '../data/cardio_plan.dart';
import '../domain/plan_models.dart';
import '../domain/schedule.dart';
import '../domain/session_text.dart';
import '../domain/week_model.dart';
import 'run_widgets.dart';

/// The whole plan: where it is, its phases, and every week with its sessions (this week open).
class CardioPlanScreen extends ConsumerStatefulWidget {
  const CardioPlanScreen({super.key});

  @override
  ConsumerState<CardioPlanScreen> createState() => _CardioPlanScreenState();
}

class _CardioPlanScreenState extends ConsumerState<CardioPlanScreen> {
  int? _open;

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
    final now = currentWeekIndex(plan, today), open = _open ?? now, done = planProgress(all);
    return Scaffold(
      appBar: AppBar(title: const Text('Cardio plan'), actions: [SIconButton(key: const ValueKey('plan-menu'), icon: Icons.more_horiz_rounded, label: 'Change or end the plan', filled: false, onPressed: _menu), const SizedBox(width: 8)]),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        Text(plan.title, key: const ValueKey('plan-title'), style: AppType.titleL.copyWith(fontSize: 28)),
        const SizedBox(height: 4),
        Text('Week $now of ${plan.weeks.length} · ${done.done} of ${done.planned} sessions · ${formatMinutes(done.minutes)}', key: const ValueKey('plan-progress'), style: AppType.bodyS.copyWith(color: t.textSecondary)),
        const SizedBox(height: 14),
        SCard(
          key: const ValueKey('plan-phases'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PhaseBar(phases: plan.phases, weeks: plan.weeks.length, week: now),
            for (final p in plan.phases)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text.rich(TextSpan(children: [
                  TextSpan(text: '${p.name}  ', style: AppType.body.copyWith(fontWeight: FontWeight.w700, color: now >= p.firstWeek && now <= p.lastWeek ? AppColors.ink(AppColors.primary) : null)),
                  TextSpan(text: '${weeksText(p)}. ${p.purpose}', style: AppType.bodyS.copyWith(color: t.textSecondary)),
                ])),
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
              isNow: now == w.index,
              onTap: () => setState(() => _open = open == w.index ? 0 : w.index),
            ),
          ),
      ]),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.plan, required this.week, required this.days, required this.today, required this.open, required this.isNow, required this.onTap});
  final CardioPlan plan;
  final PlanWeek week;
  final List<ScheduledSession> days;
  final DateTime today;
  final bool open, isNow;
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
                  for (final d in days) SessionLine(day: d, today: today),
                ]),
        ),
      ]),
    );
  }
}

/// One planned session in a list: its day, what it is, and where it stands.
class SessionLine extends StatelessWidget {
  const SessionLine({super.key, required this.day, required this.today});
  final ScheduledSession day;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens, s = day.session, status = day.statusOn(today);
    final (icon, color) = switch (status) {
      PlanStatus.done => (Icons.check_circle_rounded, AppColors.primary),
      PlanStatus.missed => (Icons.error_outline_rounded, AppColors.warning),
      PlanStatus.skipped => (Icons.remove_circle_outline_rounded, t.textTertiary),
      PlanStatus.planned => (Icons.circle_outlined, day.date == today ? AppColors.primary : t.textTertiary),
    };
    return Padding(
      key: ValueKey('line-${s.key}'),
      padding: const EdgeInsets.only(top: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 40, child: Text(day.date == today ? 'Today' : dayShort(day.date), style: AppType.bodyS.copyWith(color: t.textSecondary, fontWeight: FontWeight.w600))),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(sessionTitle(s), style: AppType.body.copyWith(fontWeight: FontWeight.w600, color: status == PlanStatus.skipped ? t.textSecondary : null)),
            Text(sessionInstruction(s), style: AppType.bodyS.copyWith(color: t.textSecondary)),
          ]),
        ),
        const SizedBox(width: 8),
        Icon(icon, size: 22, color: color, semanticLabel: status.name),
      ]),
    );
  }
}
