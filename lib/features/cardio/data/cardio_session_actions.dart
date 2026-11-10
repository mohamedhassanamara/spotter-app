import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../domain/intensity_options.dart';
import '../domain/plan_models.dart';
import '../domain/schedule.dart';
import '../domain/session_results.dart';
import '../domain/zones.dart';
import 'cardio_history_providers.dart';
import 'cardio_providers.dart';
import 'cardio_session_repository.dart';
import 'cardio_zones.dart';

/// The session chosen on the Cardio tab, waiting on the prep screen.
class CardioDraft extends Notifier<ScheduledSession?> {
  @override
  ScheduledSession? build() => null;
  void set(ScheduledSession? s) => state = s;
}

final cardioDraftProvider = NotifierProvider<CardioDraft, ScheduledSession?>(CardioDraft.new);

/// The phone-only follow-along: steps and a timer, no heart rate. (Sessions started on the Watch come from the Watch.)
class CardioFollowActions {
  CardioFollowActions(this._ref);
  final Ref _ref;

  DateTime _now() => _ref.read(clockProvider)();

  /// Stores a phone-only session for [session] (an unfinished one for the same plan session is replaced).
  Future<int> start(PlannedSession session, IntensityOption option) async {
    final repo = _ref.read(cardioSessionRepositoryProvider);
    for (final a in await repo.activeForKey(session.key)) {
      await repo.discard(a.row.id);
    }
    return repo.start(planned: session, at: _now(), source: 'phone', intensity: option.kind, rangeBias: option.rangeBias);
  }

  /// "I'm done": the session counts as done as planned, with no heart-rate results.
  Future<int> finish(CardioRecord rec) async {
    final snap = await _ref.read(cardioSnapshotProvider.future);
    final HrZones zones = zonesFor(snap, _ref.read(currentCardioSettingsProvider), rec.modality);
    final result = computeResult(session: rec.planned, zones: zones, samples: const [], start: rec.row.startedAt, elapsedSeconds: rec.planned.seconds.toDouble());
    await _ref.read(cardioSessionRepositoryProvider).finish(rec.row.id, end: _now(), result: result, actualModality: rec.planned.modality, source: 'phone');
    return rec.row.id;
  }

  Future<void> discard(CardioRecord rec) => _ref.read(cardioSessionRepositoryProvider).discard(rec.row.id);

  /// At every launch: phone-only sessions left open on an earlier day are dropped (the day ended without them). Sent sessions are kept.
  Future<void> launchCleanup() async {
    final now = _now();
    final repo = _ref.read(cardioSessionRepositoryProvider);
    for (final a in await repo.activeBefore(DateTime(now.year, now.month, now.day))) {
      // A session sent to the Watch stays open until its workout is linked (the sync can take a while, and the person may finish it late).
      if (a.row.source == 'phone') await repo.discard(a.row.id);
    }
  }
}

final cardioFollowActionsProvider = Provider((ref) => CardioFollowActions(ref));
