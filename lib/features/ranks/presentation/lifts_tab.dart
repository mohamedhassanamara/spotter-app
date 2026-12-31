import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/game_ui.dart';
import '../../../router.dart';
import '../domain/lift_trend.dart';

/// Up is the app's color, down is amber; steady and the rest stay quiet. Always with an icon or a word: never the color alone.
Color directionColor(LiftDirection d) => switch (d) {
      LiftDirection.up => AppColors.primary,
      LiftDirection.down => AppColors.warning,
      LiftDirection.steady => AppColors.textSecondary,
      LiftDirection.fresh => AppColors.volumeLow,
      LiftDirection.resting => AppColors.textTertiary,
    };

IconData directionIcon(LiftDirection d) => switch (d) {
      LiftDirection.up => Icons.north_east_rounded,
      LiftDirection.down => Icons.south_east_rounded,
      LiftDirection.steady => Icons.east_rounded,
      LiftDirection.fresh => Icons.fiber_new_rounded,
      LiftDirection.resting => Icons.pause_rounded,
    };

/// Progress → Lifts: which lifts are going up, which stand still, which slip; then each of them with its line.
class LiftsTab extends ConsumerStatefulWidget {
  const LiftsTab({super.key});

  @override
  ConsumerState<LiftsTab> createState() => _LiftsTabState();
}

class _LiftsTabState extends ConsumerState<LiftsTab> {
  LiftDirection? _only;

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider).value ?? const {};
    final bwIds = ref.watch(bodyweightLoadedIdsProvider).value ?? const <String>{};
    final bw = ref.watch(latestBodyWeightProvider).value?.kg ?? 0;
    final now = ref.watch(clockProvider)();
    return AsyncBody(
      value: ref.watch(historyProvider),
      builder: (history) {
        final items = <_LiftItem>[];
        history.logsByExercise.forEach((id, logs) {
          final withSets = logs.where((l) => l.hasWorkingSets).toList();
          if (withSets.isEmpty) return;
          final load = bwIds.contains(id) ? bw : 0.0;
          final points = [for (final l in withSets) (l.date, l.bestE1rm(bodyweight: load, validOnly: true))];
          items.add(_LiftItem(id: id, name: catalog[id]?.name ?? id, last: withSets.last.date, sessions: withSets.length, points: [for (final p in points) p.$2], trend: liftTrend(points, now)));
        });
        items.sort((a, b) => b.last.compareTo(a.last));
        if (items.isEmpty) {
          return const EmptyState(icon: Icons.show_chart_rounded, title: 'No lifts yet', message: 'Finish a workout and each exercise gets its own e1RM chart here.');
        }
        final counts = {for (final d in LiftDirection.values) d: items.where((i) => i.trend.direction == d).length};
        final only = _only != null && counts[_only]! > 0 ? _only : null;
        final shown = [for (final i in items) if (only == null || i.trend.direction == only) i];
        return ListView.builder(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
          itemCount: shown.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: _Directions(counts: counts, only: only, onOnly: (d) => setState(() => _only = d == only ? null : d)),
              );
            }
            final it = shown[i - 1];
            return Padding(key: ValueKey('lift-row-${it.id}'), padding: const EdgeInsets.only(bottom: 8), child: Entrance(index: i, child: _LiftCard(item: it, index: i)));
          },
        );
      },
    );
  }
}

/// One bar for all lifts, cut into the directions they are heading; the legend under it filters the list.
class _Directions extends StatelessWidget {
  const _Directions({required this.counts, required this.only, required this.onOnly});
  final Map<LiftDirection, int> counts;
  final LiftDirection? only;
  final ValueChanged<LiftDirection> onOnly;

  @override
  Widget build(BuildContext context) {
    final there = [for (final d in LiftDirection.values) if (counts[d]! > 0) d];
    final compared = counts[LiftDirection.up]! + counts[LiftDirection.steady]! + counts[LiftDirection.down]!;
    return GameCard(
      key: const ValueKey('lift-directions'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          compared == 0 ? 'Your trends start here' : '${counts[LiftDirection.up]} of $compared lifts going up',
          style: AppType.title,
        ),
        const SizedBox(height: 2),
        Text(
          compared == 0 ? 'Train a lift in two different months to see where it is heading.' : 'Best e1RM of the last 4 weeks against the 4 weeks before',
          style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        Row(children: [
          for (final (i, d) in there.indexed) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(
              flex: counts[d]!,
              child: AnimatedContainer(
                duration: motion(context, Motion.fast),
                height: 12,
                decoration: BoxDecoration(color: directionColor(d).withValues(alpha: only == null || only == d ? 1 : 0.25), borderRadius: BorderRadius.circular(4)),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 4, children: [
          for (final d in there)
            InkWell(
              key: ValueKey('direction-${d.name}'),
              borderRadius: BorderRadius.circular(Radii.chip),
              onTap: () => onOnly(d),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(directionIcon(d), size: 16, color: directionColor(d)),
                  const SizedBox(width: 5),
                  Text('${counts[d]} ', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                  Text(d.label.toLowerCase(), style: AppType.bodyS.copyWith(color: only == d ? AppColors.textPrimary : AppColors.textSecondary, fontWeight: only == d ? FontWeight.w700 : null)),
                ]),
              ),
            ),
        ]),
      ]),
    );
  }
}

class _LiftCard extends StatelessWidget {
  const _LiftCard({required this.item, required this.index});
  final _LiftItem item;
  final int index;

  @override
  Widget build(BuildContext context) {
    final it = item, t = it.trend, c = directionColor(t.direction);
    final change = t.change;
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      onTap: () => context.push(Routes.exerciseHistory(it.id)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(it.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              '${DateFormat('d MMM').format(it.last)} · ${it.sessions} session${it.sessions == 1 ? '' : 's'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppType.caption.copyWith(fontSize: 13, color: AppColors.textSecondary),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        // The trend draws itself when the card first appears.
        SizedBox(
          width: 72,
          height: 38,
          child: DrawIn(
            delay: Duration(milliseconds: 30 * index.clamp(0, 8)),
            builder: (_, p) => CustomPaint(painter: SparklinePainter(it.points.length > 12 ? it.points.sublist(it.points.length - 12) : it.points, color: c, progress: p)),
          ),
        ),
        const SizedBox(width: 12),
        // The number the line is about, and where it is heading.
        SizedBox(
          width: MediaQuery.textScalerOf(context).scale(66),
          child: Column(crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min, children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text.rich(TextSpan(children: [
                TextSpan(text: t.now.toStringAsFixed(1), style: AppType.number.copyWith(fontSize: 18)),
                TextSpan(text: ' kg', style: AppType.caption.copyWith(fontSize: 11, color: AppColors.textTertiary)),
              ])),
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (change != null) ...[Icon(directionIcon(t.direction), size: 13, color: c), const SizedBox(width: 2)],
                Text(
                  change == null ? t.direction.label : (change.abs() < 0.0005 ? '0%' : '${change > 0 ? '+' : '−'}${(change.abs() * 100).toStringAsFixed(1)}%'),
                  style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: c, fontFeatures: AppType.tabular),
                ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _LiftItem {
  const _LiftItem({required this.id, required this.name, required this.last, required this.sessions, required this.points, required this.trend});
  final String id;
  final String name;
  final DateTime last;
  final int sessions;
  final List<double> points;
  final LiftTrend trend;
}
