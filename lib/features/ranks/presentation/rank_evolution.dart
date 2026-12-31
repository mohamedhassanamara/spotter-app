import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';
import '../domain/rank_history.dart';
import '../domain/rank_progress.dart';
import '../domain/ranks.dart';
import 'chart_parts.dart';
import 'rank_badge.dart';
import 'region_rows.dart';

/// What the chart follows: the overall rank, a body region or one muscle.
sealed class EvolutionSeries {
  const EvolutionSeries();
  String get label;
  String get id;
  RankScore? at(RankPoint p);

  /// Where it stands now.
  RankScore? now(RankSummary s);
}

class OverallSeries extends EvolutionSeries {
  const OverallSeries();
  @override
  String get label => 'Overall';
  @override
  String get id => 'overall';
  @override
  RankScore? at(RankPoint p) => p.overall;
  @override
  RankScore? now(RankSummary s) => s.overall;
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
  @override
  RankScore? now(RankSummary s) => s.regions[region]?.score;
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
  @override
  RankScore? now(RankSummary s) => s.muscles[muscle]?.score;
}

/// The y range [low, high) of one tier in points, for the background bands.
(double, double) tierBand(Tier t) {
  if (t == Tier.immortal) return (RankScore.apexPoints, RankScore.apexPoints + 3);
  return (t.index * 3.0, t.index * 3.0 + 3);
}

/// The top of Progress → Ranks: the rank itself (overall, a region or one muscle), how far the next one is, and the way it came:
/// the line over the tiers with every rank-up marked and the next rank as a dashed goal.
class RankEvolutionCard extends ConsumerStatefulWidget {
  const RankEvolutionCard({super.key, required this.summary});
  final RankSummary summary;

  @override
  ConsumerState<RankEvolutionCard> createState() => _RankEvolutionCardState();
}

class _RankEvolutionCardState extends ConsumerState<RankEvolutionCard> {
  EvolutionSeries _series = const OverallSeries();
  EvolutionRange _range = EvolutionRange.threeMonths;

  /// The region whose muscles are offered: the chosen one, or the chosen muscle's.
  BodyRegion? get _region => switch (_series) { OverallSeries() => null, RegionSeries(:final region) => region, MuscleSeries(:final muscle) => muscle.region };

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(rankEvolutionProvider);
    final score = _series.now(widget.summary);
    final color = score == null ? AppColors.textSecondary : tierColor(score.tier);
    return GameCard(
      key: const ValueKey('rank-evolution'),
      accent: score == null ? null : color,
      glow: score != null,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _head(score, color),
        const SizedBox(height: 14),
        Swap(
          id: async.hasValue,
          child: async.when(
            // New numbers take the place of the old ones: never back to the loading box.
            skipLoadingOnReload: true,
            loading: () => SkeletonBox(height: 114 + chartHeight(context), radius: 14),
            error: (e, _) => Text('Could not build the rank history: $e'),
            data: (points) => _history(points, score, color),
          ),
        ),
        const SizedBox(height: 12),
        _picker(),
      ]),
    );
  }

  /// Badge, rank, RR and what is left to the next rank.
  Widget _head(RankScore? s, Color color) => Row(children: [
        Tilt(child: Swap(id: s?.label ?? 'unranked', sized: false, alignment: Alignment.center, child: RankBadge(score: s, size: BadgeSize.medium, width: 84))),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: RollingText('${_series.label} rank'.toUpperCase(), textKey: const ValueKey('evolution-series'), style: AppType.label.copyWith(color: AppColors.textSecondary))),
              // The whole ladder: every tier and what it takes.
              Pressable(
                key: const ValueKey('open-ladder'),
                onTap: () => context.push(Routes.ladder),
                semanticLabel: 'The ladder: every tier and what it takes',
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 0, 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text('Ladder', style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: AppColors.primary)),
                    Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.primary),
                  ]),
                ),
              ),
            ]),
            RollingText(s?.label ?? 'Unranked', textKey: const ValueKey('evolution-now'), style: AppType.displayL.copyWith(fontSize: 28, color: s == null ? AppColors.textSecondary : AppColors.ink(color))),
            const SizedBox(height: 8),
            if (s == null)
              Text('Log ranked lifts to place on the ladder.', style: AppType.bodyS.copyWith(color: AppColors.textSecondary))
            else ...[
              RrBar(progress: s.divisionProgress, color: color, tier: s.tier, rr: s.rr),
              const SizedBox(height: 4),
              Text(s.nextLabel == null ? 'Top of the ladder' : '${100 - s.rr} RR to ${s.nextLabel}', style: AppType.bodyS.copyWith(color: AppColors.textSecondary, fontFeatures: AppType.tabular)),
            ],
          ]),
        ),
      ]);

  Widget _history(List<RankPoint> points, RankScore? score, Color color) {
    final full = [for (final p in points) if (_series.at(p) case final s?) (date: dateOnly(p.date), value: s.value)];
    // Whole days: measured from this very second, the line moved a little on every rebuild and the chart played its change again.
    final now = dateOnly(ref.watch(clockProvider)());
    final window = windowSamples(full, _range, now);
    final line = window.samples;
    final ups = {for (final e in rankUpDays(full).entries) if (!e.key.isBefore(window.start)) e.key: e.value};
    final best = line.isEmpty ? null : RankScore(line.map((p) => p.value).reduce(math.max));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: Text('Rank over time', maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title)),
        RangeMenu(name: 'evolution', range: _range, onChanged: (r) => setState(() => _range = r)),
      ]),
      const SizedBox(height: 12),
      SizedBox(
        // The chart is what the card is for: a good third of the screen.
        height: chartHeight(context),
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
              : _Chart(line: line, range: _range, start: window.start, end: now, ups: ups),
        ),
      ),
      Reveal(
        child: line.length < 2
            ? null
            : Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: ChartFact(label: 'Change', child: Align(alignment: Alignment.centerLeft, child: RrChange(line.last.value - line.first.value, key: const ValueKey('evolution-change'))))),
                  Expanded(
                    child: ChartFact(
                      label: 'Rank-ups',
                      // The same diamond as on the line: this is its legend.
                      lead: Transform.rotate(angle: math.pi / 4, child: Container(width: 8, height: 8, color: ups.isEmpty ? AppColors.textTertiary : color)),
                      child: ChartValue('${ups.values.fold(0, (a, b) => a + b)}'),
                    ),
                  ),
                  Expanded(child: ChartFact(label: 'Highest', child: ChartValue(best!.label))),
                ]),
              ),
      ),
    ]);
  }

  Widget _chip(EvolutionSeries s) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: Builder(builder: (context) => SChip(
          key: ValueKey('evolution-${s.id}'),
          label: Text(s.label),
          selected: _series.id == s.id || (s is RegionSeries && s.region == _region),
          onSelected: (_) {
            setState(() => _series = s);
            // A chip that was half cut off slides in, with its neighbours in sight. Only its own row moves.
            final row = Scrollable.of(context), chip = context.findRenderObject();
            if (chip != null) row.position.ensureVisible(chip, alignment: 0.5, duration: motion(context, Motion.medium), curve: Motion.standard);
          },
        )),
      );

  /// Overall and the six regions; the chosen region's muscles unfold under it.
  Widget _picker() {
    Widget row(List<Widget> chips, {Key? key}) => SizedBox(key: key, height: 40, width: double.infinity, child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: chips)));
    final region = _region;
    return Column(children: [
      row([_chip(const OverallSeries()), for (final r in BodyRegion.values) _chip(RegionSeries(r))]),
      SExpand(
        open: region != null,
        child: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: region == null ? const SizedBox(height: 40) : Swap(id: region, child: row(key: const ValueKey('evolution-muscles'), [for (final m in region.muscles) _chip(MuscleSeries(m))])),
        ),
      ),
    ]);
  }
}

/// Left label column: the short names, "D2".
const double _labelColumn = 34;
const double _axisHeight = 26;

/// Space kept free on both sides of the plot so the first and last points, their rings and their date labels stay visible and tappable
/// (a tap snaps to the nearest point across the plot's full height, so each point's target is at least 44 pt wide unless neighbours are closer).
const double _plotInset = 16;

/// "D2": the division at [points] in two characters, for the chart's side.
String shortRank(double points) {
  final s = RankScore(points);
  return s.isApex ? 'IM' : '${s.tier.label[0]}${s.divisionLabel}';
}

/// The rank over time on the app's own chart ([TrendChart]): a line per division with its short name, a tint per tier, the line in the color of the tier it is crossing,
/// tap or scrub to read any point.
class _Chart extends StatelessWidget {
  const _Chart({required this.line, required this.range, required this.start, required this.end, required this.ups});
  final List<EvolutionSample> line;
  final EvolutionRange range;
  final DateTime start;
  final DateTime end;

  /// Days of a rank-up and how many divisions each gained.
  final Map<DateTime, int> ups;

  @override
  Widget build(BuildContext context) {
    final origin = start;
    double x(DateTime d) => d.difference(origin).inHours / 24;
    final values = [for (final s in line) s.value];
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    // As close as it gets: from the division under the line to just over the next one, which is always in sight. Never less than two
    // divisions, so that an ordinary week isn't a cliff.
    final next = (values.last + 1e-9).floorToDouble() + 1;
    final apex = values.last >= RankScore.apexPoints;
    var minY = lo.floorToDouble();
    final maxY = math.max(hi, apex ? hi : next) + 0.35;
    if (maxY - minY < 2) minY = math.max(0, minY - 1);
    final spanX = math.max(1.0, range == EvolutionRange.all ? x(line.last.date) : x(end));
    // A long climb has more divisions than there is room for names: then only the tiers are named. A short one gets the halves too.
    final span = maxY - minY, steps = span <= 9;
    Color at(double v) => tierColor(RankScore(v).tier);
    final fmt = DateFormat('d MMM yy');
    return TrendChart(
      plotKey: const ValueKey('evolution-plot'),
      tooltipKey: const ValueKey('evolution-tooltip'),
      points: [for (final p in line) TrendPoint(x(p.date), p.value)],
      minY: minY,
      maxY: maxY,
      spanX: spanX,
      labelColumn: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3).scale(_labelColumn),
      axisHeight: _axisHeight,
      inset: _plotInset,
      bands: [
        for (final t in Tier.values)
          if (tierBand(t).$2 > minY && tierBand(t).$1 < maxY)
            TrendBand(from: math.max(minY, tierBand(t).$1), to: math.min(maxY, tierBand(t).$2), color: tierColor(t), label: ''),
      ],
      xTicks: chartDates(range, origin, spanX),
      yTicks: [
        for (var v = minY; v < maxY; v++) ...[
          if (steps || v % 3 == 0) TrendTick(v, shortRank(v), color: at(v)),
          if (span <= 4 && v + 0.5 < maxY) TrendTick(v + 0.5, ''),
        ],
      ],
      goal: apex ? null : TrendGoal(at: next, label: RankScore(next).label, color: at(next)),
      marks: [
        for (final (i, p) in line.indexed)
          if (ups[p.date] case final n?) TrendMark(i, at(p.value), big: RankScore(p.value).tier != RankScore(p.value.floorToDouble() - n + 0.5).tier),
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
