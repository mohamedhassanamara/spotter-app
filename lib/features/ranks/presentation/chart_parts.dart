import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/ui/ui.dart';
import '../domain/rank_history.dart';

/// What the strength rank's chart and the Engine's have in common, so that they stay the same chart.

/// The chart is what its card is for: a good third of the screen.
double chartHeight(BuildContext context) => (MediaQuery.sizeOf(context).height * 0.37).clamp(250.0, 340.0);

/// The time range as one small button that opens the list.
class RangeMenu extends StatelessWidget {
  const RangeMenu({super.key, required this.name, required this.range, required this.onChanged});

  /// Start of the keys: `<name>-range`, `<name>-range-week`.
  final String name;
  final EvolutionRange range;
  final ValueChanged<EvolutionRange> onChanged;

  static String _name(EvolutionRange r) => r == EvolutionRange.all ? 'All time' : r.label;

  @override
  Widget build(BuildContext context) => PopupMenuButton<EvolutionRange>(
        key: ValueKey('$name-range'),
        tooltip: 'Time range',
        initialValue: range,
        position: PopupMenuPosition.under,
        color: AppColors.surfaceTop,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.control), side: BorderSide(color: AppColors.outlineBright)),
        onSelected: (r) {
          Haptics.select();
          onChanged(r);
        },
        itemBuilder: (_) => [
          for (final r in EvolutionRange.values)
            PopupMenuItem(
              key: ValueKey('$name-range-${r.name}'),
              value: r,
              child: Row(children: [
                Expanded(child: Text(_name(r), style: AppType.body.copyWith(fontWeight: r == range ? FontWeight.w700 : FontWeight.w500))),
                if (r == range) Icon(Icons.check_rounded, size: 18, color: AppColors.primary),
              ]),
            ),
        ],
        // 44 pt to touch, a smaller pill to see.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Center(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 7, 8, 7),
              decoration: BoxDecoration(color: AppColors.surfaceTop, borderRadius: BorderRadius.circular(Radii.pill)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(_name(range), style: AppType.bodyS.copyWith(fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                const SizedBox(width: 2),
                Icon(Icons.expand_more_rounded, size: 20, color: AppColors.textSecondary),
              ]),
            ),
          ),
        ),
      );
}

/// A small number under the chart.
class ChartFact extends StatelessWidget {
  const ChartFact({super.key, required this.label, required this.child, this.lead});
  final String label;
  final Widget child;
  final Widget? lead;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (lead != null) ...[lead!, const SizedBox(width: 6)],
          Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.caption.copyWith(color: AppColors.textTertiary))),
        ]),
        const SizedBox(height: 3),
        SizedBox(height: 22, child: Align(alignment: Alignment.centerLeft, child: child)),
      ]);
}

/// The figure in a [ChartFact].
class ChartValue extends StatelessWidget {
  const ChartValue(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: RollingText(text, style: AppType.bodyS.copyWith(fontFamily: AppType.display, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
      );
}

/// The dates under the chart, from its first day to today.
List<TrendTick> chartDates(EvolutionRange r, DateTime origin, double span) {
  final format = switch (r) {
    EvolutionRange.week => DateFormat('EEE'),
    EvolutionRange.year => DateFormat('MMM yy'),
    EvolutionRange.all when span > 400 => DateFormat('MMM yy'),
    _ => DateFormat('d MMM'),
  };
  final steps = r == EvolutionRange.week ? 7 : math.min(3, math.max(1, span.floor()));
  return [
    for (var i = 0; i <= steps; i++) TrendTick(span * i / steps, i == steps ? 'Today' : format.format(origin.add(Duration(hours: (span * i / steps * 24).round())))),
  ];
}
