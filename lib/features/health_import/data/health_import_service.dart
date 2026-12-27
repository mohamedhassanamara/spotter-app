import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../cardio/data/cardio_health_source.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/data/cardio_rewards.dart';
import '../../cardio/data/imported_providers.dart';
import '../../cardio/domain/max_hr.dart';
import '../../cardio/domain/session_analysis.dart';
import '../domain/health_import.dart';

const _kHidden = 'health_hidden';
const _kSnoozed = 'health_snoozed';
const _kHiddenReset = 'health_hidden_reset_v1';

/// Spotter's own app ids (iPhone, Watch, and those of the test version): the strength workouts it saved to Health are never offered.
const spotterBundleIds = {'com.hassan.spotter', 'com.hassan.spotter.watchkitapp', 'com.hassan.spotter.beta', 'com.hassan.spotter.beta.watchkitapp'};

/// Imports Health workouts as cardio sessions. Spotter only reads Health: it never writes a workout for an imported one.
class HealthImportService {
  HealthImportService(this._ref);
  final Ref _ref;

  /// Workouts the person said "ignore" for (per HKWorkout UUID, never global).
  Future<Set<String>> hidden() async {
    final raw = await _ref.read(databaseProvider).getSetting(_kHidden);
    return raw == null ? {} : (jsonDecode(raw) as List).cast<String>().toSet();
  }

  /// "Ignore" / "Don't ask about this one": only that workout, and it can be restored from the Ignored list.
  Future<void> hide(String hkUuid) async {
    await _ref.read(databaseProvider).putSetting(_kHidden, jsonEncode({...await hidden(), hkUuid}.toList()));
    _ref.read(healthImportVersionProvider.notifier).bump();
  }

  Future<void> restore(String hkUuid) async {
    await _ref.read(databaseProvider).putSetting(_kHidden, jsonEncode((await hidden()).where((x) => x != hkUuid).toList()));
    _ref.read(healthImportVersionProvider.notifier).bump();
  }

  /// "Not now": the card stays away for 24 hours (and until the next app open), then comes back while the workout is not imported.
  Future<Map<String, DateTime>> snoozed() async {
    final raw = await _ref.read(databaseProvider).getSetting(_kSnoozed);
    if (raw == null) return {};
    try {
      return {for (final e in (jsonDecode(raw) as Map<String, Object?>).entries) e.key: DateTime.fromMillisecondsSinceEpoch((e.value! as num).toInt())};
    } catch (_) {
      return {};
    }
  }

  Future<void> snooze(String hkUuid) async {
    final until = _ref.read(clockProvider)().add(const Duration(hours: 24));
    final all = await snoozed();
    all[hkUuid] = until;
    await _ref.read(databaseProvider).putSetting(_kSnoozed, jsonEncode({for (final e in all.entries) e.key: e.value.millisecondsSinceEpoch}));
    _ref.read(healthImportVersionProvider.notifier).bump();
  }

  /// At every app open: "Not now" ends (the card may show again), and the old global dismissal is cleared once: before that fix a single
  /// "Not now" hid the workout for good and left no way back, so everything hidden so far is restored.
  Future<void> onLaunch() async {
    final db = _ref.read(databaseProvider);
    await db.deleteSetting(_kSnoozed);
    if (await db.getSetting(_kHiddenReset) != 'true') {
      await db.deleteSetting(_kHidden);
      await db.putSetting(_kHiddenReset, 'true');
    }
  }

  /// The ignored workouts, for the Restore list (still within the import window).
  Future<List<HealthWorkout>> ignored({int days = 30}) async {
    final now = _ref.read(clockProvider)();
    final h = await hidden();
    if (h.isEmpty) return const [];
    final all = await _ref.read(cardioHealthSourceProvider).allWorkouts(now.subtract(Duration(days: days)), now);
    return [for (final w in all) if (h.contains(w.id) && !w.isStrength) w]..sort((a, b) => b.start.compareTo(a.start));
  }

  /// Health workouts of the last 30 days that are not imported yet (any type but strength).
  Future<List<HealthWorkout>> importable() async {
    final now = _ref.read(clockProvider)();
    final all = await _ref.read(cardioHealthSourceProvider).allWorkouts(now.subtract(const Duration(days: 30)), now);
    return importableWorkouts(
      all,
      now: now,
      imported: await _ref.read(importedSessionRepositoryProvider).importedHealthIds(),
      hidden: await hidden(),
      ownSources: spotterBundleIds,
    );
  }

  /// Imports [hk]: reads its heart rate from Health, analyses it against the current zones, stores one session and rewards it (XP,
  /// achievements, Engine moment). Returns the stored session id, or null when this workout was imported before (nothing changes).
  Future<int?> importWorkout(HealthWorkout hk) async {
    final repo = _ref.read(importedSessionRepositoryProvider);
    if ((await repo.importedHealthIds()).contains(hk.id)) return null;
    final source = _ref.read(cardioHealthSourceProvider);
    final snap = await _ref.read(cardioSnapshotProvider.future);
    final full = (await source.workouts(hk.start.subtract(const Duration(minutes: 1)), hk.end.add(const Duration(minutes: 1)), withHr: true)).where((w) => w.id == hk.id).firstOrNull;
    final extra = await source.heartRateSamples(hk.start, hk.end.add(const Duration(seconds: 75)));
    final samples = combineHeartRate([full?.hr ?? const <HrSample>[], extra]);
    var hrr = hrRecoveryFromSamples(samples, hk.end);
    if (hrr == null) {
      // Health's own one-minute recovery reading for the workout, when the samples do not reach past the end.
      final readings = await source.hrRecovery1Min(hk.end.subtract(const Duration(minutes: 2)), hk.end.add(const Duration(minutes: 10)));
      hrr = readings.isEmpty ? null : readings.last.value;
    }
    final analysis = analyzeSession(samples: samples, zones: snap.zones(), start: hk.start, end: hk.end, hrRecovery1m: hrr);
    final id = await repo.insert(
      healthWorkoutId: hk.id,
      activityType: hk.type,
      title: hk.label,
      start: hk.start,
      end: hk.end,
      analysis: analysis,
      importedAt: _ref.read(clockProvider)(),
      kcal: hk.kcal,
      distanceM: full?.distanceM,
      fallbackAvgHr: hk.avgHr,
    );
    if (id == null) return null;
    await _ref.read(cardioRewardsProvider).process(id);
    _ref.read(healthImportVersionProvider.notifier).bump();
    return id;
  }

  /// Imports several workouts, oldest first (so each one's score sees the earlier ones). Returns the ids that were stored.
  Future<List<int>> importAll(Iterable<HealthWorkout> workouts) async {
    final ids = <int>[];
    for (final w in [...workouts]..sort((a, b) => a.start.compareTo(b.start))) {
      final id = await importWorkout(w);
      if (id != null) ids.add(id);
    }
    return ids;
  }
}

final healthImportProvider = Provider((ref) => HealthImportService(ref));

/// Bumped whenever a workout is imported, ignored, restored or snoozed, so the lists refresh.
class HealthImportVersion extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final healthImportVersionProvider = NotifierProvider<HealthImportVersion, int>(HealthImportVersion.new);

/// Workouts waiting to be imported (the list on the Cardio tab).
final importableWorkoutsProvider = FutureProvider.autoDispose<List<HealthWorkout>>((ref) {
  ref.watch(healthImportVersionProvider);
  ref.watch(importedSessionsProvider);
  return ref.watch(healthImportProvider).importable();
});

/// The newest waiting workout that is not snoozed (the gentle card on the Cardio tab), and how many wait in all.
final importSuggestionProvider = FutureProvider.autoDispose<({HealthWorkout workout, int waiting})?>((ref) async {
  final list = await ref.watch(importableWorkoutsProvider.future);
  final snoozed = await ref.watch(healthImportProvider).snoozed();
  final now = ref.watch(clockProvider)();
  final first = list.where((w) => !(snoozed[w.id]?.isAfter(now) ?? false)).firstOrNull;
  return first == null ? null : (workout: first, waiting: list.length);
});

final ignoredHealthWorkoutsProvider = FutureProvider.autoDispose<List<HealthWorkout>>((ref) {
  ref.watch(healthImportVersionProvider);
  return ref.watch(healthImportProvider).ignored();
});
