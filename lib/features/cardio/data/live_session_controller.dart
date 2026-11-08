import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../domain/level_learning.dart';
import '../domain/live_session.dart';
import '../domain/session_text.dart';
import '../domain/plan_models.dart';
import '../domain/schedule.dart';
import '../domain/session_results.dart';
import '../domain/zones.dart';
import 'cardio_health_source.dart';
import 'cardio_live_activity.dart';
import 'cardio_history_providers.dart';
import 'cardio_providers.dart';
import 'cardio_session_repository.dart';
import '../domain/watch_messages.dart';
import '../domain/watch_link.dart';
import '../domain/watch_resync.dart';
import 'watch_session_controller.dart';
import 'workoutkit_manager.dart';
import 'workoutkit_service.dart';

/// The session chosen on the Cardio tab, waiting on the prep screen.
class CardioDraft extends Notifier<ScheduledSession?> {
  @override
  ScheduledSession? build() => null;
  void set(ScheduledSession? s) => state = s;
}

final cardioDraftProvider = NotifierProvider<CardioDraft, ScheduledSession?>(CardioDraft.new);

/// Plays a cue. Overridden in tests to record cues instead of making sound.
final cueSinkProvider = Provider<void Function(Cue cue, bool sound, bool haptics)>((ref) => (cue, sound, haptics) {
      if (sound) SystemSound.play(SystemSoundType.alert);
      if (haptics) {
        switch (cue.kind) {
          case CueKind.stepStart:
            HapticFeedback.heavyImpact();
          case CueKind.almostDone:
            HapticFeedback.lightImpact();
          case CueKind.finished:
            HapticFeedback.vibrate();
        }
      }
    });

class LiveSession {
  const LiveSession({
    required this.session,
    required this.zones,
    required this.recordId,
    required this.startedAt,
    this.elapsed = 0,
    this.paused = false,
    this.pausedMs = 0,
    this.pausedAt,
    this.marks = const [],
    this.level,
    this.finished = false,
    this.watch = false,
  });
  final PlannedSession session;
  final HrZones zones;
  final int recordId;
  final DateTime startedAt;

  /// Active seconds (pauses excluded).
  final int elapsed;
  final bool paused;
  final int pausedMs;
  final DateTime? pausedAt;
  final List<LevelMark> marks;
  final double? level;

  /// The timeline ran out: the planned time is up.
  final bool finished;
  final bool watch;

  LiveStep get step => liveStepAt(session, elapsed);

  LiveSession copyWith({int? elapsed, bool? paused, int? pausedMs, DateTime? pausedAt, bool clearPausedAt = false, List<LevelMark>? marks, double? level, bool? finished, DateTime? startedAt, bool? watch}) => LiveSession(
        session: session,
        zones: zones,
        recordId: recordId,
        startedAt: startedAt ?? this.startedAt,
        elapsed: elapsed ?? this.elapsed,
        paused: paused ?? this.paused,
        pausedMs: pausedMs ?? this.pausedMs,
        pausedAt: clearPausedAt ? null : pausedAt ?? this.pausedAt,
        marks: marks ?? this.marks,
        level: level ?? this.level,
        finished: finished ?? this.finished,
        watch: watch ?? this.watch,
      );
}

/// The running session. Works with timers alone: elapsed time comes from the clock, not from ticks, so it stays right
/// when the app is in the background. Heart rate and the Watch are optional extras.
class LiveSessionController extends Notifier<LiveSession?> {
  Timer? _timer;

  @override
  LiveSession? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  DateTime _now() => ref.read(clockProvider)();

  var _lastActivityKey = '';

  /// Keeps the Live Activity (lock screen, Dynamic Island) on the current step. The countdown itself is drawn by the system from
  /// dates, so this only runs when the step or the pause state changes.
  void _syncActivity(LiveSession s, {bool force = false}) {
    final step = s.step;
    final key = '${step.index}|${s.paused}|${s.finished}';
    if (!force && key == _lastActivityKey) return;
    _lastActivityKey = key;
    ref.read(liveActivityProvider).sync(cardioActivity(title: sessionTitle(s.session), step: step, zones: s.zones, startedAt: s.startedAt, now: _now(), paused: s.paused));
  }

  Future<void> start(PlannedSession session, HrZones zones, {bool watch = false}) async {
    _timer?.cancel();
    final now = _now();
    final id = await ref.read(cardioSessionRepositoryProvider).start(planned: session, at: now, source: watch ? 'watch' : 'phone');
    state = LiveSession(session: session, zones: zones, recordId: id, startedAt: now, watch: watch, marks: const []);
    _syncActivity(state!, force: true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void tick() {
    final s = state;
    if (s == null || s.paused) return;
    final elapsed = ((_now().difference(s.startedAt).inMilliseconds - s.pausedMs) / 1000).floor().clamp(0, 1 << 30);
    if (elapsed == s.elapsed) return;
    final settings = ref.read(currentCardioSettingsProvider);
    if (settings.cueSound || settings.cueHaptics) {
      final to = elapsed > s.session.seconds ? s.session.seconds : elapsed;
      for (final c in cuesBetween(s.session, s.elapsed, to)) {
        ref.read(cueSinkProvider)(c, settings.cueSound, settings.cueHaptics);
      }
    }
    final next = s.copyWith(elapsed: elapsed, finished: elapsed >= s.session.seconds);
    state = next;
    _syncActivity(next);
  }

  /// The session continues without the Watch (the person chose "phone only"): it is stored as a phone session.
  void setWatch(bool watch) {
    final s = state;
    if (s != null) state = s.copyWith(watch: watch);
  }

  /// The Watch is the authority on the session (it kept recording while the link was down): the phone takes its elapsed time and pause state.
  void applyWatch(WatchState snapshot) {
    final s = state;
    if (s == null || !s.watch) return;
    final r = resyncWithWatch(plan: s.session, phoneElapsed: s.elapsed, phonePaused: s.paused, snapshot: snapshot, now: _now());
    if (r.ended || (!r.adopted && r.paused == s.paused)) return;
    final now = _now();
    final next = s.copyWith(
      elapsed: r.elapsed,
      paused: r.paused,
      pausedMs: 0,
      pausedAt: r.paused ? now : null,
      clearPausedAt: !r.paused,
      startedAt: now.subtract(Duration(seconds: r.elapsed)),
      finished: r.elapsed >= s.session.seconds,
    );
    state = next;
    _syncActivity(next, force: true);
  }

  /// The phone app was killed and reopened while the Watch kept recording: the live session is rebuilt from the stored record and the Watch's state.
  Future<void> recover(CardioRecord record, HrZones zones, WatchState snapshot) async {
    _timer?.cancel();
    final now = _now();
    final r = resyncWithWatch(plan: record.planned, phoneElapsed: 0, phonePaused: false, snapshot: snapshot, now: now);
    state = LiveSession(
      session: record.planned,
      zones: zones,
      recordId: record.row.id,
      startedAt: now.subtract(Duration(seconds: r.elapsed)),
      elapsed: r.elapsed,
      paused: r.paused,
      pausedAt: r.paused ? now : null,
      watch: true,
      marks: const [],
    );
    _syncActivity(state!, force: true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void pause() {
    final s = state;
    if (s == null || s.paused) return;
    final p = s.copyWith(paused: true, pausedAt: _now());
    state = p;
    if (s.watch) ref.read(watchSessionProvider.notifier).pause();
    _syncActivity(p);
  }

  void resume() {
    final s = state;
    if (s == null || !s.paused) return;
    final extra = s.pausedAt == null ? 0 : _now().difference(s.pausedAt!).inMilliseconds;
    final r = s.copyWith(paused: false, pausedMs: s.pausedMs + extra, clearPausedAt: true);
    state = r;
    if (s.watch) ref.read(watchSessionProvider.notifier).resume();
    _syncActivity(r, force: true);
  }

  /// The user set the machine to [level] (speed for running machines).
  void setLevel(double level) {
    final s = state;
    if (s == null) return;
    state = s.copyWith(level: level, marks: [...s.marks, LevelMark(s.elapsed, level)]);
  }

  /// Ends the session and stores it with its results. Returns the stored session's id.
  Future<int> finish({CardioHealthSource? source}) async {
    final s = state!;
    _timer?.cancel();
    ref.read(liveActivityProvider).end();
    final end = _now();
    final CardioHealthSource src = source ?? ref.read(cardioHealthSourceProvider);
    var samples = await src.heartRateSamples(s.startedAt, end.add(const Duration(seconds: 75)));
    // The Watch saves to Health when the session ends; if Health has nothing yet, the readings streamed live are the data.
    if (samples.isEmpty && s.watch) {
      samples = [for (final x in ref.read(watchSessionProvider.notifier).samples) if (!x.at.isBefore(s.startedAt) && !x.at.isAfter(end.add(const Duration(seconds: 75)))) x];
    }
    final during = [for (final x in samples) if (!x.at.isAfter(end)) x];
    final result = computeResult(
      session: s.session,
      zones: s.zones,
      samples: during,
      start: s.startedAt,
      elapsedSeconds: s.elapsed.toDouble(),
      hrRecovery1m: hrRecoveryFromSamples(samples, end),
    );
    final stretches = levelStretches(
      marks: s.marks,
      hr: [for (final x in during) (sec: x.at.difference(s.startedAt).inSeconds, bpm: x.bpm)],
      endSecond: s.elapsed,
    );
    await ref.read(cardioSessionRepositoryProvider).finish(
          s.recordId,
          end: end,
          result: result,
          actualModality: s.session.modality,
          source: s.watch ? 'watch' : 'phone',
          levels: [for (final l in stretches) LevelStretch(level: l.level, avgHr: l.avgHr, minutes: l.minutes, speed: l.speed, incline: l.incline)],
        );
    state = null;
    // The session is done: whatever WorkoutKit left in the Watch's Workout app for it goes.
    unawaited(ref.read(workoutKitManagerProvider).release(s.session.key));
    return s.recordId;
  }

  /// Abandons the session without saving it.
  Future<void> discard() async {
    final s = state;
    _timer?.cancel();
    state = null;
    ref.read(liveActivityProvider).end();
    if (s != null) {
      unawaited(ref.read(workoutKitManagerProvider).release(s.session.key));
      await ref.read(cardioSessionRepositoryProvider).discard(s.recordId);
    }
  }
}

final liveSessionProvider = NotifierProvider<LiveSessionController, LiveSession?>(LiveSessionController.new);

/// The latest heart rate from Health (polled every 5 s) and how old it is. Honest about latency: the Watch writes to
/// Health every few seconds, sometimes minutes.
class LiveHr {
  const LiveHr(this.bpm, this.age, {this.source = HrSource.health});
  final double? bpm;
  final Duration age;
  final HrSource source;
  bool get fresh => bpm != null && age.inSeconds <= 90;
}

final liveHrProvider = StreamProvider.autoDispose<LiveHr>((ref) async* {
  final src = ref.watch(cardioHealthSourceProvider);
  final clock = ref.watch(clockProvider);
  Future<LiveHr> read() async {
    final now = clock();
    final samples = await src.heartRateSamples(now.subtract(const Duration(minutes: 3)), now.add(const Duration(seconds: 5)));
    if (samples.isEmpty) return const LiveHr(null, Duration.zero);
    final last = samples.last;
    return LiveHr(last.bpm, now.difference(last.at));
  }

  yield await read();
  yield* Stream.periodic(const Duration(seconds: 5)).asyncMap((_) => read());
});

final workoutKitServiceProvider = Provider((ref) => WorkoutKitService());

/// The heart rate to show: live from the Watch while its link is up (a reading a few seconds old), else Health's (the Watch writes there every
/// few seconds, sometimes minutes: the age says so).
final bestHrProvider = Provider.autoDispose<LiveHr?>((ref) {
  final w = ref.watch(watchSessionProvider);
  final latest = w.latest;
  if (w.link == WatchLinkState.live && latest?.hr != null) {
    final age = latest!.hrAge(ref.watch(clockProvider)());
    if (age != null && age.inSeconds <= 15) return LiveHr(latest.hr, age, source: HrSource.watch);
  }
  return ref.watch(liveHrProvider).value;
});
