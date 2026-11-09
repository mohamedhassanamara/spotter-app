import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../cardio/data/cardio_lift_providers.dart';
import '../../cardio/data/cardio_plan_repository.dart';
import '../../cardio/data/cardio_providers.dart';
import '../../cardio/data/cardio_schedule_providers.dart';
import '../../cardio/domain/conversion.dart';
import '../../cardio/domain/intensity_options.dart';
import '../../cardio/domain/schedule.dart';
import '../../../core/domain/dates.dart';
import '../domain/watch_cardio.dart';
import '../../workout/data/finish_service.dart';
import '../domain/watch_mirror.dart';
import '../domain/watch_schema.dart';
import 'watch_cardio_merge.dart';
import 'watch_link.dart';
import 'watch_merge.dart';
import 'watch_snapshot_builder.dart';

/// Overridden in tests with a [FakeWatchLink].
final watchLinkProvider = Provider<WatchLink>((ref) => ChannelWatchLink());

/// Whether the Watch is paired / has the app / is reachable. Updated by the native side.
class WatchStatusController extends Notifier<WatchStatus> {
  StreamSubscription<Map<Object?, Object?>>? _sub;

  @override
  WatchStatus build() {
    final link = ref.watch(watchLinkProvider);
    _sub = link.events.listen((e) {
      if (e['type'] == 'status') state = WatchStatus.fromMap(e);
    });
    ref.onDispose(() => _sub?.cancel());
    link.status().then((s) {
      if (ref.mounted) state = s;
    });
    return const WatchStatus();
  }

  Future<void> refresh() async {
    final s = await ref.read(watchLinkProvider).status();
    if (ref.mounted) state = s;
  }
}

final watchStatusProvider = NotifierProvider<WatchStatusController, WatchStatus>(WatchStatusController.new);

/// When the Watch was last handed a snapshot, and its sequence number.
class SyncRecord {
  const SyncRecord({this.at, this.seq = 0, this.mode});
  final DateTime? at;
  final int seq;
  final String? mode;
}

/// Pushes a fresh snapshot to the Watch whenever something it works from changes (routines, equipment, suggestions after a workout, the plan),
/// debounced, and on demand ("Sync now"). Never throws into the screen that triggered it.
class WatchSyncController extends Notifier<SyncRecord> {
  static const _seqKey = 'watch_sync_seq';
  static const _atKey = 'watch_sync_at';
  Timer? _debounce;
  var _busy = false;
  var _again = false;

  @override
  SyncRecord build() {
    ref.onDispose(() => _debounce?.cancel());
    _load();
    return const SyncRecord();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final seq = int.tryParse(await db.getSetting(_seqKey) ?? '') ?? 0;
    final at = int.tryParse(await db.getSetting(_atKey) ?? '');
    if (!ref.mounted) return;
    state = SyncRecord(seq: seq, at: at == null ? null : DateTime.fromMillisecondsSinceEpoch(at));
  }

  /// A change happened: sync soon (changes in quick succession become one sync).
  void schedule({Duration delay = const Duration(seconds: 4)}) {
    _debounce?.cancel();
    _debounce = Timer(delay, () => unawaited(syncNow()));
  }

  /// Builds and pushes the snapshot now. Returns how it went.
  Future<String> syncNow() async {
    if (_busy) {
      _again = true;
      return 'busy';
    }
    _busy = true;
    try {
      final db = ref.read(databaseProvider);
      final seq = (int.tryParse(await db.getSetting(_seqKey) ?? '') ?? 0) + 1;
      final snapshot = await WatchSnapshotBuilder(ref).build(seq: seq, cardio: await buildCardioSnapshot(ref));
      final mode = await ref.read(watchLinkProvider).pushSnapshot(encodeSnapshot(snapshot), seq);
      if (mode != 'unavailable') {
        final now = ref.read(clockProvider)();
        await db.putSetting(_seqKey, '$seq');
        await db.putSetting(_atKey, '${now.millisecondsSinceEpoch}');
        state = SyncRecord(at: now, seq: seq, mode: mode);
      }
      return mode;
    } catch (_) {
      return 'error';
    } finally {
      _busy = false;
      if (_again) {
        _again = false;
        schedule(delay: const Duration(seconds: 1));
      }
    }
  }
}

final watchSyncProvider = NotifierProvider<WatchSyncController, SyncRecord>(WatchSyncController.new);

/// The cardio part of the snapshot: this week with its sessions, their statuses and the three intensity variants of each. Null without a plan.
Future<Map<String, Object?>?> buildCardioSnapshot(Ref ref) async {
  final plan = ref.read(cardioPlanProvider);
  final spec = ref.read(cardioPlanSpecProvider).value;
  if (plan == null || spec == null) return null;
  final snap = await ref.read(cardioSnapshotProvider.future);
  final settings = ref.read(currentCardioSettingsProvider);
  final today = dateOnly(ref.read(clockProvider)());
  final scheduled = ref.read(scheduledSessionsProvider);
  final q = spec.questionnaire;
  final r = ref.read(todayReadinessProvider);
  final calibrated = r != null && !r.calibrating;
  IntensityOptions optionsFor(ScheduledSession s) {
    // A session that can be done today gets today's readiness and recovery; a later one is planned fresh (Planned and Push harder).
    if (!s.date.isAfter(today)) {
      final o = ref.read(intensityOptionsProvider(s));
      if (o != null) return o;
    }
    return buildIntensityOptions(s.session, const IntensityContext());
  }

  return cardioSnapshotJson(
    plan: plan,
    scheduled: scheduled,
    today: today,
    goal: q.raceGoal != null ? 'Goal: ${q.raceGoal!.label}' : 'Goal: ${q.healthGoals.map((g) => g.label.toLowerCase()).join(', ')}',
    optionsFor: optionsFor,
    runZones: snap.zones(),
    bikeZones: snap.zones(bike: true, bikeOffset: settings.bikeOffsetBpm),
    machines: modalityOptions(q),
    restingHr: snap.restingHr,
    maxHr: snap.maxHr.bpm,
    readinessBand: calibrated ? r.band.name : null,
    readinessScore: calibrated ? r.score : null,
    readinessAt: calibrated ? ref.read(clockProvider)() : null,
  );
}

/// The workout running on the Watch, mirrored (read only).
class MirrorController extends Notifier<MirrorView> {
  StreamSubscription<Map<Object?, Object?>>? _sub;

  @override
  MirrorView build() {
    _sub = ref.watch(watchLinkProvider).events.listen((e) {
      final now = ref.read(clockProvider)();
      switch (e['type']) {
        case 'live':
          final raw = e['state'];
          if (raw is Map) {
            final s = MirrorState.parse(raw, now);
            if (s != null) state = reduceMirror(state, state: s, connected: true);
          }
        case 'mirror':
          state = reduceMirror(state, connected: e['connected'] == true);
      }
    });
    ref.onDispose(() => _sub?.cancel());
    return const MirrorView();
  }

  /// The person closed the "workout over" screen.
  void clear() => state = reduceMirror(state, clear: true);
}

final mirrorProvider = NotifierProvider<MirrorController, MirrorView>(MirrorController.new);

/// True while a workout is running on the Watch: the phone's Start buttons explain instead of starting a second one.
final watchWorkoutRunningProvider = Provider<bool>((ref) => ref.watch(mirrorProvider).active);

/// A Watch workout merged and waiting to be shown in the after-workout flow.
class PendingAfter extends Notifier<SessionSummary?> {
  @override
  SessionSummary? build() => null;
  void set(SessionSummary? s) => state = s;
}

final pendingAfterWorkoutProvider = NotifierProvider<PendingAfter, SessionSummary?>(PendingAfter.new);

/// Workouts the Watch finished: merged into normal records (idempotently), then the after-workout flow is offered.
class WatchInbox {
  WatchInbox(this._ref);
  final Ref _ref;
  var _busy = false;

  /// Reads everything the Watch has delivered, merges it, acknowledges it. Safe to call any time and any number of times.
  Future<List<MergeOutcome>> drain() async {
    if (_busy) return const [];
    _busy = true;
    final outcomes = <MergeOutcome>[];
    try {
      final link = _ref.read(watchLinkProvider);
      final items = await link.drainInbox();
      final done = <String>[];
      for (final item in items) {
        try {
          final discarded = WatchStrengthResult.discardedUuid(item.json);
          final cardioDiscard = WatchCardioResult.discardedUuid(item.json);
          final skipped = WatchCardioResult.skippedKey(item.json);
          final cardio = WatchCardioResult.parse(item.json);
          if (skipped != null) {
            await _ref.read(watchCardioMergeProvider).skip(skipped);
          } else if (cardioDiscard != null) {
            await _ref.read(watchCardioMergeProvider).discard(cardioDiscard);
          } else if (cardio != null) {
            final (id, isNew) = await _ref.read(watchCardioMergeProvider).merge(cardio);
            if (isNew) _ref.read(pendingCardioAfterProvider.notifier).set(id);
          } else if (discarded != null) {
            await _ref.read(watchMergeProvider).discard(discarded);
          } else {
            final r = WatchStrengthResult.parse(item.json);
            if (r != null) {
              final o = await _ref.read(watchMergeProvider).mergeStrength(r);
              outcomes.add(o);
              if (o.summary != null) _ref.read(pendingAfterWorkoutProvider.notifier).set(o.summary);
            }
          }
          done.add(item.id);
        } catch (_) {
          // Left in the inbox: tried again next time (the merge is idempotent).
        }
      }
      await link.ack(done);
      if (outcomes.any((o) => !o.duplicate)) _ref.read(watchSyncProvider.notifier).schedule();
    } finally {
      _busy = false;
    }
    return outcomes;
  }
}

final watchInboxProvider = Provider((ref) => WatchInbox(ref));

String describeSync(SyncRecord r, DateTime now) {
  final at = r.at;
  if (at == null) return 'Not synced yet';
  final m = now.difference(at).inMinutes;
  if (m < 1) return 'Synced just now';
  if (m < 60) return 'Synced $m min ago';
  if (m < 48 * 60) return 'Synced ${m ~/ 60} h ago';
  return 'Synced ${m ~/ (24 * 60)} days ago';
}
