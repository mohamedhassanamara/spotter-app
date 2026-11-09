import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_lift_providers.dart';
import '../data/cardio_plan_repository.dart';
import '../data/cardio_providers.dart';
import '../domain/plan_models.dart';
import '../domain/schedule.dart';
import '../domain/session_text.dart';
import '../domain/week_model.dart';

/// The plan header, the Monday to Sunday strip and a card for every day of the week (like the plan screen of a running app): the days you
/// picked carry their session, every other day is rest. Arrows (or a swipe) move between weeks.
class CardioWeekView extends ConsumerStatefulWidget {
  const CardioWeekView({super.key, required this.plan, required this.onStart});
  final CardioPlan plan;
  final void Function(ScheduledSession) onStart;

  @override
  ConsumerState<CardioWeekView> createState() => _CardioWeekViewState();
}

class _CardioWeekViewState extends ConsumerState<CardioWeekView> {
  int? _week;
  DateTime? _selected;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final today = dateOnly(ref.watch(clockProvider)());
    final all = ref.watch(scheduledSessionsProvider);
    final current = currentWeekIndex(plan, today);
    final index = (_week ?? current).clamp(1, plan.weeks.length);
    final wk = weekModel(plan, all, index);
    final progress = planProgress(all);
    final q = ref.watch(cardioPlanSpecProvider).value?.questionnaire;
    final goal = q == null ? plan.title : (q.raceGoal != null ? 'Goal: ${q.raceGoal!.label}' : 'Goal: ${q.healthGoals.map((g) => g.label.toLowerCase()).join(', ')}');
    final selected = _selected != null && wk.days.any((d) => d.date == _selected) ? _selected! : (index == current ? today : wk.days.first.date);
    final selectedDay = wk.days.firstWhere((d) => d.date == selected);

    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -300 && index < plan.weeks.length) setState(() => _week = index + 1);
        if (v > 300 && index > 1) setState(() => _week = index - 1);
      },
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        // Plan header.
        GameCard(
          key: const ValueKey('week-header'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(goal, key: const ValueKey('week-goal'), style: AppType.titleL)),
              IconButton(key: const ValueKey('week-info'), tooltip: 'How your plan works', icon: const Icon(Icons.info_outline_rounded), onPressed: () => context.push(Routes.cardioGuide)),
            ]),
            Text('Week ${wk.index} of ${wk.total} · ${wk.phase} phase', key: const ValueKey('week-title'), style: const TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            SProgressBar(value: progress.planned == 0 ? 0 : progress.done / progress.planned),
            const SizedBox(height: 6),
            Text('${progress.done} of ${progress.planned} sessions done · ${formatMinutes(progress.minutes)} completed', key: const ValueKey('week-progress'), style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              OutlinedButton(key: const ValueKey('cardio-full-plan'), onPressed: () => context.push(Routes.cardioPlan), child: const Text('View plan')),
              TextButton(key: const ValueKey('cardio-edit'), onPressed: () => context.push(Routes.cardioSetup), child: const Text('Edit / restart')),
            ]),
          ]),
        ),
        const SizedBox(height: 12),
        // Week navigation and the Monday to Sunday strip.
        Row(children: [
          IconButton(key: const ValueKey('week-prev'), icon: const Icon(Icons.chevron_left_rounded), onPressed: index > 1 ? () => setState(() => _week = index - 1) : null),
          Expanded(
            child: Column(children: [
              Text(index == current ? 'This week' : 'Week ${wk.index}', style: const TextStyle(fontWeight: FontWeight.w800)),
              Text('${wk.doneCount} of ${wk.plannedCount} done · ${formatMinutes(wk.doneMinutes)} of ${formatMinutes(wk.plannedMinutes)}', key: const ValueKey('week-counts'), style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
            ]),
          ),
          IconButton(key: const ValueKey('week-next'), icon: const Icon(Icons.chevron_right_rounded), onPressed: index < plan.weeks.length ? () => setState(() => _week = index + 1) : null),
        ]),
        Row(key: const ValueKey('week-strip'), children: [
          for (final d in wk.days)
            Expanded(child: _StripDay(day: d, today: today, selected: d.date == selected, onTap: () => setState(() => _selected = d.date))),
        ]),
        const SizedBox(height: 12),
        for (final d in wk.days) ...[
          _DayCard(
            key: ValueKey('week-day-${d.date.weekday}'),
            day: d,
            today: today,
            expanded: d.date == selectedDay.date,
            onTap: () => setState(() => _selected = d.date),
            onStart: widget.onStart,
          ),
          const SizedBox(height: 8),
        ],
      ]),
    );
  }
}

class _StripDay extends StatelessWidget {
  const _StripDay({required this.day, required this.today, required this.selected, required this.onTap});
  final WeekDay day;
  final DateTime today;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isToday = day.date == today;
    final s = day.session;
    final st = s?.statusOn(today);
    final dot = switch (st) {
      PlanStatus.done => AppColors.primary,
      PlanStatus.missed => AppColors.warning,
      PlanStatus.skipped => AppColors.textTertiary,
      PlanStatus.planned => AppColors.accent,
      null => Colors.transparent,
    };
    return InkWell(
      key: ValueKey('strip-${day.date.weekday}'),
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.all(2),
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          color: selected ? context.tokens.raised : null,
          borderRadius: BorderRadius.circular(12),
          border: isToday ? Border.all(color: AppColors.primary, width: 1.6) : null,
        ),
        child: Column(children: [
          Text(dayShort(day.date).substring(0, 3), style: TextStyle(fontSize: 11, color: isToday ? AppColors.primary : AppColors.textSecondary, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text('${day.date.day}', style: TextStyle(fontWeight: FontWeight.w900, color: isToday ? AppColors.primary : null)),
          const SizedBox(height: 4),
          Container(width: 7, height: 7, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
        ]),
      ),
    );
  }
}

class _DayCard extends ConsumerWidget {
  const _DayCard({super.key, required this.day, required this.today, required this.expanded, required this.onTap, required this.onStart});
  final WeekDay day;
  final DateTime today;
  final bool expanded;
  final VoidCallback onTap;
  final void Function(ScheduledSession) onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = day.session;
    final label = '${dayName(day.date)} ${day.date.day}';
    if (s == null) {
      return AppCard(
        key: ValueKey('week-rest-${day.date.weekday}'),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary))),
          const Text('Rest', style: TextStyle(color: AppColors.textSecondary)),
        ]),
      );
    }
    final st = s.statusOn(today);
    final (chip, color) = switch (st) {
      PlanStatus.done when s.movedAway => ('Moved to ${dayShort(s.doneOn!)} ✓', AppColors.primary),
      PlanStatus.done => ('Done ✓', AppColors.primary),
      PlanStatus.missed => ('Missed · still open', AppColors.warning),
      PlanStatus.skipped => ('Skipped', AppColors.textTertiary),
      PlanStatus.planned => (s.date == today ? 'Today' : 'Planned', AppColors.accent),
    };
    final session = s.session;
    return AppCard(
      key: ValueKey('week-session-${session.key}'),
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.textSecondary))),
          Container(
            key: ValueKey('week-status-${session.key}'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(12)),
            child: Text(chip, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 4),
        Text('${sessionTitle(session)} · ${session.minutes} min', style: AppType.title),
        const SizedBox(height: 2),
        Text(sessionInstruction(session), maxLines: expanded ? 4 : 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: AppColors.textSecondary, fontSize: 13)),
        if (expanded) ...[
          const SizedBox(height: 8),
          Text(session.why, key: ValueKey('week-why-${session.key}'), style: const TextStyle(fontSize: 13)),
        ],
        if (st == PlanStatus.planned && s.date == today || st == PlanStatus.missed) ...[
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton(
                key: ValueKey(st == PlanStatus.missed ? 'do-it-today-${session.key}' : 'week-start-${session.key}'),
                onPressed: () => onStart(s),
                child: Text(st == PlanStatus.missed ? 'Do it today' : 'Start'),
              ),
            ),
            if (st == PlanStatus.missed) ...[
              const SizedBox(width: 8),
              OutlinedButton(key: ValueKey('skip-${session.key}'), onPressed: () => ref.read(cardioSettingsControllerProvider).skipSession(session.key), child: const Text('Skip it')),
            ],
          ]),
        ],
      ]),
    );
  }
}
