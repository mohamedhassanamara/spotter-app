import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/dates.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../data/cardio_history_providers.dart';
import '../data/cardio_plan_repository.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_zones.dart';
import '../domain/session_text.dart';
import '../domain/plan_models.dart';

/// Phase outline for the whole plan, then a week-by-week calendar with each session's why.
class CardioPlanScreen extends ConsumerWidget {
  const CardioPlanScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(cardioPlanProvider);
    final now = dateOnly(ref.watch(clockProvider)());
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cardio plan'),
        actions: [
          IconButton(
            key: const ValueKey('plan-edit'),
            tooltip: 'Edit questionnaire',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.push(Routes.cardioSetup),
          ),
        ],
      ),
      body: plan == null
          ? Center(
              child: FilledButton(
                onPressed: () => context.push(Routes.cardioSetup),
                child: const Text('Set up your cardio plan'),
              ),
            )
          : _PlanBody(plan: plan, now: now),
    );
  }
}

class _PlanBody extends StatelessWidget {
  const _PlanBody({required this.plan, required this.now});
  final CardioPlan plan;
  final DateTime now;

  int get _currentWeek {
    final d = now.difference(plan.start).inDays;
    return d < 0 ? 1 : (d ~/ 7 + 1).clamp(1, plan.weeks.length);
  }

  @override
  Widget build(BuildContext context) {
    final cur = _currentWeek;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(
          plan.title,
          key: const ValueKey('plan-title'),
          style: AppType.titleL,
        ),
        const SizedBox(height: 4),
        Text(
          'Starting level ${plan.startLevel} · starts ${DateFormat.MMMd().format(plan.start)}',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        for (final n in plan.notes.take(plan.notes.length - 1))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              '• $n',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        const SectionHeader('Phases'),
        GameCard(
          key: const ValueKey('plan-phases'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final p in plan.phases)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p.name} · ${p.weeks == 1 ? 'week ${p.firstWeek}' : 'weeks ${p.firstWeek}–${p.lastWeek}'}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: cur >= p.firstWeek && cur <= p.lastWeek
                              ? AppColors.primary
                              : AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        p.purpose,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              Text(
                plan.notes.last,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
        const SectionHeader('Week by week'),
        for (final w in plan.weeks)
          _WeekCard(plan: plan, week: w, expanded: w.index == cur),
      ],
    );
  }
}

class _WeekCard extends StatelessWidget {
  const _WeekCard({
    required this.plan,
    required this.week,
    required this.expanded,
  });
  final CardioPlan plan;
  final PlanWeek week;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final start = plan.weekStart(week.index);
    final byOffset = {for (final s in week.sessions) s.dayOffset: s};
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: EdgeInsets.zero,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('plan-week-${week.index}'),
            initiallyExpanded: expanded,
            tilePadding: const EdgeInsets.symmetric(horizontal: 16),
            title: Text(
              'Week ${week.index} · ${week.phase}${week.isEasy ? ' · easy week' : ''}',
              key: ValueKey('plan-week-${week.index}'),
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Text(
              '${DateFormat.MMMd().format(start)} · ${week.sessions.length} sessions · ${week.minutes} min · load ${week.load.round()}',
              style: const TextStyle(fontSize: 12),
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            children: [
              Row(
                children: [
                  for (var d = 0; d < 7; d++)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: byOffset[d] == null
                              ? Colors.transparent
                              : (byOffset[d]!.isHard
                                        ? AppColors.warning
                                        : AppColors.primary)
                                    .withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.outline),
                        ),
                        child: Column(
                          children: [
                            Text(
                              DateFormat.E()
                                  .format(
                                    DateTime(
                                      start.year,
                                      start.month,
                                      start.day + d,
                                    ),
                                  )
                                  .substring(0, 2),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Icon(
                              byOffset[d] == null
                                  ? Icons.remove
                                  : (byOffset[d]!.isHard
                                        ? Icons.bolt_rounded
                                        : Icons.directions_run_rounded),
                              size: 16,
                              color: byOffset[d] == null
                                  ? AppColors.textTertiary
                                  : AppColors.textPrimary,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              if (week.note != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    week.note!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              for (final (i, s) in week.sessions.indexed)
                _SessionTile(
                  plan: plan,
                  session: s,
                  keyId: 'plan-session-${week.index}-$i',
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SessionTile extends ConsumerWidget {
  const _SessionTile({required this.plan, required this.session, required this.keyId});
  final CardioPlan plan;
  final PlannedSession session;
  final String keyId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = session;
    final snap = ref.watch(cardioSnapshotProvider).value;
    final settings = ref.watch(currentCardioSettingsProvider);
    final zones = snap == null ? null : zonesFor(snap, settings, s.modality);
    final zm = s.zoneMinutes.entries.toList()..sort((a, b) => a.key.compareTo(b.key));
    // A finished session shows the face it was rated with.
    final done = (ref.watch(finishedCardioRecordsProvider).value ?? const []).where((r) => r.row.planKey == s.key).lastOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: AppColors.surfaceHigh,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: ValueKey(keyId),
            tilePadding: const EdgeInsets.symmetric(horizontal: 12),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: Text('${DateFormat('EEE d MMM').format(plan.dateOf(s))} · ${sessionTitle(s)}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
            subtitle: Text('${s.modality.label} · ${s.shortWhy}', key: ValueKey('$keyId-short'), style: const TextStyle(fontSize: 12)),
            trailing: done == null ? null : Text(done.rating?.emoji ?? '✓', key: ValueKey('plan-rating-${s.key}'), style: const TextStyle(fontSize: 24)),
            children: [
              Text(sessionInstruction(s), key: ValueKey('$keyId-what'), style: const TextStyle(fontSize: 14)),
              const SizedBox(height: 6),
              if (zones != null) Text('How hard: ${howHard(s, zones)}', style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 6),
              if (done != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    key: ValueKey('plan-done-${s.key}'),
                    onTap: () => context.push(Routes.cardioDetails(done.row.id)),
                    child: Text('Done · ${done.rating == null ? 'not rated' : '${done.rating!.emoji} ${done.rating!.label}'} · tap for details', style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.primary)),
                  ),
                ),
              Text('Why', style: AppType.label.copyWith(color: AppColors.textSecondary)),
              Text(s.why, key: ValueKey('$keyId-why'), style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 8),
              Text('Details: ${sessionStructure(s)}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Text('Zone minutes: ${zm.map((e) => 'Z${e.key} ${e.value.toStringAsFixed(e.value % 1 == 0 ? 0 : 1)}').join(' · ')} · load ${s.load.round()}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ],
          ),
        ),
      ),
    );
  }
}
