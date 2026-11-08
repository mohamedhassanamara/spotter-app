import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../data/live_session_controller.dart';
import '../data/watch_session_controller.dart';
import '../domain/watch_link.dart';

/// The Watch connection on the session screen: connecting ("Waiting for Watch…"), live, reconnecting, lost. The Watch keeps recording
/// whatever the link does; this says so, and offers Retry / Reconnect and (only while it never answered) "Continue on phone only".
class WatchStatusCard extends ConsumerWidget {
  const WatchStatusCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(watchSessionProvider);
    if (!w.active) return const SizedBox.shrink();
    final t = context.tokens;
    final ctrl = ref.read(watchSessionProvider.notifier);
    final (title, detail, color) = switch (w.link) {
      WatchLinkState.connecting => (
          'Waiting for Watch…',
          'Wake and unlock your Watch. If Spotter does not open on it by itself, open it there.',
          t.textSecondary,
        ),
      WatchLinkState.live => (
          'Watch live',
          w.latency.inSeconds >= 3 ? 'Delayed by ${w.latency.inSeconds} s: go by feel too.' : 'Heart rate and the plan run on your Watch.',
          t.mint,
        ),
      WatchLinkState.reconnecting => (
          'Reconnecting to Watch…',
          'The Watch keeps recording. Time and data sync as soon as it is back.',
          AppColors.warning,
        ),
      WatchLinkState.lost => (
          w.everLive ? 'Watch connection lost' : 'Could not reach the Watch',
          w.everLive
              ? 'The Watch is still recording. Reconnect to sync, or end here: its data is saved to Health.'
              : 'It did not start. Check that the Spotter Watch app is installed, then retry, or continue on the phone alone.',
          AppColors.danger,
        ),
      WatchLinkState.idle => ('', '', t.textSecondary),
    };
    if (w.link == WatchLinkState.idle) return const SizedBox.shrink();
    final retry = w.link == WatchLinkState.connecting || w.link == WatchLinkState.reconnecting || w.link == WatchLinkState.lost;
    final phoneOnly = !w.everLive && (w.link == WatchLinkState.connecting || w.link == WatchLinkState.lost);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: SCard(
        key: ValueKey('watch-status-${w.link.name}'),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.watch_rounded, size: 20, color: color),
            const SizedBox(width: 8),
            Expanded(child: Text(title, key: const ValueKey('watch-status'), style: AppType.title.copyWith(fontSize: 15, color: color))),
          ]),
          const SizedBox(height: 4),
          Text(detail, style: AppType.caption.copyWith(color: t.textSecondary)),
          if (retry) ...[
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                child: SButton(
                  key: const ValueKey('watch-retry'),
                  label: w.link == WatchLinkState.connecting ? 'Retry' : 'Reconnect',
                  icon: Icons.refresh_rounded,
                  variant: SButtonVariant.secondary,
                  compact: true,
                  onPressed: ctrl.reconnect,
                ),
              ),
              if (phoneOnly) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: SButton(
                    key: const ValueKey('watch-phone-only'),
                    label: 'Phone only',
                    variant: SButtonVariant.text,
                    compact: true,
                    onPressed: () {
                      ctrl.continuePhoneOnly();
                      ref.read(liveSessionProvider.notifier).setWatch(false);
                    },
                  ),
                ),
              ],
            ]),
          ],
        ]),
      ),
    );
  }
}
