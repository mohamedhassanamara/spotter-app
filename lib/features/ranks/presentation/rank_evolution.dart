import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/widgets/common.dart';
import '../domain/rank_history.dart';
import '../domain/ranks.dart';

/// What the chart follows: the overall rank, a body region or one muscle.
sealed class EvolutionSeries {
  const EvolutionSeries();
  String get label;
  String get id;
  RankScore? at(RankPoint p);
}

class OverallSeries extends EvolutionSeries {
  const OverallSeries();
  @override
  String get label => 'Overall';
  @override
  String get id => 'overall';
  @override
  RankScore? at(RankPoint p) => p.overall;
}

class RegionSeries extends EvolutionSeries {
  const RegionSeries(this.region);
  final BodyRegion region;
  @override
  String get label => region.label;
  @override
  String get id => 'region-${region.name}';
  @override
  RankScore? at(RankPoint p) => p.regions[region];
}

class MuscleSeries extends EvolutionSeries {
  const MuscleSeries(this.muscle);
  final Muscle muscle;
  @override
  String get label => muscle.label;
  @override
  String get id => 'muscle-${muscle.name}';
  @override
  RankScore? at(RankPoint p) => p.muscles[muscle];
}

/// The y range [low, high) of one tier in points, for the background bands.
(double, double) tierBand(Tier t) {
  if (t == Tier.immortal) return (RankScore.apexPoints, RankScore.apexPoints + 3);
  return (t.index * 3.0, t.index * 3.0 + 3);
}

/// Progress → Ranks: the rank over time with the tier bands behind it, the imported history included.
/// Pick a region or a muscle to see its own line.
class RankEvolutionCard extends ConsumerStatefulWidget {
  const RankEvolutionCard({super.key});

  @override
  ConsumerState<RankEvolutionCard> createState() => _RankEvolutionCardState();
}

class _RankEvolutionCardState extends ConsumerState<RankEvolutionCard> {
  EvolutionSeries _series = const OverallSeries();
  EvolutionRange _range = EvolutionRange.all;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(rankEvolutionProvider);
    return GameCard(
      key: const ValueKey('rank-evolution'),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Swap(id: async.hasValue, child: async.when(
        // New numbers take the place of the old ones: never back to the loading box.
        skipLoadingOnReload: true,
        loading: () => const SkeletonBox(height: 358, radius: 14),
        error: (e, _) => Text('Could not build the rank history: $e'),
        data: (points) {
          final full = [for (final p in points) if (_series.at(p) != null) (p, _series.at(p)!)];
          // Whole days: measured from this very second, the line moved a little on every rebuild and the chart played its change again.
          final now = dateOnly(ref.watch(clockProvider)());
          final window = windowSamples([for (final (p, s) in full) (date: dateOnly(p.date), value: s.value)], _range, now);
          final line = window.samples;
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('RANK EVOLUTION', style: AppType.label.copyWith(color: AppColors.textSecondary))),
              if (full.isNotEmpty)
                RollingText(full.last.$2.label, align: TextAlign.end, textKey: const ValueKey('evolution-now'), style: AppType.bodyS.copyWith(color: tierColor(full.last.$2.tier), fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 2),
            Row(children: [
              Expanded(child: RollingText(_series.label, textKey: const ValueKey('evolution-series'), style: AppType.title)),
              // How far the line has come over the range shown (100 RR per division, as everywhere else).
              Reveal(axis: Axis.horizontal, child: line.length < 2 ? null :
                Builder(builder: (context) {
                  final rr = ((line.last.value - line.first.value) * 100).round();
                  final up = rr >= 0;
                  final c = rr == 0 ? AppColors.textSecondary : (up ? AppColors.primary : AppColors.warning);
                  return Container(
                    key: const ValueKey('evolution-change'),
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.pill)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon(rr == 0 ? Icons.east_rounded : (up ? Icons.north_east_rounded : Icons.south_east_rounded), size: 13, color: c),
                      const SizedBox(width: 4),
                      RollingText('${up ? '+' : '−'}${rr.abs()} RR', style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: c, fontFeatures: AppType.tabular)),
                    ]),
                  );
                })),
            ]),
            const SizedBox(height: 10),
            _rangePicker(),
            const SizedBox(height: 8),
            SizedBox(
              height: 230,
              // One chart for every line and range: it morphs from one to the next.
              child: Swap(
                id: line.length < 2,
                fill: true,
                child: line.length < 2
                  ? Center(
                      child: Text(
                        _range == EvolutionRange.all ? 'Log a few weeks of ranked lifts to draw this.' : 'Not enough ranked lifts in this range yet.',
                        key: const ValueKey('evolution-empty'),
                        textAlign: TextAlign.center,
                        style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
                      ),
                    )
                  : _Chart(line: line, range: _range, start: window.start, end: now),
              ),
            ),
            const SizedBox(height: 10),
            _picker(),
          ]);
        },
      )),
    );
  }

  /// The app's segmented control: the mint thumb slides to the chosen range.
  Widget _rangePicker() => SSegmented<EvolutionRange>(
        segments: [for (final r in EvolutionRange.values) SSegment(r, r.label, key: ValueKey('evolution-range-${r.name}'))],
        selected: _range,
        onChanged: (r) => setState(() => _range = r),
      );

  Widget _picker() {
    Widget chip(EvolutionSeries s) => Padding(
          padding: const EdgeInsets.only(right: 6),
          child: SChip(
            key: ValueKey('evolution-${s.id}'),
            label: Text(s.label),
            selected: _series.id == s.id,
            onSelected: (_) => setState(() => _series = s),
          ),
        );
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          chip(const OverallSeries()),
          for (final r in BodyRegion.values) chip(RegionSeries(r)),
          for (final m in Muscle.values) chip(MuscleSeries(m)),
        ],
      ),
    );
  }
}

/// Bottom-axis label format and tick spacing (days) for each range.
(DateFormat, double) _axisFor(EvolutionRange r, double spanDays) => switch (r) {
      EvolutionRange.week => (DateFormat('EEE'), 1),
      EvolutionRange.month => (DateFormat('d MMM'), 7),
      EvolutionRange.threeMonths => (DateFormat('d MMM'), 30),
      EvolutionRange.year => (DateFormat('MMM'), 91),
      EvolutionRange.all => (spanDays > 400 ? DateFormat('MMM yy') : DateFormat('d MMM'), math.max(1.0, spanDays / 3)),
    };

/// Left label column: wide enough for the longest tier name ("Platinum", "Olympian") at full length.
const double _labelColumn = 64;
const double _axisHeight = 26;

/// Space kept free on both sides of the plot so the first and last points, their rings and their date labels stay visible and tappable
/// (a tap snaps to the nearest point across the plot's full height, so each point's target is at least 44 pt wide unless neighbours are closer).
const double _plotInset = 24;

/// The rank over time on the app's own chart ([TrendChart]): one band per tier, the line in the color of the tier it is crossing,
/// tap or scrub to read any point.
class _Chart extends StatelessWidget {
  const _Chart({required this.line, required this.range, required this.start, required this.end});
  final List<EvolutionSample> line;
  final EvolutionRange range;
  final DateTime start;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final origin = start;
    double x(DateTime d) => d.difference(origin).inHours / 24;
    final values = [for (final s in line) s.value];
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    // Whole tiers around the line, at least two, so the bands read as a ladder.
    final minY = (lo / 3).floorToDouble() * 3;
    var maxY = ((hi + 0.01) / 3).ceilToDouble() * 3;
    if (maxY - minY < 6) maxY = minY + 6;
    final spanX = math.max(1.0, range == EvolutionRange.all ? x(line.last.date) : x(end));
    final (axisFormat, axisInterval) = _axisFor(range, spanX);
    final fmt = DateFormat('d MMM yy');
    return TrendChart(
      plotKey: const ValueKey('evolution-plot'),
      tooltipKey: const ValueKey('evolution-tooltip'),
      points: [for (final p in line) TrendPoint(x(p.date), p.value)],
      minY: minY,
      maxY: maxY,
      spanX: spanX,
      labelColumn: _labelColumn,
      axisHeight: _axisHeight,
      inset: _plotInset,
      bands: [
        for (final t in Tier.values)
          if (tierBand(t).$2 > minY && tierBand(t).$1 < maxY)
            TrendBand(from: math.max(minY, tierBand(t).$1), to: math.min(maxY, tierBand(t).$2), color: tierColor(t), label: t.label),
      ],
      xTicks: [
        for (var v = axisInterval; v < spanX - axisInterval * 0.05; v += axisInterval) TrendTick(v, axisFormat.format(origin.add(Duration(hours: (v * 24).round())))),
      ],
      tooltipBuilder: (context, i) {
        final score = RankScore(line[i].value);
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(fmt.format(line[i].date), style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textSecondary)),
          Text(score.labelWithRr, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.bodyS.copyWith(color: tierColor(score.tier), fontWeight: FontWeight.w800, fontSize: 13)),
          Text('Score ${score.value.toStringAsFixed(2)}', style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textSecondary)),
        ]);
      },
    );
  }
}
