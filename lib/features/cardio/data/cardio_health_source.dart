import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../readiness/domain/metrics_aggregator.dart';
import '../domain/max_hr.dart';
import '../domain/vo2_norms.dart';

/// A cardio workout read from Health.
class CardioWorkout {
  const CardioWorkout({required this.id, required this.type, required this.start, required this.end, this.distanceM, this.indoor = false, this.hr = const []});
  final String id;

  /// running, cycling, elliptical, stairs, walking, hiking, other.
  final String type;
  final DateTime start;
  final DateTime end;
  final double? distanceM;
  final bool indoor;
  final List<HrSample> hr;

  double get minutes => end.difference(start).inSeconds / 60;
  WorkoutHr get workoutHr => WorkoutHr(start, hr);
}

/// Any workout in Health (strength, cardio or other), for "Import from Apple Health".
class HealthWorkout {
  const HealthWorkout({required this.id, required this.type, required this.label, required this.kind, required this.start, required this.end, this.avgHr, this.kcal, this.source = ''});
  final String id;

  /// running, cycling, elliptical, stairs, walking, hiking, strength, other.
  final String type;

  /// "Traditional Strength Training", "Running", …
  final String label;

  /// strength | cardio | other
  final String kind;
  final DateTime start;
  final DateTime end;
  final double? avgHr;
  final double? kcal;

  /// Bundle id of the app that wrote it.
  final String source;

  int get minutes => end.difference(start).inMinutes;
  bool get isStrength => kind == 'strength';
  bool get isCardio => kind == 'cardio';
}

/// What the permission system says about the types Spotter reads. Health never says whether a read was granted: "asked" only means the sheet
/// was shown (or is not needed any more).
enum HealthAskState { shouldAsk, asked, unknown }

class CardioProfile {
  const CardioProfile({this.dateOfBirth, this.sex});
  final DateTime? dateOfBirth;
  final BiologicalSex? sex;

  int? ageOn(DateTime now) {
    final d = dateOfBirth;
    if (d == null) return null;
    var a = now.year - d.year;
    if (now.month < d.month || (now.month == d.month && now.day < d.day)) a--;
    return a;
  }
}

/// Cardio-related Health reads (the `health` plugin lacks VO2 max, heart-rate recovery and
/// the profile characteristics, so the real source uses a small native channel: HealthKit on iOS,
/// Health Connect on Android, where walking heart rate, heart-rate recovery and the profile do not exist
/// and come back empty).
abstract interface class CardioHealthSource {
  Future<bool> requestPermissions();
  Future<CardioProfile> profile();
  Future<List<TimedValue>> vo2Max(DateTime from, DateTime to);
  Future<List<TimedValue>> restingHr(DateTime from, DateTime to);
  Future<List<TimedValue>> walkingHrAverage(DateTime from, DateTime to);
  Future<List<TimedValue>> hrRecovery1Min(DateTime from, DateTime to);
  Future<List<CardioWorkout>> workouts(DateTime from, DateTime to, {bool withHr = false});

  /// Every workout in the window, any type.
  Future<List<HealthWorkout>> allWorkouts(DateTime from, DateTime to);

  /// The newest VO2 max sample, with no date limit (they can be weeks apart). Null: none readable.
  Future<TimedValue?> latestVo2Max();

  /// Whether Health would still show its permission sheet for what Spotter reads (a type added after the first prompt).
  Future<HealthAskState> askState();

  /// Heart-rate samples in a window, oldest first. Live use is delayed: the Watch writes to Health every few seconds.
  Future<List<HrSample>> heartRateSamples(DateTime from, DateTime to);
}

class ChannelCardioHealthSource implements CardioHealthSource {
  static const _channel = MethodChannel('spotter/cardio_health');

  static bool get _supported => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  Future<List<Object?>> _list(String method, Map<String, Object?> args) async {
    if (!_supported) return const [];
    try {
      return (await _channel.invokeMethod<List<Object?>>(method, args)) ?? const [];
    } catch (e) {
      debugPrint('Cardio health $method failed: $e');
      return const [];
    }
  }

  static DateTime _t(Object? ms) => DateTime.fromMillisecondsSinceEpoch((ms! as num).round());

  Future<List<TimedValue>> _q(String type, DateTime from, DateTime to) async {
    final rows = await _list('quantity', {'type': type, 'from': from.millisecondsSinceEpoch.toDouble(), 'to': to.millisecondsSinceEpoch.toDouble()});
    return [
      for (final r in rows.cast<Map<Object?, Object?>>()) TimedValue(_t(r['from']), _t(r['to']), (r['value']! as num).toDouble()),
    ];
  }

  @override
  Future<bool> requestPermissions() async {
    if (!_supported) return false;
    try {
      return await _channel.invokeMethod<bool>('requestAuthorization') ?? false;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<CardioProfile> profile() async {
    if (!_supported) return const CardioProfile();
    try {
      final m = await _channel.invokeMapMethod<String, Object?>('profile') ?? const {};
      return CardioProfile(
        dateOfBirth: m['dob'] == null ? null : _t(m['dob']),
        sex: switch (m['sex']) { 'male' => BiologicalSex.male, 'female' => BiologicalSex.female, _ => null },
      );
    } catch (_) {
      return const CardioProfile();
    }
  }

  @override
  Future<List<TimedValue>> vo2Max(DateTime from, DateTime to) => _q('vo2Max', from, to);

  @override
  Future<TimedValue?> latestVo2Max() async {
    if (!_supported) return null;
    try {
      final r = await _channel.invokeMapMethod<Object?, Object?>('latest', {'type': 'vo2Max'});
      return r == null ? null : TimedValue(_t(r['from']), _t(r['to']), (r['value']! as num).toDouble());
    } catch (e) {
      debugPrint('Latest VO2 max failed: $e');
      return null;
    }
  }

  @override
  Future<HealthAskState> askState() async {
    if (!_supported) return HealthAskState.unknown;
    try {
      return switch (await _channel.invokeMethod<String>('authStatus')) {
        'shouldRequest' => HealthAskState.shouldAsk,
        'unnecessary' => HealthAskState.asked,
        _ => HealthAskState.unknown,
      };
    } catch (_) {
      return HealthAskState.unknown;
    }
  }

  @override
  Future<List<HealthWorkout>> allWorkouts(DateTime from, DateTime to) async {
    final rows = await _list('allWorkouts', {'from': from.millisecondsSinceEpoch.toDouble(), 'to': to.millisecondsSinceEpoch.toDouble()});
    return [
      for (final r in rows.cast<Map<Object?, Object?>>())
        HealthWorkout(
          id: r['id']! as String,
          type: r['type'] as String? ?? 'other',
          label: r['label'] as String? ?? 'Workout',
          kind: r['kind'] as String? ?? 'other',
          start: _t(r['start']),
          end: _t(r['end']),
          avgHr: (r['avgHr'] as num?)?.toDouble(),
          kcal: (r['kcal'] as num?)?.toDouble(),
          source: r['source'] as String? ?? '',
        ),
    ];
  }
  @override
  Future<List<TimedValue>> restingHr(DateTime from, DateTime to) => _q('restingHr', from, to);
  @override
  Future<List<TimedValue>> walkingHrAverage(DateTime from, DateTime to) => _q('walkingHr', from, to);
  @override
  Future<List<TimedValue>> hrRecovery1Min(DateTime from, DateTime to) => _q('hrRecovery', from, to);

  @override
  Future<List<HrSample>> heartRateSamples(DateTime from, DateTime to) async {
    final rows = await _list('hrSamples', {'from': from.millisecondsSinceEpoch.toDouble(), 'to': to.millisecondsSinceEpoch.toDouble()});
    return [for (final r in rows.cast<List<Object?>>()) HrSample(_t(r[0]), (r[1]! as num).toDouble())];
  }

  @override
  Future<List<CardioWorkout>> workouts(DateTime from, DateTime to, {bool withHr = false}) async {
    final rows = await _list('workouts', {'from': from.millisecondsSinceEpoch.toDouble(), 'to': to.millisecondsSinceEpoch.toDouble(), 'withHr': withHr});
    return [
      for (final r in rows.cast<Map<Object?, Object?>>())
        CardioWorkout(
          id: r['id']! as String,
          type: r['type']! as String,
          start: _t(r['start']),
          end: _t(r['end']),
          distanceM: (r['distanceM'] as num?)?.toDouble(),
          indoor: r['indoor'] == true,
          hr: [
            for (final s in (r['hr'] as List<Object?>? ?? const []).cast<List<Object?>>()) HrSample(_t(s[0]), (s[1]! as num).toDouble()),
          ],
        ),
    ]..sort((a, b) => a.start.compareTo(b.start));
  }
}

/// A deterministic persona for debug builds, tests and screenshots.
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
