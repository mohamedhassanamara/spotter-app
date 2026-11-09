/// What the phone says about the Watch connection, and the way out of each state: no state is a dead end.
enum WatchFix {
  /// Steps to install the Spotter Watch app (and a button that opens the Watch app on the iPhone).
  install,

  /// "Sync now": queued until the Watch is in range, so it is offered even when unreachable.
  sync,

  /// Phone-only follow-along (steps and a timer, no heart rate): always possible.
  phoneOnly,
}

class WatchStateInfo {
  const WatchStateInfo(this.text, this.fixes);
  final String text;
  final List<WatchFix> fixes;
}

WatchStateInfo describeWatchState({required bool supported, required bool paired, required bool appInstalled, required bool reachable, required bool everSynced}) {
  if (!supported) return const WatchStateInfo('Not available on this device. Use the phone-only follow-along for cardio.', [WatchFix.phoneOnly]);
  if (!paired) return const WatchStateInfo('No Apple Watch paired. Everything works on the phone: phone-only follow-along for cardio, the logger for strength.', [WatchFix.phoneOnly]);
  if (!appInstalled) return const WatchStateInfo('Spotter is not installed on your Watch yet.', [WatchFix.install, WatchFix.phoneOnly]);
  if (!everSynced) return const WatchStateInfo('Installed, but nothing has been sent yet. Sync now to send your routines and plan.', [WatchFix.sync, WatchFix.phoneOnly]);
  if (!reachable) return const WatchStateInfo('Installed · not in range. The Watch works on its own; a sync goes through when it is back in range.', [WatchFix.sync, WatchFix.phoneOnly]);
  return const WatchStateInfo('Installed · reachable now', [WatchFix.sync]);
}

/// A failed sync is never just a sentence: the person can retry, install the app, or carry on phone-only.
List<WatchFix> fixesAfterFailedSync({required bool appInstalled}) => [WatchFix.sync, if (!appInstalled) WatchFix.install, WatchFix.phoneOnly];

/// Where the "Start on your Watch" screen stands: the session can always start; if the Watch cannot take it, say why and offer phone-only.
bool watchReadyForSession({required bool appInstalled, required bool everSynced}) => appInstalled && everSynced;
