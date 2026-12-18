import 'ranks.dart';

/// A new latest weigh-in (manual or from Apple Health) and what it does to the overall rank.
class WeightRankChange {
  const WeightRankChange({required this.fromKg, required this.toKg, required this.before, required this.after});

  final double fromKg;
  final double toKg;

  /// Overall rank at [fromKg] / [toKg]; null when there is no overall rank yet.
  final RankScore? before;
  final RankScore? after;

  double get deltaKg => toKg - fromKg;

  /// RR gained (+) or lost (−): 100 RR is one division.
  int get deltaRr => before == null || after == null ? 0 : ((after!.value - before!.value) * 100).round();

  bool get labelChanged => before?.label != after?.label;
}

/// Smallest move that counts as a change (scales report to 0.1 kg).
const double weightChangeEpsilon = 0.05;

/// The weigh-in that should raise the popup: a different latest entry whose weight actually moved. The first reading (app start,
/// [prev] null) is only the baseline, and an older back-filled sample doesn't change the latest so it never gets here.
({double fromKg, double toKg})? detectWeightChange({required ({int id, double kg})? prev, required ({int id, double kg})? next}) {
  if (prev == null || next == null || prev.id == next.id) return null;
  if ((next.kg - prev.kg).abs() < weightChangeEpsilon) return null;
  return (fromKg: prev.kg, toKg: next.kg);
}

/// The overall rank at both weights, from the same counted sets (see [RankSummary.atBodyweight]).
WeightRankChange weightRankChange(RankSummary ranks, {required double fromKg, required double toKg}) => WeightRankChange(
      fromKg: fromKg,
      toKg: toKg,
      before: ranks.atBodyweight(fromKg).overall,
      after: ranks.atBodyweight(toKg).overall,
    );
