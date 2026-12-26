import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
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
    final tiles = <_Tile>[
      _Tile(
        keyName: 'vo2',
        label: 'VO2 max',
        value: vo2?.latest == null ? null : vo2!.latest!.toStringAsFixed(1),
        unit: 'ml/kg/min',
        trend: vo2,
        upIsGood: true,
        rating: vo2Pct == null ? null : vo2Rating(vo2Pct),
        extra: vo2Pct == null ? null : '${vo2Pct.round()}th percentile',
      ),
      _Tile(
        keyName: 'rhr',
        label: 'Resting heart rate',
        value: rhr?.latest == null ? null : '${rhr!.latest!.round()}',
        unit: 'bpm',
        trend: rhr,
        upIsGood: false,
        rating: rhr?.latest == null ? null : restingHrRating(rhr!.latest!, age: snap?.age, sex: snap?.sex),
      ),
      _Tile(
        keyName: 'hrv',
        label: 'Heart rate variability',
        value: hrv?.latest == null ? null : '${hrv!.latest!.round()}',
        unit: 'ms',
        trend: hrv,
        upIsGood: true,
        rating: hrv?.latest == null ? null : hrvRating(hrv!.latest!, rmssd: ref.watch(healthSourceProvider).hrvIsRmssd),
      ),
      _Tile(
        keyName: 'hrr',
        label: 'Heart rate recovery',
        value: hrr?.latest == null ? null : '${hrr!.latest!.round()}',
        unit: 'bpm in 1 min',
        trend: hrr,
        upIsGood: true,
        rating: hrr?.latest == null ? null : hrRecoveryRating(hrr!.latest!),
      ),
    ];
    final known = [for (final x in tiles) if (x.value != null) x];
    final missing = [for (final x in tiles) if (x.value == null) x.keyName];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Rows(children: [
        ...known,
        if (z2 > 0)
          PlainRow(
            key: const ValueKey('stat-z2'),
            title: 'Easy cardio this month',
            detail: 'Zone 2: you could still hold a conversation',
            trailing: RollingText('${z2.toStringAsFixed(1)} h', align: TextAlign.end, style: AppType.number),
          ),
      ]),
      if (missing.isNotEmpty)
        Padding(
          key: const ValueKey('heart-missing'),
          padding: const EdgeInsets.only(top: 12),
          child: Text(_how(missing), style: AppType.bodyS.copyWith(color: AppColors.textSecondary, height: 1.4)),
        ),
    ]);
  }

  /// Where the numbers that are not there yet come from.
  static String _how(List<String> missing) {
    if (missing.length == 4) return 'Your watch measures your heart as you wear it. The numbers show up here by themselves.';
    return [
      if (missing.contains('vo2')) 'VO2 max comes from an outdoor walk or run with your watch.',
      if (missing.contains('hrr')) 'Heart rate recovery comes from the minute after a workout.',
      if (missing.contains('rhr') || missing.contains('hrv')) 'Resting numbers come from wearing your watch at night.',
    ].join(' ');
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.keyName, required this.label, required this.value, required this.unit, required this.trend, required this.upIsGood, required this.rating, this.extra});
  final String keyName, label, unit;
  final String? value, extra;
  final BodyTrend? trend;
  final bool upIsGood;
  final FitnessRating? rating;

  @override
  Widget build(BuildContext context) {
    final arrow = trend == null || trend!.arrow == 0
        ? Icon(Icons.trending_flat_rounded, size: 18, color: AppColors.textSecondary)
        : Icon(trend!.arrow > 0 ? Icons.trending_up_rounded : Icons.trending_down_rounded, size: 18, color: (trend!.arrow > 0) == upIsGood ? AppColors.green : AppColors.warning);
    return PlainRow(
      key: ValueKey('stat-$keyName'),
      title: label,
      below: rating == null && extra == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text.rich(
                TextSpan(children: [
                  if (rating != null) TextSpan(text: rating!.sentence, style: TextStyle(color: rating!.good ? AppColors.green : AppColors.warning)),
                  if (extra != null) TextSpan(text: rating == null ? extra : ', $extra'),
                ]),
                key: ValueKey('stat-$keyName-rating'),
                style: AppType.bodyS.copyWith(color: AppColors.textSecondary),
              ),
            ),
      trailing: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
        arrow,
        const SizedBox(width: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          RollingText(value ?? '', align: TextAlign.end, style: AppType.number),
          Text(unit, style: AppType.caption.copyWith(color: AppColors.textSecondary)),
        ]),
      ]),
    );
  }
}
