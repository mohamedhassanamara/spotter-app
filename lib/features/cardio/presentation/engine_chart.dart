import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/dates.dart';
import '../../../core/ui/ui.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/controls.dart';
import '../../../core/ui/skeleton.dart';
import '../../../core/ui/trend_chart.dart';
import '../../../core/widgets/common.dart';
import '../../ranks/domain/rank_history.dart';
import '../data/cardio_engine_providers.dart';
import '../domain/engine_rank.dart';
import 'engine_orb.dart';
import '../../../core/platform/platform_words.dart';

/// The Engine over time: Week / Month / 3 Months / Year / All, tap a point to inspect it (same behaviour as the strength chart).
class EngineHistoryCard extends ConsumerStatefulWidget {
  const EngineHistoryCard({super.key});

  @override
  ConsumerState<EngineHistoryCard> createState() => _EngineHistoryCardState();
}

class _EngineHistoryCardState extends ConsumerState<EngineHistoryCard> {
  var _range = EvolutionRange.all;

  static const _label = 56.0, _axis = 24.0, _inset = 20.0;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(engineHistoryProvider);
    // Whole days, like the readings: the line stays where it is while the day goes by.
    final now = dateOnly(ref.watch(clockProvider)());
    return GameCard(
      key: const ValueKey('engine-history'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Swap(id: async.hasValue, child: async.when(
        // New numbers take the place of the old ones: never back to the loading box.
        skipLoadingOnReload: true,
        loading: () => const SkeletonBox(height: 296, radius: 14),
        error: (e, _) => Text('Could not build the Engine history: $e'),
        data: (all) {
          final w = windowSamples(all, _range, now);
          final line = w.samples;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ENGINE OVER TIME', style: AppType.label.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            SSegmented<EvolutionRange>(
              segments: [for (final r in EvolutionRange.values) SSegment(r, r.label, key: ValueKey('engine-range-${r.name}'))],
              selected: _range,
              onChanged: (r) => setState(() => _range = r),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              child: Swap(id: line.length < 2, fill: true, child: line.length < 2
                  ? Center(child: Text(all.isEmpty ? 'The chart fills in as ${PlatformWords.health} records your VO2 max.' : 'Not enough readings in this range yet.', key: const ValueKey('engine-empty'), textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: AppColors.textSecondary)))
                  : _chart(line, w.start, now)),
            ),
          ]);
        },
      )),
    );
  }

  Widget _chart(List<EvolutionSample> line, DateTime start, DateTime now) {
    double x(DateTime d) => d.difference(start).inHours / 24;
    final values = [for (final s in line) s.value];
    final minY = (values.reduce(math.min) / 3).floorToDouble() * 3;
    var maxY = ((values.reduce(math.max) + 0.01) / 3).ceilToDouble() * 3;
    if (maxY - minY < 6) maxY = minY + 6;
    final spanX = math.max(1.0, _range == EvolutionRange.all ? x(line.last.date) : x(now));
    final fmt = DateFormat('d MMM yy'), axis = DateFormat(spanX > 400 ? 'MMM yy' : 'd MMM');
    final interval = math.max(1.0, spanX / 3);
    // The same chart as the strength rank: one band per Engine tier, the line in the color of the tier it is crossing.
    return TrendChart(
      plotKey: const ValueKey('engine-plot'),
      tooltipKey: const ValueKey('engine-tooltip'),
      points: [for (final p in line) TrendPoint(x(p.date), p.value)],
      minY: minY,
      maxY: maxY,
      spanX: spanX,
      labelColumn: _label,
      axisHeight: _axis,
      inset: _inset,
      accent: AppColors.warning,
      bands: [
        for (final t in EngineTier.values)
          if (t.index * 3.0 + 3 > minY && t.index * 3.0 < maxY) TrendBand(from: math.max(minY, t.index * 3.0), to: math.min(maxY, t.index * 3.0 + 3), color: engineColor(t), label: t.label),
      ],
      xTicks: [for (var v = interval; v < spanX - interval * 0.05; v += interval) TrendTick(v, axis.format(start.add(Duration(hours: (v * 24).round()))))],
      tooltipBuilder: (context, i) {
        final rank = engineRankFromPercentile(_percentile(line[i].value));
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(fmt.format(line[i].date), style: AppType.caption.copyWith(color: AppColors.textSecondary)),
          Text(rank.name, style: AppType.bodyS.copyWith(fontWeight: FontWeight.w800, fontSize: 13)),
          Text('${rank.heat.round()}° / 100°', style: AppType.caption.copyWith(color: AppColors.textSecondary)),
        ]);
      },
    );
  }

  /// Position → percentile (the inverse of the band mapping), for the tooltip's label.
  double _percentile(double pos) {
    final t = (pos ~/ 3).clamp(0, 6);
    final lo = EngineRankConfig.bands[t], hi = EngineRankConfig.bands[t + 1];
    return lo + ((pos - t * 3) / 3).clamp(0.0, 1.0) * (hi - lo);
  }
}
