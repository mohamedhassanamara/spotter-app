import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/dates.dart';
import '../../../app_providers.dart' show healthSourceProvider;
import '../../../core/providers.dart';
import '../../ranks/domain/rank_history.dart' show EvolutionSample;
import '../domain/engine_rank.dart';
import '../domain/vo2_norms.dart';
import 'cardio_providers.dart';

/// The Engine rank now: the VO2 max percentile for age and sex.
final engineRankProvider = Provider.autoDispose<EngineRank?>((ref) {
  final pct = ref.watch(cardioSnapshotProvider).value?.vo2Percentile;
  if (pct == null) return null;
  return engineRankFromPercentile(pct);
});

/// The highest rank ever reached (the rank itself may drop quietly when VO2 max drops).
final enginePeakProvider = Provider.autoDispose<EngineRank?>((ref) {
  final cur = ref.watch(engineRankProvider);
  final stored = ref.watch(cardioSettingsProvider).value?.enginePeakPosition;
  if (cur == null && stored == null) return null;
  final pos = [?cur?.position, ?stored].reduce((a, b) => a > b ? a : b);
  return engineRankFromPercentile(_percentileOfPosition(pos));
});

// The inverse of the band mapping (position → percentile).
double _percentileOfPosition(double pos) {
  final t = (pos ~/ 3).clamp(0, 6);
  final lo = EngineRankConfig.bands[t], hi = EngineRankConfig.bands[t + 1];
  return lo + ((pos - t * 3) / 3).clamp(0.0, 1.0) * (hi - lo);
}

/// The Engine over time, from the VO2 max readings (percentile for the age on that day).
final engineHistoryProvider = FutureProvider<List<EvolutionSample>>((ref) async {
  final snap = await ref.watch(cardioSnapshotProvider.future);
  final now = ref.watch(clockProvider)();
  final dob = snap.age;
  final sex = snap.sex;
  if (dob == null || sex == null) return const [];
  final samples = await ref.watch(cardioHealthSourceProvider).vo2Max(DateTime(2000), now);
  final byDay = <DateTime, double>{};
  for (final s in samples) {
    byDay[dateOnly(s.from)] = s.value;
  }
  final days = byDay.keys.toList()..sort();
  return [
    for (final d in days)
      (date: d, value: engineRankFromPercentile(vo2Percentile(vo2: byDay[d]!, age: snap.age!, sex: sex)).position),
  ];
});

/// What changed in the body numbers: arrow direction (+1 up, −1 down, 0 flat) over about a month.
class BodyTrend {
  const BodyTrend(this.latest, this.delta);
  final double? latest;
  final double? delta;
  int get arrow => delta == null ? 0 : delta! > 0.2 ? 1 : delta! < -0.2 ? -1 : 0;
}

final vo2TrendProvider = FutureProvider<BodyTrend>((ref) async {
  final now = ref.watch(clockProvider)();
  final s = await ref.watch(cardioHealthSourceProvider).vo2Max(now.subtract(const Duration(days: 60)), now);
  if (s.isEmpty) return const BodyTrend(null, null);
  final old = s.where((x) => x.from.isBefore(now.subtract(const Duration(days: 21)))).lastOrNull ?? s.first;
  return BodyTrend(s.last.value, s.last.value - old.value);
});

final rhrTrendProvider = FutureProvider<BodyTrend>((ref) async {
  final now = ref.watch(clockProvider)();
  final s = await ref.watch(cardioHealthSourceProvider).restingHr(now.subtract(const Duration(days: 60)), now);
  if (s.isEmpty) return const BodyTrend(null, null);
  double mean(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;
  final recent = [for (final x in s) if (x.from.isAfter(now.subtract(const Duration(days: 7)))) x.value];
  final before = [for (final x in s) if (x.from.isBefore(now.subtract(const Duration(days: 21)))) x.value];
  if (recent.isEmpty || before.isEmpty) return BodyTrend(s.last.value, null);
  return BodyTrend(mean(recent), mean(recent) - mean(before));
});

/// HRV (SDNN on iPhone, RMSSD on Android) over about a month: the last 7 days against the days before the last 21, from the Health source the readiness score uses.
final hrvTrendProvider = FutureProvider<BodyTrend>((ref) async {
  final now = ref.watch(clockProvider)();
  final s = await ref.watch(healthSourceProvider).hrv(now.subtract(const Duration(days: 60)), now);
  if (s.isEmpty) return const BodyTrend(null, null);
  double mean(Iterable<double> v) => v.reduce((a, b) => a + b) / v.length;
  final recent = [for (final x in s) if (x.from.isAfter(now.subtract(const Duration(days: 7)))) x.value];
  final before = [for (final x in s) if (x.from.isBefore(now.subtract(const Duration(days: 21)))) x.value];
  final latest = recent.isEmpty ? s.last.value : mean(recent);
  return BodyTrend(latest, before.isEmpty || recent.isEmpty ? null : mean(recent) - mean(before));
});

/// One-minute heart-rate recovery: the newest reading and its change against the one before.
final hrRecoveryTrendProvider = FutureProvider<BodyTrend>((ref) async {
  final now = ref.watch(clockProvider)();
  final s = await ref.watch(cardioHealthSourceProvider).hrRecovery1Min(now.subtract(const Duration(days: 120)), now);
  if (s.isEmpty) return const BodyTrend(null, null);
  return BodyTrend(s.last.value, s.length < 2 ? null : s.last.value - s[s.length - 2].value);
});
