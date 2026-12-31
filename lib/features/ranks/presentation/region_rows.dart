import 'package:flutter/material.dart';

import '../../../core/domain/muscles.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../core/widgets/game_ui.dart';
import '../domain/rank_history.dart';
import '../domain/ranks.dart';
import 'anatomy_graph.dart';
import 'rank_badge.dart';

/// A small still badge that cross-fades to the next one when the rank it shows changes (the "What if" slider, a new weigh-in).
class LiveBadge extends StatelessWidget {
  const LiveBadge({super.key, required this.score, required this.width});
  final RankScore? score;
  final double width;

  @override
  Widget build(BuildContext context) => Swap(
        id: score?.label ?? 'unranked',
        sized: false,
        alignment: Alignment.center,
        child: RankBadge(score: score, size: BadgeSize.small, width: width, animate: false),
      );
}

/// "+62 RR": how far a rank has moved. Green up, amber down, grey when it stayed.
class RrChange extends StatelessWidget {
  const RrChange(this.points, {super.key, this.pill = false, this.unit = ' RR'});

  /// In divisions (1 = 100 RR).
  final double points;
  final bool pill;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final rr = (points * 100).round();
    final c = rr == 0 ? AppColors.textSecondary : (rr > 0 ? AppColors.primary : AppColors.warning);
    final row = Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(rr == 0 ? Icons.east_rounded : (rr > 0 ? Icons.north_east_rounded : Icons.south_east_rounded), size: 13, color: c),
      const SizedBox(width: 3),
      Flexible(child: RollingText('${rr > 0 ? '+' : (rr < 0 ? '−' : '')}${rr.abs()}$unit', style: AppType.caption.copyWith(fontWeight: FontWeight.w700, color: c, fontFeatures: AppType.tabular))),
    ]);
    if (!pill) return row;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(Radii.pill)),
      child: row,
    );
  }
}

/// The six body regions in one card: badge, rank, how far it is to the next one and, with [past], how far it has moved since.
/// A region opens to its muscles.
class RegionRows extends StatefulWidget {
  const RegionRows({super.key, required this.summary, required this.onMuscle, this.past, this.open});
  final RankSummary summary;
  final ValueChanged<Muscle> onMuscle;

  /// The ranks to compare with (a month ago).
  final RankPoint? past;

  /// Set to open a region from outside (a tap on the balance chart).
  final ValueNotifier<BodyRegion?>? open;

  @override
  State<RegionRows> createState() => _RegionRowsState();
}

class _RegionRowsState extends State<RegionRows> {
  late final ValueNotifier<BodyRegion?> _own = ValueNotifier(null);
  ValueNotifier<BodyRegion?> get _open => widget.open ?? _own;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _open,
        builder: (context, open, _) => Column(children: [
          for (final (i, r) in BodyRegion.values.indexed) ...[
            if (i > 0) Divider(height: 1, thickness: 1, color: AppColors.outline),
            _RegionRow(
              region: widget.summary.regions[r]!,
              summary: widget.summary,
              past: widget.past,
              open: open == r,
              onTap: () => _open.value = open == r ? null : r,
              onMuscle: widget.onMuscle,
            ),
          ],
        ]),
      );
}

class _RegionRow extends StatelessWidget {
  const _RegionRow({required this.region, required this.summary, required this.past, required this.open, required this.onTap, required this.onMuscle});
  final RegionRank region;
  final RankSummary summary;
  final RankPoint? past;
  final bool open;
  final VoidCallback onTap;
  final ValueChanged<Muscle> onMuscle;

  @override
  Widget build(BuildContext context) {
    final r = region;
    final s = r.score, before = past?.regions[r.region];
    final color = s == null ? AppColors.textTertiary : tierColor(s.tier);
    return Column(children: [
      InkWell(
        key: ValueKey('region-${r.region.name}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(children: [
            LiveBadge(score: s, width: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(r.region.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(fontSize: 16))),
                  if (s != null && before != null) RrChange(s.value - before.value),
                ]),
                const SizedBox(height: 2),
                Row(children: [
                  Flexible(
                    child: RollingText(s == null ? 'Unranked' : '${s.label} · ${s.rr} RR', style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w700, color: color)),
                  ),
                  if (r.ranked < r.total) ...[
                    const SizedBox(width: 8),
                    Text('${r.ranked}/${r.total} ranked', maxLines: 1, style: AppType.caption.copyWith(color: AppColors.textTertiary)),
                  ],
                ]),
                const SizedBox(height: 7),
                RrBar(progress: s?.divisionProgress ?? 0, color: color, height: 6),
              ]),
            ),
            const SizedBox(width: 6),
            TurnChevron(open: open, color: AppColors.textSecondary),
          ]),
        ),
      ),
      SExpand(
        open: open,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(children: [for (final m in r.region.muscles) _MuscleRow(muscle: m, summary: summary, onTap: () => onMuscle(m))]),
        ),
      ),
    ]);
  }
}

/// One muscle: thumbnail with the muscle highlighted, badge, division and RR.
class _MuscleRow extends StatelessWidget {
  const _MuscleRow({required this.muscle, required this.summary, required this.onTap});
  final Muscle muscle;
  final RankSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = summary.muscles[muscle]?.score;
    final color = s == null ? AppColors.textTertiary : tierColor(s.tier);
    final hints = summary.unrankedHints[muscle] ?? const [];
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          MuscleThumbnail(muscle: muscle, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Text(muscle.label, style: AppType.body.copyWith(fontWeight: FontWeight.w700))),
                RollingText(s == null ? 'Unranked' : '${s.label} · ${s.rr} RR', align: TextAlign.end, style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w700, color: color)),
              ]),
              const SizedBox(height: 4),
              if (s != null)
                RrBar(progress: s.divisionProgress, color: color, tier: s.tier, height: 6)
              else
                Text(
                  hints.isEmpty ? 'None of your exercises trains it as a main muscle' : 'Try ${hints.take(2).map((h) => h.name).join(' or ')}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppType.bodyS.copyWith(fontSize: 12, color: AppColors.textSecondary),
                ),
            ]),
          ),
          const SizedBox(width: 8),
          LiveBadge(score: s, width: 34),
        ]),
      ),
    );
  }
}
