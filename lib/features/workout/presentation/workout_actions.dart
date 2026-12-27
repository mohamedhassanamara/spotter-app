import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../app_providers.dart';
import '../../../router.dart';
import '../../cardio/data/cardio_live.dart';
import '../data/routine_repository.dart';

/// Starts a session (from a routine or empty) and opens the active workout.
/// If a session is already running, it is resumed instead.
Future<void> startWorkout(BuildContext context, WidgetRef ref, {RoutineWithExercises? routine}) async {
  final sessions = ref.read(sessionRepositoryProvider);
  if (await sessions.activeSession() != null) {
    if (context.mounted) _open(context);
    return;
  }
  // One thing at a time: a cardio session that is running comes first.
  if (await ref.read(cardioRunnerProvider).current() != null) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Finish your cardio session first.')));
    context.push(Routes.cardioLive);
    return;
  }
  await prepareWorkout(ref.read, routine: routine);
  if (context.mounted) _open(context);
}

/// Creates the running workout without opening it, and returns its id.
Future<int> prepareWorkout(T Function<T>(ProviderListenable<T>) read, {RoutineWithExercises? routine, String? name}) async {
  final catalog = await read(catalogProvider.future);
  final coach = await read(coachContextBuilderProvider)();
  final title = routine?.routine.name ?? name ?? '${DateFormat('EEEE').format(coach.now)} workout';
  final program = await read(programProvider.future);
  final id = await read(sessionRepositoryProvider).start(name: title, coach: coach, catalog: catalog, routine: routine, program: program);
  read(frozenCoachProvider.notifier).freeze(id, coach); // the plan stays as it was at the start
  return id;
}

/// The logger grows out of the card (or row) whose [context] this is.
void _open(BuildContext context) {
  workoutPlace.from(context);
  context.push(Routes.workout);
}

/// The routine after the one used most recently (cycling), or the first routine.
RoutineWithExercises? nextRoutine(List<RoutineWithExercises> routines, int? lastRoutineId) {
  if (routines.isEmpty) return null;
  final idx = routines.indexWhere((r) => r.routine.id == lastRoutineId);
  if (idx < 0) return routines.first;
  return routines[(idx + 1) % routines.length];
}
