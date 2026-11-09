import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../../cardio/data/cardio_history_providers.dart';
import '../../cardio/data/cardio_lift_providers.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/data/cardio_health_source.dart' show HealthWorkout;
import '../../cardio/data/cardio_zones.dart';
import '../../cardio/domain/conversion.dart';
import '../../cardio/domain/intensity_options.dart';
import '../../cardio/domain/modality.dart';
import '../../cardio/domain/max_hr.dart';
import '../../cardio/domain/plan_models.dart';
import '../../cardio/domain/session_results.dart';
import '../../health_import/data/health_import_service.dart';
import '../domain/watch_schema.dart';

/// A cardio session done on the Watch becomes a normal finished session on the phone, from what the Watch sent (steps done, the variant, the heart
/// rate, the rating). Idempotent on the workout's UUID. The planned session it completes is found by its key, whatever day it was done on.
class WatchCardioMerge {
  WatchCardioMerge(this._ref);
  final Ref _ref;

  AppDatabase get _db => _ref.read(databaseProvider);
  static String linkKey(String uuid) => 'watch_cardio:$uuid';

  /// The stored session id, or null when it is not stored yet.
  Future<int?> existing(String uuid) async {
    final v = await _db.getSetting(linkKey(uuid));
    return v == null ? null : int.tryParse(v);
  }

  /// Returns (id, isNew).
  Future<(int, bool)> merge(WatchCardioResult r) async {
    final old = await existing(r.uuid);
    if (old != null) return (old, false);
    final repo = _ref.read(cardioSessionRepositoryProvider);
    final scheduled = _ref.read(scheduledSessionsProvider).where((s) => s.session.key == r.key).firstOrNull;
    final modality = CardioModality.fromName(r.modality) ?? scheduled?.session.modality ?? CardioModality.treadmill;
    final variant = Intensity.fromName(r.variant) ?? Intensity.planned;
    PlannedSession planned;
    double bias = 0;
    if (scheduled != null) {
      final opts = buildIntensityOptions(scheduled.session, const IntensityContext());
      final o = opts.of(variant);
      planned = convertSession(o.session, modality);
      bias = o.rangeBias;
    } else {
      planned = freeSession(
        HealthWorkout(id: r.uuid, type: 'other', label: 'Cardio', kind: 'cardio', start: r.startedAt, end: r.endedAt),
        modality,
      );
    }
    final snap = await _ref.read(cardioSnapshotProvider.future);
    final zones = zonesFor(snap, _ref.read(currentCardioSettingsProvider), modality);
    final samples = [for (final p in r.hr) HrSample(p.at, p.bpm)];
    final result = computeResult(
      session: planned,
      zones: zones,
      samples: samples,
      start: r.startedAt,
      elapsedSeconds: r.elapsedSeconds.toDouble(),
      hrRecovery1m: hrRecoveryFromSamples(samples, r.endedAt),
    );
    final id = await repo.start(planned: planned, at: r.startedAt, source: 'watch', planKey: scheduled?.session.key ?? 'watch-${r.uuid}', intensity: variant, rangeBias: bias);
    await repo.finish(
      id,
      end: r.endedAt,
      result: result,
      actualModality: modality,
      rating: SessionRating.fromName(r.rating),
      source: 'watch',
      healthWorkoutId: r.hkWorkoutUuid,
    );
    await _db.putSetting(linkKey(r.uuid), '$id');
    if (r.hkWorkoutUuid != null) await _ref.read(healthImportProvider).recordLink(r.hkWorkoutUuid!, 'cardio', id);
    return (id, true);
  }

  /// The Watch discarded a cardio workout: nothing was stored, so there is nothing to do but forget a stale link.
  Future<void> discard(String uuid) async {
    final id = await existing(uuid);
    if (id != null) await _ref.read(cardioSessionRepositoryProvider).discard(id);
    await _db.deleteSetting(linkKey(uuid));
  }

  Future<void> skip(String key) => _ref.read(cardioSettingsControllerProvider).skipSession(key);
}

final watchCardioMergeProvider = Provider((ref) => WatchCardioMerge(ref));

/// A cardio session merged from the Watch and waiting for its results screen (the usual cardio flow: rating confirmation, Engine, streak).
class PendingCardioAfter extends Notifier<int?> {
  @override
  int? build() => null;
  void set(int? id) => state = id;
}

final pendingCardioAfterProvider = NotifierProvider<PendingCardioAfter, int?>(PendingCardioAfter.new);
