import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/ui/ui.dart';
import '../data/cardio_providers.dart';
import '../data/cardio_settings.dart';

import '../data/live_session_controller.dart';

/// The "Display" menu of the live session: one place for the toggles that used to be four unlabeled header icons.
Future<void> showLiveDisplayMenu(BuildContext context) => showAppSheet<void>(
  context: context,
  constraints: const BoxConstraints(maxWidth: 560),
  builder: (_) => const _DisplayMenu(),
);

class _DisplayMenu extends ConsumerWidget {
  const _DisplayMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(currentCardioSettingsProvider);
    CardioSettingsController c() => ref.read(cardioSettingsControllerProvider);
    final t = context.tokens;
    Widget toggle(
      String key,
      String title,
      String subtitle,
      bool value,
      ValueChanged<bool> onChanged,
    ) => SwitchListTile(
      key: ValueKey(key),
      contentPadding: EdgeInsets.zero,
      title: Text(title, style: AppType.body),
      subtitle: Text(
        subtitle,
        style: AppType.caption.copyWith(color: t.textSecondary),
      ),
      value: value,
      onChanged: onChanged,
    );
    return AppSheet(
      key: const ValueKey('live-display-menu'),
      title: 'Display',
      children: [
        toggle(
          'live-menu-bigtext',
          'Big text',
          'Larger heart rate and timer',
          s.bigText,
          (v) => c().setBigText(v),
        ),
        toggle(
          'live-menu-sound',
          'Sound cues',
          'Beeps and spoken steps',
          s.cueSound,
          (v) => c().setCueSound(v),
        ),
        toggle(
          'live-menu-haptics',
          'Haptics',
          'Vibration at step changes',
          s.cueHaptics,
          (v) => c().setCueHaptics(v),
        ),
        toggle(
          'live-menu-awake',
          'Keep screen awake',
          'The screen stays on during the session',
          s.keepAwake,
          (v) {
            c().setKeepAwake(v);
            // Takes effect right away (the session set it when it started).
            ref.read(cueAudioProvider).keepAwake(v);
          },
        ),
        const SizedBox(height: 8),
        Text('Orientation', style: AppType.body),
        const SizedBox(height: 8),
        SSegmented<LiveOrientation>(
          segments: [
            for (final o in LiveOrientation.values)
              SSegment(o, o.label, key: ValueKey('live-orientation-${o.name}')),
          ],
          selected: s.orientation,
          onChanged: (o) => c().setOrientation(o),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Auto follows how you hold the phone. Only this screen rotates.',
            style: AppType.caption.copyWith(color: t.textSecondary),
          ),
        ),
      ],
    );
  }
}
