import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../data/watch_providers.dart';

/// Settings → Apple Watch: is the Watch app installed and reachable, when it was last synced, and Sync now.
class WatchSettingsCard extends ConsumerStatefulWidget {
  const WatchSettingsCard({super.key});

  @override
  ConsumerState<WatchSettingsCard> createState() => _WatchSettingsCardState();
}

class _WatchSettingsCardState extends ConsumerState<WatchSettingsCard> {
  var _syncing = false;
  String? _result;

  Future<void> _sync() async {
    setState(() {
      _syncing = true;
      _result = null;
    });
    await ref.read(watchStatusProvider.notifier).refresh();
    final how = await ref.read(watchSyncProvider.notifier).syncNow();
    if (!mounted) return;
    setState(() {
      _syncing = false;
      _result = switch (how) {
        'context' || 'file' => 'Sent. The Watch picks it up in the background.',
        'busy' => 'A sync is already running.',
        _ => 'Could not reach the Watch app. Open it once on the Watch, then try again.',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(watchStatusProvider);
    final sync = ref.watch(watchSyncProvider);
    final now = ref.watch(clockProvider)();
    final state = !status.supported
        ? 'Not available on this device'
        : !status.paired
            ? 'No Apple Watch paired'
            : !status.appInstalled
                ? 'Spotter is not installed on your Watch'
                : status.reachable
                    ? 'Installed · reachable now'
                    : 'Installed · not in range (it still works on its own)';
    return AppCard(
      key: const ValueKey('watch-card'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.watch_rounded),
          title: const Text('Apple Watch'),
          subtitle: Text(state, key: const ValueKey('watch-state')),
        ),
        ListTile(
          title: Text(describeSync(sync, now), key: const ValueKey('watch-last-sync')),
          subtitle: _result == null ? null : Text(_result!, key: const ValueKey('watch-sync-result')),
          trailing: SButton(key: const ValueKey('watch-sync-now'), label: 'Sync now', compact: true, variant: SButtonVariant.secondary, busy: _syncing, onPressed: _syncing || !status.appInstalled ? null : _sync),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Text(
            'Start on Watch = mirrored on your phone, and it works without the phone. Start on phone = phone only: no heart rate, nothing on the Watch.',
            key: ValueKey('watch-explainer'),
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
        ),
      ]),
    );
  }
}
