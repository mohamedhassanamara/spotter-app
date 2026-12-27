import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/surfaces.dart' show ListCard;
import '../../../core/widgets/common.dart';
import '../data/watch_channel.dart';
import '../data/watch_sync.dart';

/// Settings → Apple Watch: what is connected, and how it behaves in a workout.
class WatchSettingsCard extends ConsumerWidget {
  const WatchSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(watchStatusProvider), s = ref.watch(watchSettingsProvider).value ?? const WatchSettings();
    final (icon, title, body) = _state(status);
    Future<void> put(String key, bool v) => ref.read(databaseProvider).putSetting(key, '$v');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        key: const ValueKey('watch-status'),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, color: status.installed ? AppColors.primary : AppColors.textSecondary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: AppType.title),
              const SizedBox(height: 4),
              Text(body, style: AppType.bodyS.copyWith(color: AppColors.textSecondary)),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      ListCard(children: [
        SwitchListTile(
          key: const ValueKey('watch-follow'),
          value: s.follow,
          onChanged: (v) => put(WatchSettings.kFollow, v),
          title: const Text('Open on my Watch when I start'),
          subtitle: const Text('It shows your sets and rest, and records heart rate and calories.'),
        ),
        SwitchListTile(
          key: const ValueKey('watch-saver'),
          value: s.saver,
          onChanged: (v) => put(WatchSettings.kSaver, v),
          title: const Text('Save Watch battery in workouts'),
          subtitle: const Text('On when a workout starts, off when it ends. A plain dark screen, no live graph, and fewer updates to this iPhone. Heart rate and calories are still recorded.'),
        ),
        SwitchListTile(
          key: const ValueKey('watch-haptics'),
          value: s.haptics,
          onChanged: (v) => put(WatchSettings.kHaptics, v),
          title: const Text('Taps on the wrist'),
          subtitle: const Text('When a set is logged and when the rest is over.'),
        ),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 12, 4, 0),
        child: Text(
          'Apple does not let apps switch the Watch\'s own Low Power Mode. When you turn that on yourself, Spotter saves battery too until it is off again.',
          style: AppType.caption.copyWith(color: AppColors.textSecondary),
        ),
      ),
    ]);
  }

  (IconData, String, String) _state(WatchStatus s) {
    if (!s.supported || !s.paired) return (Icons.watch_off_outlined, 'No Apple Watch', 'Pair an Apple Watch with this iPhone to train from your wrist.');
    if (!s.installed) return (Icons.watch_outlined, 'Not on your Watch yet', 'Install Spotter from the Watch app on this iPhone, under Available Apps.');
    if (s.reachable) return (Icons.watch_rounded, 'Connected', 'Your Watch is showing Spotter now.');
    return (Icons.watch_rounded, 'Ready', 'Spotter is on your Watch. It connects when you open it or start a workout.');
  }
}
