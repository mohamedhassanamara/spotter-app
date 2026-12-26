import '../../../core/domain/units.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/training.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/trend_chart.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../../coach/domain/suggestion_engine.dart';

class _BestSet {
  const _BestSet(this.set, this.date, this.sessionId, this.e1rm);
  final LoggedSet set;
  final DateTime date;
  final int sessionId;
  final double e1rm;
}

/// The numbers behind one exercise: working sessions, best sets by e1RM, the e1RM series.
class _ExerciseNumbers {
  _ExerciseNumbers(this.logs, double bw) {
    for (final l in logs) {
      totalVolume += l.volume;
      final e = l.bestE1rm(bodyweight: bw, validOnly: true);
      if (e > 0) points.add((l.date, e));
      for (final s in l.workingSets) {
        if (s.isValidForRecords) best.add(_BestSet(s, l.date, l.sessionId, s.e1rm(bodyweight: bw)));
      }
    }
    best.sort((a, b) => b.e1rm.compareTo(a.e1rm));
  }
  final List<ExerciseSessionLog> logs;
  final points = <(DateTime, double)>[];
  final best = <_BestSet>[];
  var totalVolume = 0.0;
  List<_BestSet> get top => best.take(5).toList();
  int get egoSets => logs.expand((l) => l.workingSets).where((s) => s.isEgoSet).length;
}

Widget _noHistory() => const EmptyState(
      icon: Icons.show_chart_rounded,
      title: 'No history yet',
      message: 'Log this exercise in a workout to see your e1RM trend, best sets and sessions.',
    );

/// Stats tab: bests, the e1RM chart and the best sets.
class ExerciseStatsTab extends ConsumerWidget {
  const ExerciseStatsTab({super.key, required this.exerciseId});
  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bwIds = ref.watch(bodyweightLoadedIdsProvider).value ?? const <String>{};
    final bw = bwIds.contains(exerciseId) ? (ref.watch(latestBodyWeightProvider).value?.kg ?? 0) : 0.0;
    return AsyncBody(
      value: ref.watch(historyProvider),
      builder: (h) {
        final logs = h.logsFor(exerciseId).where((l) => l.hasWorkingSets).toList();
        if (logs.isEmpty) return _noHistory();
        final n = _ExerciseNumbers(logs, bw);
        final top = n.top;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          children: [
            AppCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: StatTile(
                      label: 'Best e1RM',
                      value: top.isEmpty ? '—' : '${formatKg1(top.first.e1rm)} $unitLabel',
                      icon: Icons.emoji_events_rounded,
                      color: AppColors.warning,
                    ),
                  ),
                  Expanded(child: StatTile(label: 'Sessions', value: '${logs.length}', icon: Icons.event_repeat_rounded)),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: StatTile(
                      label: 'Best set',
                      value: top.isEmpty ? '—' : '${formatKg(top.first.set.weight)}×${top.first.set.reps}',
                      icon: Icons.star_rounded,
                    ),
                  ),
                  Expanded(child: StatTile(label: 'Volume', value: formatVolume(n.totalVolume), icon: Icons.stacked_bar_chart_rounded)),
                ]),
                if (bw > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text('e1RM includes your bodyweight (${formatKg(bw)} $unitLabel).', style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
                  ),
              ]),
            ),
            const SectionHeader('Estimated 1RM'),
            AppCard(
              padding: const EdgeInsets.fromLTRB(6, 16, 14, 10),
              child: SizedBox(height: 290, child: _E1rmChart(points: n.points)),
            ),
            if (n.egoSets > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  '${n.egoSets} ego set${n.egoSets == 1 ? '' : 's'} (heavier than suggested and more than 1 rep below the range) excluded from the chart, PRs and ranks.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
            const SectionHeader('Best sets'),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: Column(children: [
                for (var i = 0; i < top.length; i++)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: i == 0 ? AppColors.warning.withValues(alpha: 0.2) : AppColors.surfaceHigh,
                      child: Text('${i + 1}', style: TextStyle(fontWeight: FontWeight.w800, color: i == 0 ? AppColors.warning : AppColors.textSecondary)),
                    ),
                    title: Text(
                      '${formatKg(top[i].set.weight)} $unitLabel × ${top[i].set.reps}${top[i].set.rpe == null ? '' : ' @ ${formatRpe(top[i].set.rpe!)}'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(DateFormat('EEE d MMM y').format(top[i].date)),
                    trailing: Text('${formatKg1(top[i].e1rm)} $unitLabel', style: const TextStyle(fontWeight: FontWeight.w800)),
                    onTap: () => context.push(Routes.session(top[i].sessionId)),
                  ),
              ]),
            ),
          ],
        );
      },
    );
  }
}

/// History tab: every session of the exercise, newest first.
class ExerciseSessionsTab extends ConsumerWidget {
  const ExerciseSessionsTab({super.key, required this.exerciseId});
  final String exerciseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fmt = DateFormat('d MMM');
    return AsyncBody(
      value: ref.watch(historyProvider),
      builder: (h) {
        final logs = h.logsFor(exerciseId).where((l) => l.hasWorkingSets).toList();
        if (logs.isEmpty) return _noHistory();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          children: [
            for (final l in logs.reversed)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  onTap: () => context.push(Routes.session(l.sessionId)),
                  child: Row(children: [
                    SizedBox(width: 64, child: Text(fmt.format(l.date), style: TextStyle(color: AppColors.textSecondary, fontWeight: FontWeight.w600))),
                    Expanded(
                      child: Text(l.workingSets.map((s) => '${formatKg(s.weight)}×${s.reps}').join(', '), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    if (l.hasBadOverrides)
                      Tooltip(
                        message: 'Contains override sets',
                        child: Icon(Icons.warning_amber_rounded, color: l.hasEgoOverrides ? AppColors.danger : AppColors.warning),
                      ),
                    Icon(Icons.chevron_right_rounded, color: AppColors.textSecondary),
                  ]),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The e1RM of each session on the app's chart: a headline (the latest value and how far it has come since the first
/// session shown), then the line; tap or scrub to read any session.
class _E1rmChart extends StatelessWidget {
  const _E1rmChart({required this.points});
  final List<(DateTime, double)> points;

  /// A "nice" step for about four grid lines over [span].
  static double _step(double span) {
    final raw = span / 4;
    final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
    for (final m in [1.0, 2.0, 2.5, 5.0, 10.0]) {
      if (raw <= m * mag) return m * mag;
    }
    return 10 * mag;
  }

  @override
  Widget build(BuildContext context) {
    if (points.isEmpty) {
      return Center(child: Text('No valid sets yet', style: TextStyle(color: AppColors.textSecondary)));
    }
    final origin = points.first.$1;
    double x(DateTime d) => d.difference(origin).inHours / 24;
    final ys = [for (final p in points) double.parse(p.$2.toStringAsFixed(1))];
    final lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    final pad = math.max(2.0, (hi - lo) * 0.15);
    final minY = (lo - pad).floorToDouble(), maxY = (hi + pad).ceilToDouble();
    final spanX = math.max(1.0, x(points.last.$1));
    final fmt = DateFormat('d MMM'), long = DateFormat('EEE d MMM y');
    final step = _step(maxY - minY);
    final change = ys.last - ys.first;
    final up = change >= 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 0, 0, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(ys.last.toStringAsFixed(1), style: AppType.displayL.copyWith(fontSize: 30)),
          const SizedBox(width: 4),
          Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(unitLabel, style: AppType.bodyS.copyWith(color: AppColors.textSecondary))),
          const Spacer(),
          if (points.length > 1)
            Container(
              key: const ValueKey('e1rm-change'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: (up ? AppColors.primary : AppColors.warning).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.pill)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(up ? Icons.north_east_rounded : Icons.south_east_rounded, size: 14, color: up ? AppColors.primary : AppColors.warning),
                const SizedBox(width: 4),
                Text('${up ? '+' : '−'}${formatKg1(change.abs())} $unitLabel since ${fmt.format(points.first.$1)}',
                    style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: up ? AppColors.primary : AppColors.warning, fontFeatures: AppType.tabular)),
              ]),
            ),
        ]),
      ),
      Expanded(
        child: TrendChart(
          plotKey: const ValueKey('e1rm-plot'),
          tooltipKey: const ValueKey('e1rm-tooltip'),
          points: [for (var i = 0; i < points.length; i++) TrendPoint(x(points[i].$1), ys[i])],
          minY: minY,
          maxY: maxY,
          spanX: spanX,
          labelColumn: 44,
          tooltipSize: const Size(150, 54),
          yTicks: [
            for (var v = (minY / step).ceil() * step; v <= maxY + 0.001; v += step) TrendTick(v, v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1)),
          ],
          xTicks: [
            for (final f in points.length > 2 ? const [0.0, 0.5, 1.0] : const [0.0, 1.0]) TrendTick(spanX * f, fmt.format(origin.add(Duration(hours: (spanX * f * 24).round())))),
          ],
          tooltipBuilder: (context, i) => Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('${formatKg1(ys[i])} $unitLabel', style: AppType.number.copyWith(fontSize: 16)),
            Text(long.format(points[i].$1), style: AppType.caption.copyWith(color: AppColors.textSecondary)),
          ]),
        ),
      ),
    ]);
  }
}
