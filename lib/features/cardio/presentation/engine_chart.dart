import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/common.dart';
import '../../ranks/domain/rank_history.dart';
import '../data/cardio_engine_providers.dart';
import '../domain/engine_rank.dart';
import 'engine_orb.dart';

/// The Engine over time: Week / Month / 3 Months / Year / All, tap a point to inspect it (same behaviour as the strength chart).
class EngineHistoryCard extends ConsumerStatefulWidget {
  const EngineHistoryCard({super.key});

  @override
  ConsumerState<EngineHistoryCard> createState() => _EngineHistoryCardState();
}

class _EngineHistoryCardState extends ConsumerState<EngineHistoryCard> {
  var _range = EvolutionRange.all;
  int? _selected;

  static const _label = 56.0, _axis = 24.0, _inset = 20.0;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(engineHistoryProvider);
    final now = ref.watch(clockProvider)();
    return GameCard(
      key: const ValueKey('engine-history'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: async.when(
        loading: () => const SizedBox(height: 200, child: Center(child: CircularProgressIndicator())),
        error: (e, _) => Text('Could not build the Engine history: $e'),
        data: (all) {
          final w = windowSamples(all, _range, now);
          final line = w.samples;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('ENGINE OVER TIME', style: AppType.label.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Row(children: [
              for (final r in EvolutionRange.values)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: InkWell(
                      key: ValueKey('engine-range-${r.name}'),
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => setState(() {
                        _range = r;
                        _selected = null;
                      }),
                      child: Container(
                        height: 30,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: _range == r ? AppColors.surfaceTop : null, borderRadius: BorderRadius.circular(8), border: Border.all(color: _range == r ? AppColors.warning : AppColors.outline)),
                        child: FittedBox(fit: BoxFit.scaleDown, child: Text(r.label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: _range == r ? AppColors.textPrimary : AppColors.textSecondary))),
                      ),
                    ),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            SizedBox(
              height: 220,
              child: line.length < 2
                  ? Center(child: Text(all.isEmpty ? 'The chart fills in as Apple Health records your VO2 max.' : 'Not enough readings in this range yet.', key: const ValueKey('engine-empty'), textAlign: TextAlign.center, style: AppType.bodyS.copyWith(color: AppColors.textSecondary)))
                  : _chart(line, w.start, now),
            ),
          ]);
        },
      ),
    );
  }

  Widget _chart(List<EvolutionSample> line, DateTime start, DateTime now) {
    double x(DateTime d) => d.difference(start).inHours / 24;
    final values = [for (final s in line) s.value];
    final minY = (values.reduce(math.min) / 3).floorToDouble() * 3;
    var maxY = ((values.reduce(math.max) + 0.01) / 3).ceilToDouble() * 3;
    if (maxY - minY < 6) maxY = minY + 6;
    final spanX = math.max(1.0, _range == EvolutionRange.all ? x(line.last.date) : x(now));
    final spots = [for (final p in line) FlSpot(x(p.date), p.value)];
    final sel = _selected != null && _selected! < spots.length ? _selected : null;
    final fmt = DateFormat('d MMM yy');
    return LayoutBuilder(builder: (context, box) {
      final wd = box.maxWidth, ht = box.maxHeight;
      final plotW = math.max(1.0, wd - _label);
      final inset = _inset * spanX / math.max(1.0, plotW - 2 * _inset);
      final minX = -inset, maxX = spanX + inset;
      Offset px(FlSpot s) => Offset(_label + (s.x - minX) / (maxX - minX) * plotW, (1 - (s.y - minY) / (maxY - minY)) * (ht - _axis));
      void tap(Offset p) {
        if (p.dx < _label - _inset || p.dy > ht - _axis + 8) return setState(() => _selected = null);
        var best = 0;
        var bd = double.infinity;
        for (var i = 0; i < spots.length; i++) {
          final d = (px(spots[i]).dx - p.dx).abs();
          if (d < bd) {
            bd = d;
            best = i;
          }
        }
        setState(() => _selected = best);
      }

      Widget? tip;
      if (sel != null) {
        final at = px(spots[sel]);
        final rank = engineRankFromPercentile(_percentile(line[sel].value));
        tip = Positioned(
          left: (at.dx - 75).clamp(0.0, math.max(0.0, wd - 150)).toDouble(),
          top: at.dy - 86 >= 0 ? at.dy - 86 : math.min(at.dy + 12, ht - 72),
          width: 150,
          height: 72,
          child: Container(
            key: const ValueKey('engine-tooltip'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(color: AppColors.surfaceHigh, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.outline)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
              Text(fmt.format(line[sel].date), style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              Text(rank.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              Text('${rank.heat.round()}° / 100°', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            ]),
          ),
        );
      }
      return Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: GestureDetector(
            key: const ValueKey('engine-plot'),
            behavior: HitTestBehavior.opaque,
            onTapUp: (d) => tap(d.localPosition),
            child: LineChart(LineChartData(
              minX: minX,
              maxX: maxX,
              minY: minY,
              maxY: maxY,
              rangeAnnotations: RangeAnnotations(horizontalRangeAnnotations: [
                for (final t in EngineTier.values)
                  if (t.index * 3.0 + 3 > minY && t.index * 3.0 < maxY) HorizontalRangeAnnotation(y1: math.max(minY, t.index * 3.0), y2: math.min(maxY, t.index * 3.0 + 3), color: engineColor(t).withValues(alpha: 0.14)),
              ]),
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: _label,
                    interval: 3,
                    getTitlesWidget: (v, meta) {
                      final i = (v / 3).round();
                      if ((v - i * 3).abs() > 0.01 || i < 0 || i > 6) return const SizedBox.shrink();
                      return Padding(padding: const EdgeInsets.only(right: 6), child: Align(alignment: Alignment.centerRight, child: Text(EngineTier.values[i].label, style: TextStyle(color: engineColor(EngineTier.values[i]), fontSize: 11, fontWeight: FontWeight.w800))));
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: _axis,
                    interval: math.max(1.0, spanX / 3),
                    minIncluded: false,
                    maxIncluded: false,
                    getTitlesWidget: (v, meta) => Padding(padding: const EdgeInsets.only(top: 6), child: Text(DateFormat(spanX > 400 ? 'MMM yy' : 'd MMM').format(start.add(Duration(hours: (v * 24).round()))), style: const TextStyle(color: AppColors.textSecondary, fontSize: 11))),
                  ),
                ),
              ),
              lineTouchData: const LineTouchData(enabled: false),
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: spots.length > 2,
                  preventCurveOverShooting: true,
                  color: Colors.white,
                  barWidth: 3,
                  dotData: FlDotData(show: true, getDotPainter: (s, _, b, i) => i == sel ? FlDotCirclePainter(radius: 6, color: Colors.white, strokeWidth: 3, strokeColor: AppColors.warning) : FlDotCirclePainter(radius: spots.length <= 30 ? 3 : 0, color: Colors.white, strokeWidth: 0)),
                ),
              ],
            )),
          ),
        ),
        ?tip,
      ]);
    });
  }

  /// Position → percentile (the inverse of the band mapping), for the tooltip's label.
  double _percentile(double pos) {
    final t = (pos ~/ 3).clamp(0, 6);
    final lo = EngineRankConfig.bands[t], hi = EngineRankConfig.bands[t + 1];
    return lo + ((pos - t * 3) / 3).clamp(0.0, 1.0) * (hi - lo);
  }
}
