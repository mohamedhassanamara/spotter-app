import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../domain/max_hr.dart';
import '../domain/plan_models.dart';
import '../domain/watch_link.dart';
import '../domain/watch_messages.dart';
import '../domain/zones.dart';
import 'cardio_history_providers.dart';
import 'cardio_providers.dart';
import 'cardio_zones.dart';
import 'live_session_controller.dart';
import 'watch_session_service.dart';

final watchSessionServiceProvider = Provider<WatchSessionService>((ref) => ChannelWatchSessionService());

/// What the session screen, the live bar and the heart-rate display need to know about the Watch.
class WatchSessionInfo {
  const WatchSessionInfo({
    this.active = false,
    this.link = WatchLinkState.idle,
    this.everLive = false,
    this.phoneOnly = false,
    this.latest,
    this.latency = Duration.zero,
    this.endedByWatch = false,
  });

  /// A Watch session is being followed.
  final bool active;
  final WatchLinkState link;
  final bool everLive;

  /// The person chose to go on without the Watch.
  final bool phoneOnly;
  final WatchState? latest;

  /// How long the last message took to arrive (shown when it is noticeable).
  final Duration latency;

  /// The session ended (or was saved) on the Watch: the phone runs its after-workout flow.
  final bool endedByWatch;

  WatchSessionInfo copyWith({bool? active, WatchLinkState? link, bool? everLive, bool? phoneOnly, WatchState? latest, Duration? latency, bool? endedByWatch}) => WatchSessionInfo(
        active: active ?? this.active,
        link: link ?? this.link,
        everLive: everLive ?? this.everLive,
        phoneOnly: phoneOnly ?? this.phoneOnly,
        latest: latest ?? this.latest,
        latency: latency ?? this.latency,
        endedByWatch: endedByWatch ?? this.endedByWatch,
      );
}

/// Follows one Watch session: starts it, keeps the connection state ([WatchLinkMachine]), feeds the live heart rate and keeps the phone's
/// timeline in step with the Watch's (the Watch is the authority and never stops because the phone is away).
class WatchSessionController extends Notifier<WatchSessionInfo> {
  final _machine = WatchLinkMachine();
  Timer? _timer;
  StreamSubscription<WatchEvent>? _sub;
  String? _sid;
  Map<String, Object?>? _plan;
  final _samples = <HrSample>[];
  Completer<void>? _over;
  var _endRequestedHere = false;

  WatchSessionService get _service => ref.read(watchSessionServiceProvider);
  DateTime _now() => ref.read(clockProvider)();

  @override
  WatchSessionInfo build() {
    ref.onDispose(() {
      _timer?.cancel();
      _sub?.cancel();
    });
    return const WatchSessionInfo();
  }

  /// Heart-rate readings streamed from the Watch (the fallback for results when Health has not got them yet).
  List<HrSample> get samples => List.unmodifiable(_samples);

  String sidFor(String sessionKey, DateTime startedAt) => '$sessionKey@${startedAt.millisecondsSinceEpoch}';

  /// Starts following [sid] and asks the Watch to start. Returns whether the Watch app could be launched; either way the state machine
  /// goes on (connecting, with retries) and the phone's timers run.
  Future<bool> begin({required String sid, required PlannedSession session, required HrZones zones}) async {
    _reset();
    _sid = sid;
    _plan = watchPlanPayload(sid: sid, session: session, zones: zones);
    _machine.start(_now());
    state = const WatchSessionInfo(active: true, link: WatchLinkState.connecting);
    _listen();
    final ok = await _service.start(_plan!);
    return ok;
  }

  /// The phone was reopened mid-session: follow the Watch's running session [sid] again.
  void attach({required String sid}) {
    _reset();
    _sid = sid;
    _machine.start(_now());
    state = const WatchSessionInfo(active: true, link: WatchLinkState.connecting);
    _listen();
    _ask();
  }

  void _reset() {
    _timer?.cancel();
    _sub?.cancel();
    _samples.clear();
    _over = null;
    _endRequestedHere = false;
  }

  void _listen() {
    _sub = _service.events.listen(_onEvent);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
  }

  void _onEvent(WatchEvent e) {
    if (!state.active) return;
    switch (e) {
      case WatchStateEvent(:final state):
        if (state.sid != _sid) return;
        _onState(state);
      case WatchReachabilityEvent(:final reachable):
        _run(_machine.onReachability(reachable, _now()));
      case WatchMirrorEvent(:final connected):
        // The mirror dropped: ask for it again at once (the Watch keeps recording meanwhile).
        if (!connected && _machine.state == WatchLinkState.live) _ask();
    }
  }

  void _onState(WatchState s) {
    final now = _now();
    _machine.onData(now);
    final at = s.hrAtMs;
    if (s.hr != null && at != null) {
      final t = DateTime.fromMillisecondsSinceEpoch(at.round());
      if (_samples.isEmpty || _samples.last.at != t) _samples.add(HrSample(t, s.hr!));
    }
    final over = s.phase.isOver;
    // Resync the phone's timeline: after a reconnect it takes the Watch's elapsed time.
    ref.read(liveSessionProvider.notifier).applyWatch(s);
    // Ended here (the phone asked for it) or on the Watch: only the second runs the phone's after-workout flow by itself.
    final byWatch = over && !_endRequestedHere;
    state = state.copyWith(link: _machine.state, everLive: true, latest: s, latency: s.latency(now), endedByWatch: byWatch || state.endedByWatch);
    if ((s.phase == WatchPhase.saved || s.phase == WatchPhase.discarded) && _over != null && !_over!.isCompleted) _over!.complete();
  }

  void _tick() {
    if (!state.active) return;
    final before = _machine.state;
    _run(_machine.tick(_now()));
    if (_machine.state != before) state = state.copyWith(link: _machine.state, everLive: _machine.everLive);
  }

  void _run(List<WatchLinkAction> actions) {
    if (actions.contains(WatchLinkAction.retry)) _ask();
    if (state.link != _machine.state) state = state.copyWith(link: _machine.state);
  }

  /// Asks the Watch again: the mirror, a snapshot, and (before it ever answered) the start.
  void _ask() {
    _service.send(WatchCommand.mirror);
    _service.send(WatchCommand.snapshot);
    if (!_machine.everLive && _plan != null) _service.start(_plan!);
  }

  /// The "Reconnect" button.
  void reconnect() {
    _run(_machine.manualReconnect(_now()));
    state = state.copyWith(link: _machine.state);
  }

  /// "Continue on phone only" (only offered while the Watch never answered): the Watch is told to drop the session it may still be starting.
  void continuePhoneOnly() {
    _service.send(WatchCommand.discard);
    _machine.end();
    _timer?.cancel();
    state = state.copyWith(active: false, link: WatchLinkState.idle, phoneOnly: true);
  }

  void pause() => _service.send(WatchCommand.pause);
  void resume() => _service.send(WatchCommand.resume);

  /// End on the phone: the Watch ends and saves the workout (once), the phone waits briefly for it to say so, then the after-workout flow reads
  /// the data. Without a live link there is nothing to wait for.
  Future<void> endAndWait({Duration timeout = const Duration(seconds: 8)}) async {
    if (!state.active || state.phoneOnly) return;
    if (state.latest?.phase.isOver == true) return finishFollowing();
    _endRequestedHere = true;
    _over = Completer<void>();
    await _service.send(WatchCommand.end);
    if (_machine.state == WatchLinkState.live) {
      await _over!.future.timeout(timeout, onTimeout: () {});
    }
    finishFollowing();
  }

  /// The Watch ended the session itself: waits briefly until it says it has saved (or discarded) the workout, so Health has the data.
  Future<void> waitUntilSaved({Duration timeout = const Duration(seconds: 6)}) async {
    final p = state.latest?.phase;
    if (p == WatchPhase.saved || p == WatchPhase.discarded) return;
    _over ??= Completer<void>();
    await _over!.future.timeout(timeout, onTimeout: () {});
  }

  /// Abandoning the session: the Watch discards its workout.
  Future<void> discard() async {
    if (!state.active) return;
    _endRequestedHere = true;
    await _service.send(WatchCommand.discard);
    finishFollowing();
  }

  /// The session is over: stop following (the streamed samples stay until the next session).
  void finishFollowing() {
    _machine.end();
    _timer?.cancel();
    _sub?.cancel();
    state = const WatchSessionInfo();
  }

  /// At app start: if the phone was killed mid-session while the Watch was recording, reattach to the running Watch session.
  Future<bool> recover() async {
    if (state.active) return false;
    final status = await _service.status();
    if (!status.appInstalled) return false;
    final record = await ref.read(cardioSessionRepositoryProvider).watchActive().first;
    if (record == null || record.row.source != 'watch') return false;
    if (ref.read(liveSessionProvider) != null) return false;
    final sid = sidFor(record.planned.key, record.row.startedAt);
    attach(sid: sid);
    // Wait for the Watch's answer (up to 6 s): a running or paused session is picked up again; none means it ended while the phone was away.
    final snapshot = await _firstState(const Duration(seconds: 6));
    if (snapshot == null) {
      finishFollowing();
      return false;
    }
    final snap = await ref.read(cardioSnapshotProvider.future);
    final zones = zonesFor(snap, ref.read(currentCardioSettingsProvider), record.modality);
    await ref.read(liveSessionProvider.notifier).recover(record, zones, snapshot);
    return true;
  }

  Future<WatchState?> _firstState(Duration timeout) async {
    final c = Completer<WatchState?>();
    final sub = _service.events.listen((e) {
      if (e is WatchStateEvent && e.state.sid == _sid && !c.isCompleted) c.complete(e.state);
    });
    final r = await c.future.timeout(timeout, onTimeout: () => null);
    await sub.cancel();
    return r;
  }
}

final watchSessionProvider = NotifierProvider<WatchSessionController, WatchSessionInfo>(WatchSessionController.new);

/// A heart-rate reading with its source and how old it is. From the Watch it is live (seconds); from Health it can be minutes behind.
enum HrSource { watch, health }
