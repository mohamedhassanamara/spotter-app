import '../../../core/domain/units.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/training.dart';
import '../../../core/ui/ui.dart';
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
      message: 'Log it once and your best sets and your curve appear here.',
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
            // The most you could lift once, today's best guess; then what stands behind it.
            Text(top.isEmpty ? '–' : '${formatKg(top.first.e1rm.roundToDouble())} $unitLabel', style: AppType.displayXL.copyWith(color: AppColors.textPrimary)),
            Text('What you could lift once${bw > 0 ? ', your bodyweight included' : ''}', style: AppType.body.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 20),
            SizedBox(height: 290, child: _E1rmChart(points: n.points)),
            const SizedBox(height: 12),
            Text('${logs.length} workout${logs.length == 1 ? '' : 's'}, ${formatVolume(n.totalVolume)} lifted in all', style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
            if (n.egoSets > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  '${n.egoSets} set${n.egoSets == 1 ? ' was' : 's were'} too heavy to count: you got more than one rep below the plan.',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              ),
            const SectionHeader('Best sets'),
            Rows(children: [
              for (final b in top)
                PlainRow(
                  onTap: () => context.push(Routes.session(b.sessionId)),
                  title: '${formatKg(b.set.weight)} $unitLabel × ${b.set.reps}',
                  detail: DateFormat('d MMMM y').format(b.date),
                  trailing: Text('${formatKg(b.e1rm.roundToDouble())} $unitLabel', style: AppType.number.copyWith(fontSize: 22, color: AppColors.textSecondary)),
                  chevron: true,
                ),
            ]),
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
    return AsyncBody(
      value: ref.watch(historyProvider),
      builder: (h) {
        final logs = h.logsFor(exerciseId).where((l) => l.hasWorkingSets).toList();
        if (logs.isEmpty) return _noHistory();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
          children: [
            Rows(children: [
              for (final l in logs.reversed)
                PlainRow(
                  onTap: () => context.push(Routes.session(l.sessionId)),
                  title: l.workingSets.map((s) => '${formatKg(s.weight)} × ${s.reps}').join(', '),
                  detail: DateFormat('EEEE d MMMM').format(l.date),
                  trailing: l.hasBadOverrides
                      ? Tooltip(message: 'Heavier than the plan', child: Icon(Icons.warning_amber_rounded, size: 20, color: l.hasEgoOverrides ? AppColors.danger : AppColors.warning))
                      : null,
                  chevron: true,
                ),
            ]),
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
    // (In the unit on screen: everything from here on is a number to show.)
    final ys = [for (final p in points) double.parse((Units.lb ? p.$2 / Units.kgPerLb : p.$2).toStringAsFixed(1))];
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
        padding: const EdgeInsets.fromLTRB(0, 0, 0, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('Now ${ys.last.toStringAsFixed(1)} $unitLabel', style: AppType.title),
          const Spacer(),
          if (points.length > 1)
            Container(
              key: const ValueKey('e1rm-change'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(color: (up ? AppColors.primary : AppColors.warning).withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.pill)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(up ? Icons.north_east_rounded : Icons.south_east_rounded, size: 14, color: up ? AppColors.primary : AppColors.warning),
                const SizedBox(width: 4),
                Text('${up ? '+' : '−'}${change.abs().toStringAsFixed(1)} $unitLabel since ${fmt.format(points.first.$1)}',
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
            Text('${ys[i].toStringAsFixed(1)} $unitLabel', style: AppType.number.copyWith(fontSize: 16)),
            Text(long.format(points[i].$1), style: AppType.caption.copyWith(color: AppColors.textSecondary)),
          ]),
        ),
      ),
    ]);
  }
}
