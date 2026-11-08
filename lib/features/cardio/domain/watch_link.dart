/// The connection between the phone and the Watch app during a cardio session, as a small pure state machine (the clock is passed in).
///
///   idle ──start──▶ connecting ──data──▶ live ──silence──▶ reconnecting ──too many tries──▶ lost
///                       │                  ▲                    │                             │
///                       └─ no answer ─▶ lost                    └──────────── data ───────────┴──▶ live
///
/// The Watch never stops recording because the link is down: this machine only decides what the phone says and when it asks again.
enum WatchLinkState { idle, connecting, live, reconnecting, lost }

/// What the platform layer should do.
enum WatchLinkAction {
  /// Ask the Watch again: start the Watch app (while connecting), or request a snapshot and the mirror (while reconnecting).
  retry,
}

class WatchLinkMachine {
  WatchLinkMachine({
    this.staleAfter = const Duration(seconds: 8),
    this.connectTimeout = const Duration(seconds: 40),
    this.connectRetryEvery = const Duration(seconds: 10),
    this.backoff = const [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 4), Duration(seconds: 8), Duration(seconds: 15), Duration(seconds: 30)],
    this.maxAttempts = 8,
  });

  /// No message for this long while live: the link is considered down.
  final Duration staleAfter;

  /// The Watch never answered the start request: give up and offer "Continue on phone only".
  final Duration connectTimeout;
  final Duration connectRetryEvery;
  final List<Duration> backoff;
  final int maxAttempts;

  WatchLinkState state = WatchLinkState.idle;

  /// Retries made in the current reconnecting spell.
  int attempts = 0;

  /// The link has been live at least once in this session (the message for [WatchLinkState.lost] differs).
  bool everLive = false;

  DateTime? _startedAt;
  DateTime? _lastDataAt;
  DateTime? _nextRetryAt;

  DateTime? get lastDataAt => _lastDataAt;

  /// The phone asked the Watch to start the session.
  void start(DateTime now) {
    state = WatchLinkState.connecting;
    attempts = 0;
    everLive = false;
    _startedAt = now;
    _lastDataAt = null;
    _nextRetryAt = now.add(connectRetryEvery);
  }

  /// A message from the Watch arrived (state, heart rate, reply to a snapshot request).
  void onData(DateTime now) {
    if (state == WatchLinkState.idle) return;
    state = WatchLinkState.live;
    everLive = true;
    attempts = 0;
    _lastDataAt = now;
    _nextRetryAt = null;
  }

  /// Call about once a second.
  List<WatchLinkAction> tick(DateTime now) {
    switch (state) {
      case WatchLinkState.idle || WatchLinkState.lost:
        return const [];
      case WatchLinkState.connecting:
        if (now.difference(_startedAt!) >= connectTimeout) {
          state = WatchLinkState.lost;
          return const [];
        }
        if (_nextRetryAt != null && !now.isBefore(_nextRetryAt!)) {
          _nextRetryAt = now.add(connectRetryEvery);
          return const [WatchLinkAction.retry];
        }
        return const [];
      case WatchLinkState.live:
        if (_lastDataAt != null && now.difference(_lastDataAt!) > staleAfter) {
          state = WatchLinkState.reconnecting;
          attempts = 0;
          _nextRetryAt = now.add(backoff.first);
        }
        return const [];
      case WatchLinkState.reconnecting:
        if (_nextRetryAt != null && !now.isBefore(_nextRetryAt!)) {
          attempts++;
          if (attempts > maxAttempts) {
            state = WatchLinkState.lost;
            _nextRetryAt = null;
            return const [];
          }
          _nextRetryAt = now.add(backoff[attempts < backoff.length ? attempts : backoff.length - 1]);
          return const [WatchLinkAction.retry];
        }
        return const [];
    }
  }

  /// The "Reconnect" button: ask now and start the backoff again.
  List<WatchLinkAction> manualReconnect(DateTime now) {
    if (state == WatchLinkState.idle) return const [];
    if (state == WatchLinkState.connecting) {
      _nextRetryAt = now.add(connectRetryEvery);
      return const [WatchLinkAction.retry];
    }
    state = WatchLinkState.reconnecting;
    attempts = 0;
    _nextRetryAt = now.add(backoff.first);
    return const [WatchLinkAction.retry];
  }

  /// The Watch became reachable (WatchConnectivity): do not wait for the next backoff step.
  List<WatchLinkAction> onReachability(bool reachable, DateTime now) {
    if (!reachable) return const [];
    if (state == WatchLinkState.reconnecting || state == WatchLinkState.lost || state == WatchLinkState.connecting) {
      if (state == WatchLinkState.lost) {
        state = WatchLinkState.reconnecting;
        attempts = 0;
      }
      _nextRetryAt = now.add(state == WatchLinkState.connecting ? connectRetryEvery : backoff.first);
      return const [WatchLinkAction.retry];
    }
    return const [];
  }

  void end() {
    state = WatchLinkState.idle;
    _nextRetryAt = null;
  }
}
