import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/game_ui.dart';
import '../data/cardio_engine_providers.dart';
import '../data/cardio_providers.dart';
import '../data/imported_providers.dart';
import '../domain/fitness_ratings.dart';

/// The Fitness snapshot: VO2 max, resting heart rate, HRV and heart-rate recovery, each with its trend and a plain-language rating, and the
/// Zone 2 hours of the month. Ratings and their sources: docs/DECISIONS.md.
class FitnessSnapshot extends ConsumerWidget {
  const FitnessSnapshot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final snap = ref.watch(cardioSnapshotProvider).value;
    final vo2 = ref.watch(vo2TrendProvider).value;
    final rhr = ref.watch(rhrTrendProvider).value;
    final hrv = ref.watch(hrvTrendProvider).value;
    final hrr = ref.watch(hrRecoveryTrendProvider).value;
    final z2 = ref.watch(zone2HoursMonthProvider);

    final vo2Pct = snap?.vo2Percentile;
    final tiles = <Widget>[
      _Tile(
        keyName: 'vo2',
        label: 'VO2 max',
        value: vo2?.latest == null ? null : vo2!.latest!.toStringAsFixed(1),
        unit: 'ml/kg/min',
        trend: vo2,
        upIsGood: true,
        rating: vo2Pct == null ? null : vo2Rating(vo2Pct),
        extra: vo2Pct == null ? null : '${vo2Pct.round()}th percentile',
        empty: 'Not in Health yet',
      ),
      _Tile(
        keyName: 'rhr',
        label: 'Resting heart rate',
        value: rhr?.latest == null ? null : '${rhr!.latest!.round()}',
        unit: 'bpm',
        trend: rhr,
        upIsGood: false,
        rating: rhr?.latest == null ? null : restingHrRating(rhr!.latest!, age: snap?.age, sex: snap?.sex),
        empty: 'Not in Health yet',
      ),
      _Tile(
        keyName: 'hrv',
        label: 'HRV',
        value: hrv?.latest == null ? null : '${hrv!.latest!.round()}',
        unit: 'ms',
        trend: hrv,
        upIsGood: true,
        rating: hrv?.latest == null ? null : hrvRating(hrv!.latest!, rmssd: ref.watch(healthSourceProvider).hrvIsRmssd),
        empty: 'Not in Health yet',
      ),
      _Tile(
        keyName: 'hrr',
        label: 'Heart-rate recovery',
        value: hrr?.latest == null ? null : '${hrr!.latest!.round()}',
        unit: 'bpm in 1 min',
        trend: hrr,
        upIsGood: true,
        rating: hrr?.latest == null ? null : hrRecoveryRating(hrr!.latest!),
        empty: 'Not in Health yet',
      ),
    ];
    return Column(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: tiles[0]), const SizedBox(width: 8), Expanded(child: tiles[1])]),
      const SizedBox(height: 8),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: tiles[2]), const SizedBox(width: 8), Expanded(child: tiles[3])]),
      const SizedBox(height: 8),
      GameCard(
        key: const ValueKey('stat-z2'),
        padding: const EdgeInsets.all(12),
        child: Row(children: [
          Expanded(child: Text('Zone 2 hours this month', style: TextStyle(fontSize: 13, color: AppColors.textSecondary))),
          RollingText('${z2.toStringAsFixed(1)} h', align: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        ]),
      ),
    ]);
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.keyName, required this.label, required this.value, required this.unit, required this.trend, required this.upIsGood, required this.rating, required this.empty, this.extra});
  final String keyName, label, unit, empty;
  final String? value, extra;
  final BodyTrend? trend;
  final bool upIsGood;
  final FitnessRating? rating;

  @override
  Widget build(BuildContext context) {
    final arrow = trend == null || trend!.arrow == 0
        ? Icon(Icons.trending_flat_rounded, size: 18, color: AppColors.textSecondary)
        : Icon(trend!.arrow > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded, size: 18, color: (trend!.arrow > 0) == upIsGood ? AppColors.primary : AppColors.warning);
    return GameCard(
      key: ValueKey('stat-$keyName'),
      padding: const EdgeInsets.all(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        const SizedBox(height: 2),
        Swap(id: value == null, child: value == null
          ? Text(empty, style: TextStyle(fontSize: 13, color: AppColors.textTertiary))
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            RollingText(value!, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 22)),
            const SizedBox(width: 4),
            Flexible(child: Text(unit, style: TextStyle(fontSize: 12, color: AppColors.textSecondary))),
            const SizedBox(width: 4),
            arrow,
          ]),
          if (rating != null) Text(rating!.sentence, key: ValueKey('stat-$keyName-rating'), style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: rating!.good ? AppColors.primary : AppColors.warning)),
          if (extra != null) Text(extra!, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ])),
      ]),
    );
  }
}
