import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_providers.dart';
import '../core/ui/ui.dart';
import '../features/cardio/data/live_session_controller.dart';
import '../features/cardio/data/watch_session_controller.dart';
import '../features/cardio/domain/watch_link.dart';
import '../features/cardio/domain/session_text.dart';
import '../features/workout/presentation/rest_timer.dart';
import '../router.dart';

/// Sits just above the tab bar while a workout is running minimized (lifting or cardio): routine name, elapsed time or rest countdown;
/// a tap returns to the workout. It animates in and out ([Motion.medium]).
class LiveWorkoutBar extends ConsumerWidget {
  const LiveWorkoutBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lifting = ref.watch(activeSessionProvider).value;
    final cardio = ref.watch(liveSessionProvider);
    final bars = <Widget>[
      if (lifting != null)
        _Bar(
          key: const ValueKey('mini-workout-bar'),
          icon: Icons.fitness_center_rounded,
          title: lifting.session.name,
          clock: WorkoutClock(startedAt: lifting.session.startedAt),
          onTap: () => context.push(Routes.workout),
        ),
      if (cardio != null && !cardio.finished)
        _Bar(
          key: const ValueKey('mini-cardio-bar'),
          icon: Icons.favorite_rounded,
          title: sessionTitle(cardio.session),
          clock: Row(mainAxisSize: MainAxisSize.min, children: [
            if (_watchLabel(ref.watch(watchSessionProvider).link) case final label?) ...[
              Text(label.$1, key: const ValueKey('mini-watch-state'), style: AppType.caption.copyWith(color: label.$2)),
              const SizedBox(width: 8),
            ],
            Text(_clock(cardio.elapsed) + (cardio.paused ? ' · paused' : ''), style: AppType.title.copyWith(color: AppColors.primary, fontFeatures: AppType.tabular)),
          ]),
          onTap: () => context.push(Routes.cardioSession),
        ),
    ];
    return AnimatedSize(
      duration: motion(context, Motion.medium),
      curve: Motion.enter,
      alignment: Alignment.bottomCenter,
      child: Column(mainAxisSize: MainAxisSize.min, children: [for (final b in bars) Padding(padding: const EdgeInsets.only(bottom: 8), child: b)]),
    );
  }

  /// The Watch's connection, in a word, on the bar (nothing while there is no Watch session).
  static (String, Color)? _watchLabel(WatchLinkState link) => switch (link) {
        WatchLinkState.live => ('Watch', AppColors.primary),
        WatchLinkState.connecting => ('Waiting for Watch…', AppColors.textSecondary),
        WatchLinkState.reconnecting => ('Reconnecting…', AppColors.warning),
        WatchLinkState.lost => ('Watch lost', AppColors.danger),
        WatchLinkState.idle => null,
      };

  static String _clock(int seconds) {
    final m = seconds ~/ 60, s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
}

class _Bar extends StatelessWidget {
  const _Bar({super.key, required this.icon, required this.title, required this.clock, required this.onTap});
  final IconData icon;
  final String title;
  final Widget clock;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Pressable(
      onTap: () {
        HapticFeedback.lightImpact();
        onTap();
      },
      semanticLabel: 'Return to workout: $title',
      child: Container(
        height: 56,
        padding: const EdgeInsets.fromLTRB(10, 0, 14, 0),
        decoration: BoxDecoration(color: t.raised, borderRadius: BorderRadius.circular(Radii.card), boxShadow: t.tabBarShadow),
        child: Row(children: [
          IconChip(icon: icon, color: t.mint, size: 36),
          const SizedBox(width: 12),
          Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppType.title.copyWith(color: t.text))),
          clock,
          const SizedBox(width: 6),
          Icon(Icons.keyboard_arrow_up_rounded, color: t.textSecondary),
        ]),
      ),
    );
  }
}
