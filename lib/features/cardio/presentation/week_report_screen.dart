import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/dates.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../ranks/presentation/ladder_pill.dart';
import '../data/cardio_plan.dart';
import '../data/week_report.dart';
import '../domain/week_model.dart';
import '../domain/week_report.dart';
import 'plan_screen.dart';

const _good = Icons.check_circle_rounded, _gain = Icons.trending_up_rounded, _wrong = Icons.error_outline_rounded, _next = Icons.event_rounded;

/// On the Cardio tab once the week is through: its numbers and one line of each part; the card opens all of it.
class WeekReportCard extends ConsumerWidget {
  const WeekReportCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final week = ref.watch(cardioReportWeekProvider), r = week == null ? null : ref.watch(weekReportProvider(week));
    return Reveal(
      child: r == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: GameCard(
                key: const ValueKey('cardio-report'),
                accent: AppColors.primary,
                onTap: () => context.push(Routes.cardioWeek(r.index)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const SLabel('Weekly report'),
                  const SizedBox(height: 6),
                  Text('${r.isLast ? 'Your last week' : 'Week ${r.index}'} is ${r.done == r.planned ? 'done' : 'over'}', style: AppType.titleL),
                  const SizedBox(height: 14),
                  _Numbers(report: r),
                  const SizedBox(height: 4),
                  _Line(_good, AppColors.primary, r.good.first),
                  if (r.gains.isNotEmpty) _Line(_gain, AppColors.xp, r.gains.first),
                  if (r.wrong.isNotEmpty) _Line(_wrong, AppColors.warning, r.wrong.length == 1 ? r.wrong.first : '${r.wrong.first} ${r.wrong.length - 1} more to look at.'),
                  if (r.upcoming.isNotEmpty) _Line(_next, AppColors.textSecondary, 'Week ${r.index + 1}: ${r.upcoming.first}'),
                  const SizedBox(height: 14),
                  const LadderPill(key: ValueKey('cardio-see-report'), label: 'See the whole report'),
                ]),
              ),
            ),
    );
  }
}

/// A plan week looked back on, in full.
class WeekReportScreen extends ConsumerWidget {
  const WeekReportScreen({super.key, required this.week});
  final int week;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(weekReportProvider(week)), t = context.tokens;
    if (r == null) return Scaffold(appBar: AppBar(title: Text('Week $week')), body: const SizedBox());
    final day = DateFormat('d MMM'), today = ref.watch(todayProvider), all = ref.watch(scheduledSessionsProvider), total = planProgress(all);
    return Scaffold(
      appBar: AppBar(title: Text('Week ${r.index} report')),
      body: ListView(padding: EdgeInsets.fromLTRB(16, 4, 16, 32 + MediaQuery.paddingOf(context).bottom), children: [
        Text('${day.format(r.start)} – ${day.format(addDays(r.start, 6))} · week ${r.index} of ${r.total}', key: const ValueKey('report-dates'), style: AppType.bodyS.copyWith(color: t.textSecondary)),
        const SizedBox(height: 12),
        GameCard(accent: AppColors.primary, glow: true, child: _Numbers(report: r, xp: true)),
        _Part('good', 'Went well', _good, AppColors.primary, r.good),
        if (r.gains.isNotEmpty) _Part('gains', 'Gains', _gain, AppColors.xp, r.gains),
        _Part('wrong', 'What went wrong', r.wrong.isEmpty ? _good : _wrong, r.wrong.isEmpty ? AppColors.textSecondary : AppColors.warning, r.wrong.isEmpty ? const ['Nothing. Keep doing what you do.'] : r.wrong),
        const SectionHeader('Coming up'),
        GameCard(
          key: const ValueKey('report-next'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (r.isLast) ...[
              Text('That was the last week of this plan: ${total.done} of ${total.planned} sessions done.', style: AppType.body),
              const SizedBox(height: 14),
              SButton(key: const ValueKey('report-new-plan'), label: 'Choose the next goal', onPressed: () => context.push(Routes.cardioSetup)),
            ] else ...[
              Text('Week ${r.index + 1}', style: AppType.title),
              for (final s in r.upcoming) Padding(padding: const EdgeInsets.only(top: 4), child: Text(s, style: AppType.bodyS.copyWith(color: t.textSecondary))),
              for (final s in r.next) SessionLine(day: s, today: today),
              if (r.changes.isNotEmpty || r.adjusts) ...[
                Divider(height: 29, color: t.hairline),
                Text(r.adjusts ? 'How this week changes it' : 'Why it looks like this', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700)),
                for (final c in r.changes) Padding(padding: const EdgeInsets.only(top: 6), child: Text(c, style: AppType.bodyS.copyWith(color: t.textSecondary))),
                if (r.adjusts) Padding(padding: const EdgeInsets.only(top: 6), child: Text('The plan is fitted to your week on Monday, so these sessions can still change.', key: const ValueKey('report-adjusts'), style: AppType.bodyS.copyWith(color: t.textSecondary))),
              ],
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Numbers extends StatelessWidget {
  const _Numbers({required this.report, this.xp = false});
  final WeekReport report;
  final bool xp;

  @override
  Widget build(BuildContext context) {
    final r = report;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (label, value) in [
        ('Sessions', '${r.done} of ${r.planned}'),
        ('Time', formatMinutes(r.seconds ~/ 60)),
        if (r.onTargetPct != null) ('On target', '${r.onTargetPct}%'),
        if (xp || r.onTargetPct == null) ('XP', '+${r.xp}'),
      ])
        Expanded(
          flex: label == 'Time' ? 4 : 3,
          child: Padding(
            padding: const EdgeInsets.only(right: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(label, style: AppType.caption.copyWith(color: AppColors.textSecondary))),
              const SizedBox(height: 2),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Text(value, style: AppType.title)),
            ]),
          ),
        ),
    ]);
  }
}

class _Part extends StatelessWidget {
  const _Part(this.name, this.title, this.icon, this.color, this.lines);
  final String name, title;
  final IconData icon;
  final Color color;
  final List<String> lines;

  @override
  Widget build(BuildContext context) => Column(key: ValueKey('report-$name'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader(title),
        GameCard(padding: const EdgeInsets.fromLTRB(18, 6, 18, 16), child: Column(children: [for (final l in lines) _Line(icon, color, l)])),
      ]);
}

class _Line extends StatelessWidget {
  const _Line(this.icon, this.color, this.text);
  final IconData icon;
  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 20, color: AppColors.ink(color)),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: AppType.body)),
        ]),
      );
}
