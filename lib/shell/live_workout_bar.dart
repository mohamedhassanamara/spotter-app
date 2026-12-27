import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../app_providers.dart';
import '../core/ui/ui.dart';
import '../features/workout/presentation/rest_timer.dart';
import '../router.dart';

/// Sits just above the tab bar while a lifting workout is running minimized: routine name, elapsed time or rest countdown;
/// a tap returns to the workout. Cardio has no bar: a session sent to the Watch shows as "In progress" on Home and the Cardio tab. It opens and closes in place ([Motion.medium]).
class LiveWorkoutBar extends ConsumerWidget {
  const LiveWorkoutBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lifting = ref.watch(activeSessionProvider).value;
    return Reveal(
      duration: Motion.medium,
      child: lifting == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(bottom: 8),
              // The logger shrinks into this bar and grows out of it.
              child: KeyedSubtree(
                key: workoutPlace.home,
                child: _Bar(
                  key: const ValueKey('mini-workout-bar'),
                  icon: Icons.fitness_center_rounded,
                  title: lifting.session.name,
                  clock: WorkoutClock(startedAt: lifting.session.startedAt),
                  onTap: () => context.push(Routes.workout),
                ),
              ),
            ),
    );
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
        Haptics.tap();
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
