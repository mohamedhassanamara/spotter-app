import 'dart:math' as math;

import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart';
/// A deterministic persona for tests and screenshots.
class FakeCardioHealthSource implements CardioHealthSource {
  FakeCardioHealthSource({
    this.profileValue = const CardioProfile(),
    this.vo2 = 38,
    this.rhr = 62,
    this.workoutList = const [],
    this.hrr,
    this.hrSource,
    this.vo2Samples,
    this.healthWorkouts = const [],
    this.askStateValue = HealthAskState.asked,
  });
  final CardioProfile profileValue;
  final double? vo2;
  final double? rhr;
  final double? hrr;
  final List<CardioWorkout> workoutList;

  /// Explicit VO2 max samples (tests: sparse, old, none); overrides the flat series.
  final List<TimedValue>? vo2Samples;
  final List<HealthWorkout> healthWorkouts;
  final HealthAskState askStateValue;
  int requestCount = 0;

  /// Synthetic heart rate for a window (tests, debug); empty by default.
  final List<HrSample> Function(DateTime from, DateTime to)? hrSource;

  @override
  Future<bool> requestPermissions() async {
    requestCount++;
    return true;
  }

  @override
  Future<HealthAskState> askState() async => askStateValue;

  @override
  Future<TimedValue?> latestVo2Max() async {
    final all = vo2Samples ?? _flat(vo2, DateTime.now().subtract(const Duration(days: 60)), DateTime.now(), everyDays: 7);
    if (all.isEmpty) return null;
    return ([...all]..sort((a, b) => a.from.compareTo(b.from))).last;
  }

  @override
  Future<List<HealthWorkout>> allWorkouts(DateTime from, DateTime to) async => [
        for (final w in healthWorkouts)
          if (!w.start.isBefore(from) && !w.start.isAfter(to)) w,
      ];

  @override
  Future<CardioProfile> profile() async => profileValue;

  List<TimedValue> _flat(double? v, DateTime from, DateTime to, {int everyDays = 1}) {
    if (v == null) return const [];
    final out = <TimedValue>[];
    for (var d = DateTime(from.year, from.month, from.day); !d.isAfter(to); d = d.add(Duration(days: everyDays))) {
      final t = DateTime(d.year, d.month, d.day, 8);
      if (!t.isBefore(from) && !t.isAfter(to)) out.add(TimedValue(t, t, v + math.sin(d.day.toDouble()) * 0.4));
    }
    return out;
  }

  @override
  Future<List<TimedValue>> vo2Max(DateTime from, DateTime to) async =>
      vo2Samples == null ? _flat(vo2, from, to, everyDays: 7) : [for (final v in vo2Samples!) if (!v.from.isBefore(from) && !v.from.isAfter(to)) v];
  @override
  Future<List<TimedValue>> restingHr(DateTime from, DateTime to) async => _flat(rhr, from, to);
  @override
  Future<List<TimedValue>> walkingHrAverage(DateTime from, DateTime to) async => _flat(rhr == null ? null : rhr! + 30, from, to);
  @override
  Future<List<TimedValue>> hrRecovery1Min(DateTime from, DateTime to) async => _flat(hrr, from, to, everyDays: 14);
  @override
  Future<List<CardioWorkout>> workouts(DateTime from, DateTime to, {bool withHr = false}) async => [
        for (final w in workoutList)
          if (!w.start.isBefore(from) && !w.start.isAfter(to)) w,
      ];

  @override
  Future<List<HrSample>> heartRateSamples(DateTime from, DateTime to) async => hrSource?.call(from, to) ?? const [];
}
