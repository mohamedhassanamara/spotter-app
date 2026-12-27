import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/live_activity/live_activity_service.dart';
import '../data/workout_activity_sync.dart';
import '../../../core/widgets/common.dart';
import 'rest_flight.dart';

/// Which exercise and set follow the rest (the Live Activity's text).
class RestPreview {
  const RestPreview({required this.workoutName, required this.exerciseName, required this.nextTarget});
  final String workoutName;
  final String exerciseName;
  final String nextTarget;
}

/// Starts, adjusts and cancels the rest timer. The end time lives in settings so it survives
/// the app being killed, and a local notification is scheduled for the end.
final restTimerProvider = Provider<RestTimerController>((ref) => RestTimerController(ref));

class RestTimerController {
  RestTimerController(this._ref);
  final Ref _ref;

  /// The set whose ✓ started the running rest.
  int? _restSetId;

  /// Un-ticking a set cancels the rest it started, if it is still running: timer, pending notification and Live Activity.
  /// [latestDone] says the set was the last one done (covers a rest started before this process, whose set is unknown).
  Future<bool> cancelIfFor(int setId, {bool latestDone = false}) async {
    final running = _ref.read(currentSettingsProvider).restEndsAt?.isAfter(_ref.read(clockProvider)()) ?? false;
    if (!running || !(_restSetId == setId || (_restSetId == null && latestDone))) return false;
    await stop();
    return true;
  }

  /// True while the rest started by [setId] is running.
  bool isFor(int setId) => _restSetId == setId && (_ref.read(currentSettingsProvider).restEndsAt?.isAfter(_ref.read(clockProvider)()) ?? false);

  /// What the Live Activity shows for the running rest (kept so it can be re-shown after the app was in the
  /// background: iOS lets it run out on its own there).
  RestActivity? _activity;

  /// The running rest, for the workout's Live Activity (null once it is over).
  RestActivity? get running {
    final a = _activity;
    return a != null && a.endsAt.isAfter(_ref.read(clockProvider)()) ? a : null;
  }

  /// No-op for 0 s (first exercise of a superset: go straight to the partner). [from] is when the rest began, for a set logged on the Watch
  /// a moment ago; a rest that would be over already is not started.
  Future<void> start(int seconds, {RestPreview? preview, int? setId, DateTime? from}) async {
    if (seconds <= 0) return;
    final clock = _ref.read(clockProvider)();
    final now = from != null && from.isBefore(clock) ? from : clock;
    final endsAt = now.add(Duration(seconds: seconds));
    if (!endsAt.isAfter(clock)) return stop();
    _restSetId = setId;
    await _ref.read(settingsControllerProvider).setRestTimer(endsAt, seconds);
    await _ref.read(notificationServiceProvider).scheduleRestDone(endsAt);
    if (preview == null) {
      _activity = null;
      _ref.read(workoutActivitySyncProvider).refresh();
      return;
    }
    _activity = RestActivity(
      workoutName: preview.workoutName,
      exerciseName: preview.exerciseName,
      nextTarget: preview.nextTarget,
      startsAt: now,
      endsAt: endsAt,
    );
    _ref.read(workoutActivitySyncProvider).refresh();
  }

  /// Back in the foreground: show the Live Activity again if iOS let it go.
  Future<void> resync() async => _ref.read(workoutActivitySyncProvider).refresh(force: true);

  Future<void> adjust(int deltaSeconds) async {
    final s = _ref.read(currentSettingsProvider);
    final endsAt = s.restEndsAt;
    if (endsAt == null) return;
    final next = endsAt.add(Duration(seconds: deltaSeconds));
    final now = _ref.read(clockProvider)();
    if (!next.isAfter(now)) return stop();
    await _ref.read(settingsControllerProvider).setRestTimer(next, (s.restTotalSeconds ?? 0) + deltaSeconds);
    await _ref.read(notificationServiceProvider).scheduleRestDone(next);
    final a = _activity;
    if (a != null) {
      _activity = a.withEnd(next);
      _ref.read(workoutActivitySyncProvider).refresh();
    }
  }

  /// When the running rest was skipped (null if it wasn't): the rest taken ends there, not at the next ✓.
  DateTime? _skippedAt;

  /// The skip time, once, if it came after [since] (the previous set's ✓).
  DateTime? takeSkip(DateTime since) {
    final at = _skippedAt;
    _skippedAt = null;
    return at != null && at.isAfter(since) ? at : null;
  }

  /// Skip: ends the rest now and remembers when, for the rest marker between sets.
  Future<void> skip() async {
    _skippedAt = _ref.read(clockProvider)();
    await stop();
  }

  /// Rest over, skipped, the next set started or the workout finished: timer, notification and Live Activity go.
  Future<void> stop() async {
    _activity = null;
    _restSetId = null;
    await _ref.read(settingsControllerProvider).setRestTimer(null, null);
    await _ref.read(notificationServiceProvider).cancelRest();
    _ref.read(workoutActivitySyncProvider).refresh();
  }
}

/// The workout header's clock: elapsed time, or "REST 1:26" while resting (tap for the rest sheet).
/// Buzzes once when the rest ends; the local notification covers a locked phone.
class WorkoutClock extends ConsumerStatefulWidget {
  const WorkoutClock({super.key, required this.startedAt, this.ringKey});
  final DateTime startedAt;

  /// The rest ring's place: where the ring of the ticked set lands.
  final GlobalKey? ringKey;

  @override
  ConsumerState<WorkoutClock> createState() => _WorkoutClockState();
}

class _WorkoutClockState extends ConsumerState<WorkoutClock> {
  Timer? _tick;
  bool _buzzed = false;

  /// Fable idea "Feel the rest end": the last seconds of a rest tick under the thumb (3, 2, 1), so the end of the rest is felt
  /// coming without looking at the phone. One tick per second per rest, whichever clock is on screen (the logger's and the mini
  /// bar's can both be alive). Set to 0 to switch the countdown off.
  static const countdownFrom = 3;
  static String? _lastTick;

  /// How many rests have ended while this clock was showing: each one flashes the clock.
  int _ended = 0;

  void _countdown(DateTime endsAt, Duration remaining) {
    final left = (remaining.inMilliseconds / 1000).ceil();
    if (left < 1 || left > countdownFrom) return;
    final key = '${endsAt.millisecondsSinceEpoch}-$left';
    if (_lastTick == key) return;
    _lastTick = key;
    Haptics.countdown();
  }

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(currentSettingsProvider);
    final now = ref.watch(clockProvider)();
    final endsAt = s.restEndsAt;
    final remaining = endsAt?.difference(now);
    if (endsAt == null) _buzzed = false;
    if (remaining != null && remaining.inMilliseconds <= 0) {
      if (!_buzzed) {
        _buzzed = true;
        _ended++;
        Haptics.milestone();
        WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(restTimerProvider).stop());
      }
    }
    final resting = remaining != null && remaining.inMilliseconds > 0;
    if (resting) _countdown(endsAt!, remaining);
    final t = context.tokens;
    final text = resting ? 'REST ${formatClock(remaining)}' : formatClock(now.difference(widget.startedAt));
    // Resting: a mint pill with a circular ring that drains with the rest; otherwise the workout clock.
    final total = (s.restTotalSeconds ?? 1).clamp(1, 3600);
    final left = resting ? (remaining.inMilliseconds / (total * 1000)).clamp(0.0, 1.0) : 0.0;
    return Pressable(
      key: const ValueKey('workout-clock'),
      onTap: resting ? () => showRestSheet(context) : null,
      semanticLabel: resting ? 'Rest timer, ${formatClock(remaining)} left' : null,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Center(
          widthFactor: 1,
          // Rest over: a ring leaves the clock (with the heavy haptic). The pill and its ring open and close.
          child: Burst(
            trigger: _ended == 0 ? null : _ended,
            radius: 46,
            sparks: 0,
            child: AnimatedContainer(
              duration: motion(context, Motion.quick),
              curve: Motion.even,
              padding: EdgeInsets.fromLTRB(resting ? 8 : 4, 5, resting ? 12 : 4, 5),
              decoration: BoxDecoration(color: t.mint.withValues(alpha: resting ? 0.16 : 0), borderRadius: BorderRadius.circular(Radii.pill)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Reveal(
                  axis: Axis.horizontal,
                  child: !resting
                      ? null
                      : Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ValueListenableBuilder<bool>(
                            valueListenable: RestFlight.flying,
                            builder: (_, flying, child) => Opacity(opacity: flying && widget.ringKey != null ? 0 : 1, child: child),
                            child: SRing(key: widget.ringKey, value: left, size: 22, stroke: 3, color: t.mint, track: t.mint.withValues(alpha: 0.25), animate: false),
                          ),
                        ),
                ),
                Swap(
                  id: resting,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    text,
                    maxLines: 1,
                    softWrap: false,
                    style: AppType.title.copyWith(fontSize: resting ? 16 : 18, color: resting ? t.mint : t.text, fontFeatures: AppType.tabular),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Small sheet with the progress ring, −15 / +15 and Skip. Never full screen.
Future<void> showRestSheet(BuildContext context) => showAppSheet<void>(
      context: context,
      builder: (_) => const _RestSheet(),
    );

class _RestSheet extends ConsumerStatefulWidget {
  const _RestSheet();

  @override
  ConsumerState<_RestSheet> createState() => _RestSheetState();
}

class _RestSheetState extends ConsumerState<_RestSheet> {
  Timer? _tick;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(currentSettingsProvider);
    final endsAt = s.restEndsAt;
    final controller = ref.read(restTimerProvider);
    if (endsAt == null) {
      // Rest ended or was skipped: close this sheet once (never the route under it).
      if (!_closing) {
        _closing = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) Navigator.of(context).pop();
        });
      }
      return const SizedBox(height: 120);
    }
    final remaining = endsAt.difference(ref.watch(clockProvider)());
    final total = (s.restTotalSeconds ?? 1).clamp(1, 3600);
    final progress = (1 - remaining.inMilliseconds / (total * 1000)).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Row(
        children: [
          SRing(
            value: progress,
            size: 76,
            stroke: 7,
            child: Text(formatClock(remaining.isNegative ? Duration.zero : remaining), style: AppType.number.copyWith(fontSize: 18)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Expanded(child: SButton(label: '−15', compact: true, variant: SButtonVariant.secondary, haptic: false, onPressed: () => controller.adjust(-15))),
              const SizedBox(width: 8),
              Expanded(child: SButton(label: '+15', compact: true, variant: SButtonVariant.secondary, haptic: false, onPressed: () => controller.adjust(15))),
              const SizedBox(width: 8),
              Expanded(flex: 2, child: SButton(label: 'Skip', compact: true, onPressed: controller.skip)),
            ]),
          ),
        ],
      ),
    );
  }
}
