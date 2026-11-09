import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../router.dart';
import '../../../core/ui/ui.dart';
import '../../watch/data/watch_providers.dart';
import '../data/routine_repository.dart';

/// Starts a session (from a routine or empty) and opens the active workout.
/// If a session is already running, it is resumed instead.
Future<void> startWorkout(BuildContext context, WidgetRef ref, {RoutineWithExercises? routine}) async {
  final sessions = ref.read(sessionRepositoryProvider);
  // A workout started on the Watch is mirrored here; a second one is not started from the phone.
  if (ref.read(watchWorkoutRunningProvider)) {
    await showWatchRunningDialog(context);
    return;
  }
  if (await sessions.activeSession() != null) {
    if (context.mounted) context.push(Routes.workout);
    return;
  }
  final catalog = await ref.read(catalogProvider.future);
  final coach = await ref.read(coachContextBuilderProvider)();
  final name = routine?.routine.name ?? '${DateFormat('EEEE').format(coach.now)} workout';
  final program = await ref.read(programProvider.future);
  final id = await sessions.start(name: name, coach: coach, catalog: catalog, routine: routine, program: program);
  ref.read(frozenCoachProvider.notifier).freeze(id, coach); // the plan stays as it was at the start
  if (context.mounted) context.push(Routes.workout);
}

/// The routine after the one used most recently (cycling), or the first routine.
RoutineWithExercises? nextRoutine(List<RoutineWithExercises> routines, int? lastRoutineId) {
  if (routines.isEmpty) return null;
  final idx = routines.indexWhere((r) => r.routine.id == lastRoutineId);
  if (idx < 0) return routines.first;
  return routines[(idx + 1) % routines.length];
}

/// "A workout is running on your Watch": shown instead of starting a second workout on the phone.
Future<void> showWatchRunningDialog(BuildContext context) => showAppDialog<void>(
      context: context,
      builder: (ctx) => AppDialog(
        title: 'A workout is running on your Watch',
        message: 'Finish or discard it on the Watch first. You can follow it live here.',
        actions: [
          SButton(key: const ValueKey('watch-running-ok'), label: 'OK', compact: true, onPressed: () => Navigator.pop(ctx)),
        ],
      ),
    );
