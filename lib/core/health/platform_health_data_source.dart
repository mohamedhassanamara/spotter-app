import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../../features/readiness/domain/metrics_aggregator.dart';
import 'health_data_source.dart';

/// The phone's own health store: Apple Health on iOS, Health Connect on Android.
///
/// The two differ in a few places, handled here so the rest of the app reads the same numbers:
/// - HRV: Apple Health records SDNN, Health Connect records RMSSD. Readiness compares HRV to your own
///   baseline, so either works as long as it is the same measure every day.
/// - Food: Apple Health has separate energy and protein types; Health Connect has one nutrition record
///   carrying both.
/// - Health Connect only shows the last 30 days unless history access is granted, so it is asked for too.
class PlatformHealthDataSource implements HealthDataSource {
  PlatformHealthDataSource([Health? health, bool? android])
      : _health = health ?? Health(),
        _android = android ?? (!kIsWeb && Platform.isAndroid);

  final Health _health;
  final bool _android;
  bool _configured = false;

  bool get _supported => _android || (!kIsWeb && Platform.isIOS);

  static const _asleepTypes = [
    HealthDataType.SLEEP_ASLEEP, // unspecified
    HealthDataType.SLEEP_LIGHT, // core
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_REM,
  ];

  HealthDataType get _hrvType => _android ? HealthDataType.HEART_RATE_VARIABILITY_RMSSD : HealthDataType.HEART_RATE_VARIABILITY_SDNN;

  List<HealthDataType> get _foodTypes =>
      _android ? const [HealthDataType.NUTRITION] : const [HealthDataType.DIETARY_ENERGY_CONSUMED, HealthDataType.DIETARY_PROTEIN_CONSUMED];

  List<HealthDataType> get _readTypes => [
        _hrvType,
        HealthDataType.RESTING_HEART_RATE,
        ..._asleepTypes,
        HealthDataType.ACTIVE_ENERGY_BURNED,
        HealthDataType.WEIGHT,
        ..._foodTypes,
      ];

  @override
  String get name => _android ? 'Health Connect' : 'Apple Health';

  @override
  bool get isFake => false;

  @override
  bool get hrvIsRmssd => _android;

  Future<void> _configure() async {
    if (_configured) return;
    await _health.configure();
    _configured = true;
  }

  /// Health Connect is built into Android 14+; on older versions it is an app that may be missing or out of date.
  Future<bool> _healthConnectReady() async {
    try {
      return await _health.getHealthConnectSdkStatus() == HealthConnectSdkStatus.sdkAvailable;
    } catch (e) {
      debugPrint('Health Connect status failed: $e');
      return false;
    }
  }

  @override
  Future<bool> isAvailable() async {
    if (!_supported) return false;
    if (!_android) return true;
    await _configure();
    return _healthConnectReady();
  }

  @override
  Future<bool> requestPermissions() async {
    if (!_supported) return false;
    try {
      await _configure();
      if (_android && !await _healthConnectReady()) {
        // Opens the Play Store page so it can be installed or updated; Spotter works without it meanwhile.
        await _health.installHealthConnect();
        return false;
      }
      final read = _readTypes;
      final types = [...read, HealthDataType.WORKOUT];
      final permissions = [
        for (final _ in read) HealthDataAccess.READ,
        HealthDataAccess.READ_WRITE,
      ];
      final ok = await _health.requestAuthorization(types, permissions: permissions);
      if (_android && ok) await _requestHistory();
      return ok;
    } catch (e) {
      debugPrint('Health authorization failed: $e');
      return false;
    }
  }

  /// Older than 30 days needs its own permission on Health Connect (readiness baselines and the bodyweight history go back further).
  Future<void> _requestHistory() async {
    try {
      if (!await _health.isHealthDataHistoryAvailable()) return;
      if (await _health.isHealthDataHistoryAuthorized()) return;
      await _health.requestHealthDataHistoryAuthorization();
    } catch (e) {
      debugPrint('Health Connect history access failed: $e');
    }
  }

  Future<List<HealthDataPoint>> _read(List<HealthDataType> types, DateTime from, DateTime to) async {
    if (!_supported) return const [];
    try {
      await _configure();
      return await _health.getHealthDataFromTypes(types: types, startTime: from, endTime: to);
    } catch (e) {
      debugPrint('Health read ${types.map((t) => t.name).join(',')} failed: $e');
      return const [];
    }
  }

  static double? _num(HealthDataPoint p) {
    final v = p.value;
    return v is NumericHealthValue ? v.numericValue.toDouble() : null;
  }

  Future<List<TimedValue>> _numeric(HealthDataType type, DateTime from, DateTime to) async {
    final points = await _read([type], from, to);
    return [
      for (final p in points)
        if (_num(p) case final v?) TimedValue(p.dateFrom.toLocal(), p.dateTo.toLocal(), v),
    ];
  }

  /// One value out of Health Connect's nutrition records (each meal carries energy, protein and more).
  Future<List<TimedValue>> _nutrition(double? Function(NutritionHealthValue n) pick, DateTime from, DateTime to) async {
    final points = await _read(const [HealthDataType.NUTRITION], from, to);
    return [
      for (final p in points)
        if (p.value case final NutritionHealthValue n)
          if (pick(n) case final v? when v > 0) TimedValue(p.dateFrom.toLocal(), p.dateTo.toLocal(), v),
    ];
  }

  @override
  Future<List<TimedValue>> hrv(DateTime from, DateTime to) => _numeric(_hrvType, from, to);

  @override
  Future<List<TimedValue>> restingHeartRate(DateTime from, DateTime to) =>
      _numeric(HealthDataType.RESTING_HEART_RATE, from, to);

  @override
  Future<List<TimedValue>> activeEnergy(DateTime from, DateTime to) =>
      _numeric(HealthDataType.ACTIVE_ENERGY_BURNED, from, to);

  @override
  Future<List<TimedValue>> dietaryEnergy(DateTime from, DateTime to) =>
      _android ? _nutrition((n) => n.calories, from, to) : _numeric(HealthDataType.DIETARY_ENERGY_CONSUMED, from, to);

  @override
  Future<List<TimedValue>> dietaryProtein(DateTime from, DateTime to) =>
      _android ? _nutrition((n) => n.protein, from, to) : _numeric(HealthDataType.DIETARY_PROTEIN_CONSUMED, from, to);

  @override
  Future<List<TimeInterval>> asleepIntervals(DateTime from, DateTime to) async {
    final points = await _read(_asleepTypes, from, to);
    return [
      for (final p in points)
        if (p.dateTo.isAfter(p.dateFrom)) TimeInterval(p.dateFrom.toLocal(), p.dateTo.toLocal()),
    ];
  }

  @override
  Future<BodyMassSample?> latestBodyMass() async {
    final now = DateTime.now();
    final points = await _read([HealthDataType.WEIGHT], now.subtract(const Duration(days: 365)), now);
    BodyMassSample? latest;
    for (final p in points) {
      final v = _num(p);
      if (v == null || v <= 0) continue;
      if (latest == null || p.dateFrom.isAfter(latest.at)) latest = BodyMassSample(p.dateFrom.toLocal(), v);
    }
    return latest;
  }

  @override
  Future<List<BodyMassSample>> bodyMassHistory(DateTime from, DateTime to) async {
    final points = await _read([HealthDataType.WEIGHT], from, to);
    return [
      for (final p in points)
        if ((_num(p) ?? 0) > 0) BodyMassSample(p.dateFrom.toLocal(), _num(p)!),
    ]..sort((a, b) => a.at.compareTo(b.at));
  }

  @override
  Future<bool> writeStrengthWorkout({required DateTime start, required DateTime end, String? title}) async {
    if (!_supported) return false;
    try {
      await _configure();
      return await _health.writeWorkoutData(
        activityType: _android ? HealthWorkoutActivityType.STRENGTH_TRAINING : HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING,
        start: start,
        end: end,
        title: title,
      );
    } catch (e) {
      debugPrint('Health workout write failed: $e');
      return false;
    }
  }
}
