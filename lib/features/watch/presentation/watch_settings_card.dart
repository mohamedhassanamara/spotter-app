import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../router.dart';
import '../data/watch_providers.dart';
import '../domain/watch_state.dart';

/// Settings → Apple Watch: is the Watch app installed and reachable, when it was last synced, and Sync now.
class WatchSettingsCard extends ConsumerStatefulWidget {
  const WatchSettingsCard({super.key});

  @override
  ConsumerState<WatchSettingsCard> createState() => _WatchSettingsCardState();
}

class _WatchSettingsCardState extends ConsumerState<WatchSettingsCard> {
  var _syncing = false;
  String? _result;
  var _failed = false;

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
        _ => 'Could not hand anything to the Watch. Open Spotter once on the Watch, then try again, or carry on phone-only.',
      };
      _failed = how != 'context' && how != 'file' && how != 'busy';
    });
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(watchStatusProvider);
    final sync = ref.watch(watchSyncProvider);
    final now = ref.watch(clockProvider)();
    final info = describeWatchState(supported: status.supported, paired: status.paired, appInstalled: status.appInstalled, reachable: status.reachable, everSynced: sync.at != null);
    final fixes = {...info.fixes, if (_failed) ...fixesAfterFailedSync(appInstalled: status.appInstalled)};
    return AppCard(
      key: const ValueKey('watch-card'),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        ListTile(
          leading: const Icon(Icons.watch_rounded),
          title: const Text('Apple Watch'),
          subtitle: Text(info.text, key: const ValueKey('watch-state')),
        ),
        // A plain row (text takes the free width, the button its own size): a button in a ListTile's trailing slot can swallow the tile.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(describeSync(sync, now), key: const ValueKey('watch-last-sync'), style: const TextStyle(fontWeight: FontWeight.w600)),
                if (_result != null) Padding(padding: const EdgeInsets.only(top: 2), child: Text(_result!, key: const ValueKey('watch-sync-result'), style: const TextStyle(color: AppColors.textSecondary, fontSize: 13))),
              ]),
            ),
            const SizedBox(width: 12),
            SButton(key: const ValueKey('watch-sync-now'), label: _failed ? 'Try again' : 'Sync now', compact: true, expand: false, variant: SButtonVariant.secondary, busy: _syncing, onPressed: _syncing || !status.appInstalled ? null : _sync),
          ]),
        ),
        if (fixes.contains(WatchFix.install) || fixes.contains(WatchFix.phoneOnly))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(spacing: 8, runSpacing: 4, children: [
              if (fixes.contains(WatchFix.install)) OutlinedButton(key: const ValueKey('watch-install'), onPressed: () => _installHelp(context), child: const Text('How to install')),
              if (fixes.contains(WatchFix.phoneOnly)) OutlinedButton(key: const ValueKey('watch-phone-only'), onPressed: () => context.go(Routes.cardio), child: const Text('Phone-only cardio')),
            ]),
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

  Future<void> _installHelp(BuildContext context) => showAppDialog<void>(
        context: context,
        builder: (ctx) => AppDialog(
          stacked: true,
          title: 'Install Spotter on your Watch',
          message: 'On the iPhone: open the Watch app → My Watch → scroll to Available Apps → Spotter → Install. If it is not listed, update Spotter on the iPhone and check that the Watch is on watchOS 10 or later.',
          actions: [
            SButton(key: const ValueKey('watch-open-watch-app'), label: 'Open the Watch app', onPressed: () async {
              Navigator.pop(ctx);
              try {
                await launchUrl(Uri.parse('itms-watch://'));
              } catch (_) {}
            }),
            SButton(key: const ValueKey('watch-install-close'), label: 'Close', variant: SButtonVariant.text, onPressed: () => Navigator.pop(ctx)),
          ],
        ),
      );
}
