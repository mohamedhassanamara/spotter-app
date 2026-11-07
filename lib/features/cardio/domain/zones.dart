import '../../readiness/domain/metrics_aggregator.dart' show TimedValue;
import 'cardio_config.dart';
import 'modality.dart';

class HrZone {
  const HrZone(this.number, this.low, this.high);
  final int number;

  /// Inclusive lower bound and exclusive upper bound in bpm (Z5's upper bound is max HR).
  final int low;
  final int high;

  bool contains(num bpm) => bpm >= low && (bpm < high || (number == 5 && bpm <= high));
  String get label => 'Zone $number';
  String get range => '$low–$high bpm';
}

class HrZones {
  const HrZones(this.zones, {required this.restingHr, required this.maxHr, required this.offsetBpm});
  final List<HrZone> zones;
  final double restingHr;
  final int maxHr;
  final double offsetBpm;

  HrZone zone(int n) => zones[n - 1];

  /// The zone containing [bpm], or null below Zone 1.
  HrZone? zoneOf(num bpm) {
    for (final z in zones) {
      if (z.contains(bpm)) return z;
    }
    return null;
  }

  /// Karvonen: bound = RHR + pct × (maxHR − RHR), shifted down by [offsetBpm].
  factory HrZones.compute({required double restingHr, required int maxHr, double offsetBpm = 0}) {
    final reserve = maxHr - restingHr;
    int bound(int i) => (restingHr + CardioConfig.zoneBounds[i] * reserve - offsetBpm).round();
    return HrZones(
      [for (var i = 0; i < 5; i++) HrZone(i + 1, bound(i), bound(i + 1))],
      restingHr: restingHr,
      maxHr: maxHr,
      offsetBpm: offsetBpm,
    );
  }

  /// Zones for [m]: the indoor bike shifts down, the stair machine and elliptical use running zones.
  factory HrZones.forModality({
    required CardioModality modality,
    required double restingHr,
    required int maxHr,
    double bikeOffsetBpm = CardioConfig.defaultBikeOffsetBpm,
  }) =>
      HrZones.compute(restingHr: restingHr, maxHr: maxHr, offsetBpm: modality == CardioModality.bike ? bikeOffsetBpm : 0);
}

/// Resting HR for the zones: the mean of the samples in the last [CardioConfig.rhrAverageDays] days.
double restingHrForZones(List<TimedValue> samples, DateTime now) {
  final since = now.subtract(const Duration(days: CardioConfig.rhrAverageDays));
  final v = [for (final s in samples) if (!s.from.isBefore(since) && !s.from.isAfter(now)) s.value];
  if (v.isEmpty) return CardioConfig.defaultRestingHr;
  return v.reduce((a, b) => a + b) / v.length;
}

/// Zones are recomputed once a week.
bool zonesNeedRecalc(DateTime? computedAt, DateTime now) =>
    computedAt == null || now.difference(computedAt).inDays >= CardioConfig.zoneRecalcDays;
