
import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import '../../cardio/data/health_access.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app_providers.dart';
import '../../../core/ui/ui.dart';
import '../../../core/widgets/common.dart';
import '../../../router.dart';

final _tableCountsProvider = FutureProvider.autoDispose<Map<String, int>>((ref) async {
  final db = ref.watch(databaseProvider);
  return {
    'exercises': await db.exercises.count().getSingle(),
    'routines': await db.routines.count().getSingle(),
    'sessions': await db.sessions.count().getSingle(),
    'session_exercises': await db.sessionExercises.count().getSingle(),
    'workout_sets': await db.workoutSets.count().getSingle(),
    'daily_metrics': await db.dailyMetrics.count().getSingle(),
    'body_weights': await db.bodyWeights.count().getSingle(),
    'ego_freezes': await db.egoFreezes.count().getSingle(),
    'xp_events': await db.xpEvents.count().getSingle(),
    'achievements_unlocked': await db.achievementsUnlocked.count().getSingle(),
    'quests': await db.quests.count().getSingle(),
  };
});

/// Hidden developer tools. Only routed in debug builds.
class DebugMenuScreen extends ConsumerStatefulWidget {
  const DebugMenuScreen({super.key});

  @override
  ConsumerState<DebugMenuScreen> createState() => _DebugMenuScreenState();
}

class _DebugMenuScreenState extends ConsumerState<DebugMenuScreen> {
  String? _status;
  bool _busy = false;

  Future<void> _run(String label, Future<String> Function() job) async {
    setState(() {
      _busy = true;
      _status = '$label…';
    });
    try {
      final result = await job();
      if (mounted) setState(() => _status = result);
    } catch (e) {
      if (mounted) setState(() => _status = '$label failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
      ref.invalidate(_tableCountsProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final counts = ref.watch(_tableCountsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Debug menu')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          if (_status != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: AppCard(
                borderColor: AppColors.warning,
                child: Row(children: [
                  if (_busy) ...[
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.5)),
                    const SizedBox(width: 12),
                  ],
                  Expanded(child: Text(_status!)),
                ]),
              ),
            ),
          const SectionHeader('Health'),
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.calculate_outlined),
                title: const Text('Recompute readiness'),
                subtitle: const Text('Re-scores every stored day'),
                onTap: _busy
                    ? null
                    : () => _run('Recomputing', () async {
                          await ref.read(readinessRepositoryProvider).recomputeScores(sinceDays: 365, now: DateTime.now());
                          return 'Readiness recomputed';
                        }),
              ),
              ListTile(
                leading: Icon(Icons.error_outline_rounded, color: AppColors.danger),
                title: const Text('Error log'),
                subtitle: const Text('Every recorded error, with Copy all'),
                onTap: () => context.push(Routes.errorLog),
              ),
              ListTile(
                key: const ValueKey('vo2-diagnostics-tile'),
                leading: const Icon(Icons.monitor_heart_outlined),
                title: const Text('VO2 max diagnostics'),
                subtitle: const Text('Permission request result, samples found, latest sample'),
                onTap: () => showVo2Diagnostics(context, ref),
              ),
              ListTile(
                key: const ValueKey('animation-lab-tile'),
                leading: const Icon(Icons.whatshot_rounded),
                title: const Text('Animation lab'),
                subtitle: const Text('The three streak flames, at 32 and 300 pt'),
                onTap: () => context.push(Routes.animationLab),
              ),
              ListTile(
                key: const ValueKey('component-gallery-tile'),
                leading: const Icon(Icons.widgets_rounded),
                title: const Text('Component gallery'),
                subtitle: const Text('Every component of the redesign'),
                onTap: () => context.push(Routes.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.shield_rounded),
                title: const Text('Rank badges & rank-up preview'),
                onTap: () => context.push(Routes.badgeGallery),
              ),
              ListTile(
                key: const ValueKey('mascot-lab-tile'),
                leading: const Icon(Icons.emoji_emotions_rounded),
                title: const Text('Mascot lab'),
                subtitle: const Text('Spotter concepts, every state, live rig'),
                onTap: () => context.push(Routes.mascotLab),
              ),
              ListTile(
                key: const ValueKey('engine-gallery-tile'),
                leading: const Icon(Icons.local_fire_department_rounded),
                title: const Text('Engine forms'),
                subtitle: const Text('All seven Engine orbs and the three levels'),
                onTap: () => context.push(Routes.engineGallery),
              ),
              ListTile(
                key: const ValueKey('badge-sheet-tile'),
                leading: const Icon(Icons.grid_view_rounded),
                title: const Text('Badge sheet'),
                subtitle: const Text('Every tier with its three divisions side by side'),
                onTap: () => context.push(Routes.badgeSheet),
              ),
            ]),
          ),
          const SectionHeader('Table row counts'),
          AppCard(
            child: AsyncBody(
              value: counts,
              builder: (m) => Column(children: [
                for (final e in m.entries)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Expanded(child: Text(e.key, style: TextStyle(color: AppColors.textSecondary))),
                      Text('${e.value}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    ]),
                  ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}
