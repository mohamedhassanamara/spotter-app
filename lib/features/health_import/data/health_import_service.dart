import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/db/database.dart' show SessionsCompanion;

import '../../../app_providers.dart';
import '../../../core/domain/dates.dart';
import '../../cardio/data/cardio_health_source.dart';
import '../../cardio/data/cardio_history_providers.dart';
import '../../cardio/data/cardio_lift_providers.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/data/cardio_zones.dart';
import '../../cardio/domain/live_hr.dart';
import '../../cardio/domain/modality.dart';
import '../../cardio/domain/plan_models.dart';
import '../../cardio/domain/session_results.dart';
import '../domain/health_import.dart';

const _kLinks = 'health_links';
const _kHidden = 'health_hidden';

/// Spotter's own app id: the strength workouts it saved to Health are not offered back.
const spotterBundleIds = {'com.hassan.spotter'};

/// Links Health workouts to Spotter workouts and imports them. Spotter never writes a Health workout for an imported one.
class HealthImportService {
  HealthImportService(this._ref);
  final Ref _ref;

  Future<HealthLinks> links() async => HealthLinks.decode(await _ref.read(databaseProvider).getSetting(_kLinks));

  Future<void> _save(HealthLinks l) => _ref.read(databaseProvider).putSetting(_kLinks, l.encode());

  Future<Set<String>> hidden() async {
    final raw = await _ref.read(databaseProvider).getSetting(_kHidden);
    return raw == null ? {} : (jsonDecode(raw) as List).cast<String>().toSet();
  }

  Future<void> hide(String hkUuid) async {
    await _ref.read(databaseProvider).putSetting(_kHidden, jsonEncode([...await hidden(), hkUuid]));
    _ref.read(healthLinksVersionProvider.notifier).bump();
  }

  /// Health workouts of the last 14 days that are not linked to a Spotter workout.
  Future<List<HealthWorkout>> unlinked({int days = 14}) async {
    final now = _ref.read(clockProvider)();
    final all = await _ref.read(cardioHealthSourceProvider).allWorkouts(now.subtract(Duration(days: days)), now);
    final cardio = await _ref.read(cardioSessionRepositoryProvider).linkedHealthIds();
    return unlinkedWorkouts(all, await links(), now: now, days: days, ownSources: spotterBundleIds, hidden: await hidden(), alsoLinked: cardio);
  }

  /// Records that [hkUuid] belongs to the Spotter strength session [sessionId]. False when it was linked already (nothing changes).
  Future<bool> recordLink(String hkUuid, String kind, int id) async {
    final l = await links();
    final ok = l.link(hkUuid, HealthLink(kind: kind, id: id));
    if (ok) {
      await _save(l);
      _ref.read(healthLinksVersionProvider.notifier).bump();
    }
    return ok;
  }

  /// Links a Health strength workout to a Spotter session: the session takes its start and end, and its heart rate and calories are kept.
  Future<bool> linkStrength(HealthWorkout hk, int sessionId) async {
    if (!await recordLink(hk.id, 'strength', sessionId)) return false;
    final db = _ref.read(databaseProvider);
    await (db.update(db.sessions)..where((t) => t.id.equals(sessionId))).write(SessionsCompanion(startedAt: Value(hk.start), endedAt: Value(hk.end)));
    await db.putSetting('session_health:$sessionId', jsonEncode({'hk': hk.id, if (hk.avgHr != null) 'avgHr': hk.avgHr, if (hk.kcal != null) 'kcal': hk.kcal, 'label': hk.label}));
    _ref.invalidate(historyProvider);
    return true;
  }

  /// Creates a finished cardio session from a Health workout and runs the normal results pipeline: the planned session of that day when type and
  /// day fit (it becomes done), otherwise a free easy session. Returns the stored session id, or null when it was linked already.
  Future<int?> importCardio(HealthWorkout hk) async {
    if ((await links()).isLinked(hk.id)) return null;
    final source = _ref.read(cardioHealthSourceProvider);
    final repo = _ref.read(cardioSessionRepositoryProvider);
    final scheduled = matchPlanned(hk, _ref.read(scheduledSessionsProvider));
    final modality = scheduled?.session.modality ?? modalityOf(hk);
    final planned = scheduled?.session ?? freeSession(hk, modality);
    final snap = await _ref.read(cardioSnapshotProvider.future);
    final zones = zonesFor(snap, _ref.read(currentCardioSettingsProvider), modality);
    // The workout's own heart-rate record plus Health's samples of the window.
    final full = (await source.workouts(hk.start.subtract(const Duration(minutes: 1)), hk.end.add(const Duration(minutes: 1)), withHr: true)).where((w) => w.id == hk.id).firstOrNull;
    final extra = await source.heartRateSamples(hk.start, hk.end.add(const Duration(seconds: 75)));
    final samples = combineHeartRate([full?.hr ?? const [], extra]);
    final during = [for (final x in samples) if (!x.at.isAfter(hk.end)) x];
    final result = computeResult(
      session: planned,
      zones: zones,
      samples: during,
      start: hk.start,
      elapsedSeconds: hk.end.difference(hk.start).inSeconds.toDouble(),
      hrRecovery1m: hrRecoveryFromSamples(samples, hk.end),
    );
    final id = await repo.start(planned: planned, at: hk.start, source: 'health', planKey: scheduled == null ? 'health-${hk.id}' : planned.key);
    await repo.finish(id, end: hk.end, result: result, actualModality: modality, source: 'health', healthWorkoutId: hk.id, distanceM: full?.distanceM);
    await recordLink(hk.id, 'cardio', id);
    return id;
  }
}

/// A session that was not planned: one steady easy block as long as the workout.
PlannedSession freeSession(HealthWorkout hk, CardioModality modality) => PlannedSession(
      week: 0,
      dayOffset: 0,
      weekday: hk.start.weekday,
      type: modality.isRunning ? SessionType.easy : SessionType.steadyMachine,
      modality: modality,
      why: 'Imported from Apple Health.',
      title: hk.label,
      blocks: [
        StepBlock([SessionStep(StepKind.steady, hk.end.difference(hk.start).inSeconds.clamp(60, 6 * 3600), 2, 'workout')]),
      ],
    );

final healthImportProvider = Provider((ref) => HealthImportService(ref));

/// Unlinked Health workouts of the last 14 days (the list on the import screen).
final unlinkedHealthWorkoutsProvider = FutureProvider.autoDispose<List<HealthWorkout>>((ref) {
  ref.watch(healthLinksVersionProvider);
  return ref.watch(healthImportProvider).unlinked();
});

/// Bumped whenever a Health workout is linked or hidden, so the lists refresh.
class HealthLinksVersion extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final healthLinksVersionProvider = NotifierProvider<HealthLinksVersion, int>(HealthLinksVersion.new);

/// An unlinked strength or cardio workout from today (the gentle card on Home and the prompt on the log-afterwards screen).
final unlinkedTodayProvider = FutureProvider.autoDispose<HealthWorkout?>((ref) async {
  final list = await ref.watch(unlinkedHealthWorkoutsProvider.future);
  final today = dateOnly(ref.watch(clockProvider)());
  return list.where((w) => (w.isStrength || w.isCardio) && dateOnly(w.start) == today).firstOrNull;
});
