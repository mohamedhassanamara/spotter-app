import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/domain/dates.dart';
import '../../../core/ui/ui.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/skeleton.dart';
import '../../../core/ui/trend_chart.dart';
import '../../../core/widgets/common.dart';
import '../../ranks/domain/rank_history.dart';
import '../../ranks/domain/rank_progress.dart';
import '../../ranks/presentation/chart_parts.dart';
import '../../ranks/presentation/region_rows.dart' show RrChange;
import '../data/cardio_engine_providers.dart';
import '../domain/engine_rank.dart';
import 'engine_orb.dart';
import '../../../core/platform/platform_words.dart';

/// The Engine over time: the same chart as the strength rank's, with the Engine's own levels. Tap or scrub to read any day.
class EngineHistoryCard extends ConsumerStatefulWidget {
  const EngineHistoryCard({super.key});

  @override
  ConsumerState<EngineHistoryCard> createState() => _EngineHistoryCardState();
}

class _EngineHistoryCardState extends ConsumerState<EngineHistoryCard> {
  var _range = EvolutionRange.all;

  static const _label = 44.0, _axis = 26.0, _inset = 16.0;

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
        loading: () => SkeletonBox(height: 114 + chartHeight(context), radius: 14),
        error: (e, _) => Text('Could not build the Engine history: $e'),
        data: (all) {
          final w = windowSamples(all, _range, now);
          final line = w.samples;
          final ups = {for (final e in rankUpDays(all, top: engineApex).entries) if (!e.key.isBefore(w.start)) e.key: e.value};
          final best = line.isEmpty ? null : engineRankAt(line.map((p) => p.value).reduce(math.max));
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('Engine over time', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title)),
              RangeMenu(name: 'engine', range: _range, onChanged: (r) => setState(() => _range = r)),
            ]),
            const SizedBox(height: 12),
            SizedBox(
              height: chartHeight(context),
              child: Swap(id: line.length < 2, fill: true, child: line.length < 2
                  ? Center(child: Text(all.isEmpty ? 'The chart fills in as ${PlatformWords.health} records your VO2 max.' : 'Not enough readings in this range yet.', key: const ValueKey('engine-empty'), textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: AppColors.textSecondary)))
                  : _chart(line, w.start, now, ups)),
            ),
            Reveal(
              child: line.length < 2
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: ChartFact(label: 'Change', child: Align(alignment: Alignment.centerLeft, child: RrChange(line.last.value - line.first.value, key: const ValueKey('engine-change'), unit: '°')))),
                        Expanded(
                          child: ChartFact(
                            label: 'Level-ups',
                            // The same diamond as on the line: this is its legend.
                            lead: Transform.rotate(angle: math.pi / 4, child: Container(width: 8, height: 8, color: ups.isEmpty ? AppColors.textTertiary : engineColor(engineRankAt(line.last.value).tier))),
                            child: ChartValue('${ups.values.fold(0, (a, b) => a + b)}'),
                          ),
                        ),
                        Expanded(child: ChartFact(label: 'Highest', child: ChartValue(best!.name))),
                      ]),
                    ),
            ),
          ]);
        },
      )),
    );
  }

  Widget _chart(List<EvolutionSample> line, DateTime start, DateTime now, Map<DateTime, int> ups) {
    double x(DateTime d) => d.difference(start).inHours / 24;
    final values = [for (final s in line) s.value];
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    // From the level under the line to just over the next one, never less than two; Supernova has no next one.
    final apex = values.last >= engineApex;
    final next = (values.last + 1e-9).floorToDouble() + 1;
    var minY = apex && lo >= engineApex ? engineApex - 1 : lo.floorToDouble();
    final maxY = math.max(hi, apex ? hi : next) + 0.35;
    if (maxY - minY < 2) minY = math.max(0, minY - 1);
    final span = maxY - minY, steps = span <= 9;
    Color at(double v) => engineColor(engineRankAt(v).tier);
    String name(double v) {
      final r = engineRankAt(v);
      return r.level == null ? r.tier.short : '${r.tier.short} ${r.levelLabel}';
    }

    final spanX = math.max(1.0, _range == EvolutionRange.all ? x(line.last.date) : x(now));
    final fmt = DateFormat('d MMM yy');
    // The same chart as the strength rank: a line per level, a tint per tier, the line in the color of the tier it is crossing.
    return TrendChart(
      plotKey: const ValueKey('engine-plot'),
      tooltipKey: const ValueKey('engine-tooltip'),
      points: [for (final p in line) TrendPoint(x(p.date), p.value)],
      minY: minY,
      maxY: maxY,
      spanX: spanX,
      labelColumn: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(_label),
      axisHeight: _axis,
      inset: _inset,
      accent: AppColors.warning,
      bands: [
        for (final t in EngineTier.values)
          if (t.index * 3.0 + 3 > minY && t.index * 3.0 < maxY) TrendBand(from: math.max(minY, t.index * 3.0), to: math.min(maxY, t.index * 3.0 + 3), color: engineColor(t), label: ''),
      ],
      xTicks: chartDates(_range, start, spanX),
      yTicks: [
        for (var v = minY; v < maxY; v++)
          // Supernova is one long step.
          if (v <= engineApex) ...[
            if (steps || v % 3 == 0) TrendTick(v, name(v), color: at(v)),
            if (span <= 4 && v < engineApex && v + 0.5 < maxY) TrendTick(v + 0.5, ''),
          ],
      ],
      goal: apex ? null : TrendGoal(at: next, label: engineRankAt(next).name, color: at(next)),
      marks: [
        for (final (i, p) in line.indexed)
          if (ups[p.date] case final n?) TrendMark(i, at(p.value), big: engineRankAt(p.value).tier != engineRankAt(math.max(0, math.min(p.value, engineApex).floorToDouble() - n + 0.5)).tier),
      ],
      tooltipBuilder: (context, i) {
        final rank = engineRankAt(line[i].value);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(fmt.format(line[i].date), style: AppType.caption.copyWith(color: AppColors.textSecondary)),
          Text(rank.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(color: engineColor(rank.tier), fontWeight: FontWeight.w800, fontSize: 13)),
          Text('${rank.heat.round()}° / 100°', style: AppType.caption.copyWith(color: AppColors.textSecondary)),
        ]);
      },
    );
  }
}
