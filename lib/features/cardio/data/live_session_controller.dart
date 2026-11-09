import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../domain/cue_text.dart';
import '../domain/level_learning.dart';
import '../domain/live_hr.dart';
import '../domain/live_session.dart';
import '../domain/live_status.dart';
import '../domain/max_hr.dart';
import '../domain/modality.dart';
import '../domain/session_text.dart';
import '../domain/plan_models.dart';
import '../domain/schedule.dart';
import '../domain/session_results.dart';
import '../domain/workout_match.dart';
import '../domain/zones.dart';
import 'cardio_health_source.dart';
import 'cardio_live_activity.dart';
import 'cardio_history_providers.dart';
import 'cardio_providers.dart';
import 'cardio_session_repository.dart';
import 'cue_audio.dart';
import 'live_heart_rate.dart';

/// The session chosen on the Cardio tab, waiting on the prep screen.
class CardioDraft extends Notifier<ScheduledSession?> {
  @override
  ScheduledSession? build() => null;
  void set(ScheduledSession? s) => state = s;
}

final cardioDraftProvider = NotifierProvider<CardioDraft, ScheduledSession?>(CardioDraft.new);

/// Spoken cues, beeps and the screen-awake switch. Overridden in tests with a recorder.
final cueAudioProvider = Provider<CueAudio>((ref) => ChannelCueAudio());

/// Plays a cue: spoken step changes and the end, haptics. Overridden in tests to record cues instead of making sound.
final cueSinkProvider = Provider<void Function(Cue cue, bool sound, bool haptics)>((ref) {
  final audio = ref.watch(cueAudioProvider);
  return (cue, sound, haptics) {
    if (sound) {
      switch (cue.kind) {
        case CueKind.stepStart:
          audio.speak(spokenStep(cue.step));
        case CueKind.almostDone:
          break; // the countdown beeps at the end of the step cover it
        case CueKind.finished:
          audio.speak('Session complete');
          audio.beep(last: true);
      }
    }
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
  };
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

  LiveStep get step => liveStepAt(session, elapsed);

  LiveSession copyWith({int? elapsed, bool? paused, int? pausedMs, DateTime? pausedAt, bool clearPausedAt = false, List<LevelMark>? marks, double? level, bool? finished, DateTime? startedAt}) => LiveSession(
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
      );
}

/// The running session. Works with timers alone: elapsed time comes from the clock, not from ticks, so it stays right when the app is in the
/// background. The heart rate is an extra: Apple Health's samples from the Watch's own Workout app ([LiveHeartRate]); without a fresh one the
/// session goes by feel and the timer. Spotter never starts, controls or schedules anything on the Watch.
class LiveSessionController extends Notifier<LiveSession?> {
  Timer? _timer;
  LiveHint? _lastHint;
  DateTime? _lastSpokenAt;
  int _hintStep = -1;

  @override
  LiveSession? build() {
    ref.onDispose(() => _timer?.cancel());
    return null;
  }

  DateTime _now() => ref.read(clockProvider)();

  var _lastActivityKey = '';
  var _lastHrKey = '';
  DateTime? _lastHrSyncAt;

  /// Keeps the Live Activity (lock screen, Dynamic Island) on the current step and heart rate. The countdown itself is drawn by the system
  /// from dates, so this runs when the step or the pause state changes, and for the heart rate when it changed and 5 s have passed.
  void _syncActivity(LiveSession s, {bool force = false}) {
    final step = s.step;
    final now = _now();
    final hr = ref.read(liveHeartRateProvider);
    final hrKey = hr.bpm == null ? 'none' : '${hr.bpm!.round()}';
    final key = '${step.index}|${s.paused}|${s.finished}';
    final hrDue = hrKey != _lastHrKey && (_lastHrSyncAt == null || now.difference(_lastHrSyncAt!).inSeconds >= 5);
    if (!force && key == _lastActivityKey && !hrDue) return;
    _lastActivityKey = key;
    _lastHrKey = hrKey;
    _lastHrSyncAt = now;
    ref.read(liveActivityProvider).sync(cardioActivity(
          title: sessionTitle(s.session),
          step: step,
          zones: s.zones,
          startedAt: s.startedAt,
          now: now,
          paused: s.paused,
          hr: hr.bpm?.round(),
          hrAt: hr.latest?.at,
        ));
  }

  Future<void> start(PlannedSession session, HrZones zones) async {
    _timer?.cancel();
    final now = _now();
    final id = await ref.read(cardioSessionRepositoryProvider).start(planned: session, at: now, source: 'phone');
    state = LiveSession(session: session, zones: zones, recordId: id, startedAt: now, marks: const []);
    _lastHint = null;
    _lastSpokenAt = null;
    _hintStep = -1;
    _lastHrKey = '';
    _lastHrSyncAt = null;
    _syncActivity(state!, force: true);
    // The screen stays on (default), and the live heart rate from Health starts streaming.
    unawaited(ref.read(cueAudioProvider).keepAwake(ref.read(currentCardioSettingsProvider).keepAwake));
    unawaited(ref.read(liveHeartRateProvider.notifier).start(now));
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => tick());
  }

  void tick() {
    final s = state;
    if (s == null || s.paused) return;
    final elapsed = ((_now().difference(s.startedAt).inMilliseconds - s.pausedMs) / 1000).floor().clamp(0, 1 << 30);
    if (elapsed == s.elapsed) return;
    final settings = ref.read(currentCardioSettingsProvider);
    final to = elapsed > s.session.seconds ? s.session.seconds : elapsed;
    if (settings.cueSound || settings.cueHaptics) {
      for (final c in cuesBetween(s.session, s.elapsed, to)) {
        ref.read(cueSinkProvider)(c, settings.cueSound, settings.cueHaptics);
      }
    }
    // The short countdown at the end of every step: beeps at 3, 2 and 1 s.
    if (settings.cueSound) {
      for (final c in countdownCues(s.session, s.elapsed, to)) {
        ref.read(cueAudioProvider).beep(last: c.remaining == 1);
      }
    }
    final next = s.copyWith(elapsed: elapsed, finished: elapsed >= s.session.seconds);
    state = next;
    _guidanceCue(next, settings.cueSound, settings.cueHaptics);
    _syncActivity(next);
  }

  /// "Slow down" / "Speed up" / "Walk", once when the guidance changes to something to act on; never while the reading is stale.
  void _guidanceCue(LiveSession s, bool sound, bool haptics) {
    if (s.finished || (!sound && !haptics)) return;
    final step = s.step;
    final hr = ref.read(liveHeartRateProvider);
    final st = liveStatus(step: step.step, zones: s.zones, bpm: hr.bpm, ladderStep: s.session.ladderStep);
    if (step.index != _hintStep) {
      _hintStep = step.index;
      _lastHint = null;
    }
    final now = _now();
    final text = spokenGuidance(st.hint);
    if (text != null &&
        shouldSpeakGuidance(
          previous: _lastHint,
          now: st.hint,
          sinceLastSpokenSeconds: _lastSpokenAt == null ? 1 << 20 : now.difference(_lastSpokenAt!).inSeconds,
          secondsIntoStep: step.secondsIn,
        )) {
      _lastSpokenAt = now;
      if (sound) ref.read(cueAudioProvider).speak(text);
      if (haptics) HapticFeedback.mediumImpact();
    }
    _lastHint = st.hint;
  }

  void pause() {
    final s = state;
    if (s == null || s.paused) return;
    final p = s.copyWith(paused: true, pausedAt: _now());
    state = p;
    _syncActivity(p);
  }

  void resume() {
    final s = state;
    if (s == null || !s.paused) return;
    final extra = s.pausedAt == null ? 0 : _now().difference(s.pausedAt!).inMilliseconds;
    final r = s.copyWith(paused: false, pausedMs: s.pausedMs + extra, clearPausedAt: true);
    state = r;
    _syncActivity(r, force: true);
  }

  /// Jumps to the start of the next step (the rest of this one is skipped: the planned time and the results follow what was actually done).
  void skipStep() {
    final s = state;
    if (s == null || s.finished) return;
    final cur = s.step;
    if (cur.finished) return;
    final jump = cur.secondsLeft;
    final elapsed = s.elapsed + jump;
    final next = s.copyWith(startedAt: s.startedAt.subtract(Duration(seconds: jump)), elapsed: elapsed, finished: elapsed >= s.session.seconds);
    state = next;
    _lastHint = null;
    _hintStep = -1;
    _syncActivity(next, force: true);
    final settings = ref.read(currentCardioSettingsProvider);
    if (!next.finished && settings.cueSound) ref.read(cueAudioProvider).speak(spokenStep(next.step.step));
  }

  /// The user set the machine to [level] (speed for running machines).
  void setLevel(double level) {
    final s = state;
    if (s == null) return;
    state = s.copyWith(level: level, marks: [...s.marks, LevelMark(s.elapsed, level)]);
  }

  /// Ends the session and stores it with its results. The heart-rate data is the complete record of the matching Apple Workout when there is
  /// one (the Watch's own recording: time overlap and activity type), plus Health's samples of the window and what was seen live, one per timestamp.
  /// Returns the stored session's id.
  Future<int> finish({CardioHealthSource? source}) async {
    final s = state!;
    _timer?.cancel();
    ref.read(liveActivityProvider).end();
    final end = _now();
    final audio = ref.read(cueAudioProvider);
    unawaited(audio.keepAwake(false));
    unawaited(audio.stop());
    final live = ref.read(liveHeartRateProvider.notifier);
    await live.stop();
    final CardioHealthSource src = source ?? ref.read(cardioHealthSourceProvider);
    final window = end.add(const Duration(seconds: 75));
    final health = await src.heartRateSamples(s.startedAt, window);
    var workoutHr = const <HrSample>[];
    var matched = false;
    try {
      final candidates = await src.workouts(s.startedAt.subtract(const Duration(hours: 2)), end.add(const Duration(minutes: 15)), withHr: true);
      final m = matchAppleWorkout(candidates: candidates, start: s.startedAt, end: end, modality: s.session.modality);
      if (m != null) {
        matched = true;
        workoutHr = m.hr;
      }
    } catch (_) {
      // No workout list: the live and Health samples are used.
    }
    final samples = [
      for (final x in combineHeartRate([workoutHr, health, live.samples]))
        if (!x.at.isBefore(s.startedAt) && !x.at.isAfter(window)) x,
    ];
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
          source: matched ? 'watch' : 'phone',
          levels: [for (final l in stretches) LevelStretch(level: l.level, avgHr: l.avgHr, minutes: l.minutes, speed: l.speed, incline: l.incline)],
        );
    state = null;
    return s.recordId;
  }

  /// Abandons the session without saving it.
  Future<void> discard() async {
    final s = state;
    _timer?.cancel();
    state = null;
    ref.read(liveActivityProvider).end();
    final audio = ref.read(cueAudioProvider);
    unawaited(audio.keepAwake(false));
    unawaited(audio.stop());
    await ref.read(liveHeartRateProvider.notifier).stop();
    if (s != null) await ref.read(cardioSessionRepositoryProvider).discard(s.recordId);
  }
}

final liveSessionProvider = NotifierProvider<LiveSessionController, LiveSession?>(LiveSessionController.new);

/// Whether [m] has levels to suggest (the machines with a level dial).
bool modalityHasLevels(CardioModality m) => const [CardioModality.bike, CardioModality.stairMachine, CardioModality.elliptical].contains(m);
