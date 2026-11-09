import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app_providers.dart';
import 'core/diagnostics/error_log.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/keyboard_dismisser.dart';
import 'features/cardio/data/cardio_lift_providers.dart';
import 'features/cardio/data/cardio_plan_repository.dart';
import 'features/watch/data/watch_cardio_merge.dart';
import 'features/cardio/data/cardio_session_actions.dart';
import 'features/cardio/data/health_access.dart';
import 'features/health_import/data/health_import_service.dart';
import 'features/cardio/data/workoutkit_service.dart';
import 'features/tutorials/presentation/exercise_demo.dart';
import 'features/watch/data/watch_providers.dart';
import 'features/workout/data/equipment_sync.dart';
import 'features/workout/data/workout_activity_sync.dart';
import 'features/workout/presentation/rest_timer.dart';
import 'router.dart';

class SpotterApp extends ConsumerStatefulWidget {
  const SpotterApp({super.key});

  @override
  ConsumerState<SpotterApp> createState() => _SpotterAppState();
}

class _SpotterAppState extends ConsumerState<SpotterApp> {
  late final AppLifecycleListener _lifecycle;
  final _onboarded = ValueNotifier<bool>(false);
  GoRouter? _router;
  StreamSubscription<Map<Object?, Object?>>? _inboxSub;

  @override
  void initState() {
    super.initState();
    ref.listenManual(settingsProvider, (_, next) {
      final v = next.value?.onboarded;
      if (v != null) _onboarded.value = v;
    }, fireImmediately: true);
    // Exercise ↔ ExerciseDB matching and GIF prefetch for routine exercises (re-runs when routines change).
    ref.listenManual(mediaBootstrapProvider, (_, next) {
      if (next.hasError) ErrorLog.instance.recordCaught(next.error!, next.stackTrace ?? StackTrace.current);
    });
    // The streak's last-chance reminder follows the streak and the Settings toggle.
    ref.listenManual(streakReminderProvider, (_, plan) {
      final n = ref.read(notificationServiceProvider);
      _step(() => plan == null ? n.cancelStreakReminder() : n.scheduleStreakReminder(plan.at, body: plan.body));
    }, fireImmediately: true);
    // The workout's Live Activity follows the active session (sets ticked, exercises added) and the rest.
    ref.listenManual(activeSessionProvider, (_, _) => ref.read(workoutActivitySyncProvider).refresh(), fireImmediately: true);
    ref.listenManual(catalogProvider, (_, _) => ref.read(workoutActivitySyncProvider).refresh());
    // A Weight steps change (menu in a workout, or Settings → My gym equipment) re-snaps the running workout's sets that are not done yet.
    ref.listenManual(gymEquipmentProvider, (prev, next) {
      final a = prev?.value, b = next.value;
      if (a == null || b == null || a.encode() == b.encode()) return;
      _step(() => ref.read(equipmentSyncProvider).onGymChanged(b));
    });
    // The Watch works from a snapshot of routines, equipment, suggestions (they change after every workout) and the plan: any change re-syncs it.
    ref.listenManual(routinesProvider, (_, _) => ref.read(watchSyncProvider.notifier).schedule());
    ref.listenManual(gymEquipmentProvider, (_, _) => ref.read(watchSyncProvider.notifier).schedule());
    ref.listenManual(historyProvider, (_, _) => ref.read(watchSyncProvider.notifier).schedule());
    // What the Watch finished is merged into normal records, then its after-workout flow is shown (unless a phone workout is open).
    ref.listenManual(scheduledSessionsProvider, (_, _) => ref.read(watchSyncProvider.notifier).schedule());
    ref.listenManual(cardioPlanSpecProvider, (_, _) => ref.read(watchSyncProvider.notifier).schedule());
    ref.listenManual(pendingCardioAfterProvider, (_, id) {
      if (id == null || _router == null) return;
      ref.read(pendingCardioAfterProvider.notifier).set(null);
      _router!.push(Routes.cardioResult(id));
    });
    ref.listenManual(pendingAfterWorkoutProvider, (_, summary) {
      if (summary == null || _router == null || ref.read(activeSessionProvider).value != null) return;
      ref.read(lastSummaryProvider.notifier).set(summary);
      ref.read(pendingAfterWorkoutProvider.notifier).set(null);
      _router!.push(Routes.summary);
    });
    _inboxSub = ref.read(watchLinkProvider).events.listen((e) {
      if (e['type'] == 'inbox') _step(() => ref.read(watchInboxProvider).drain());
    });
    _lifecycle = AppLifecycleListener(onResume: () {
      ref.read(dayTickProvider.notifier).bump();
      _step(() => ref.read(watchInboxProvider).drain());
      _step(() => ref.read(healthImportProvider).onLaunch());
      ref.read(watchSyncProvider.notifier).schedule();
      _step(() => ref.read(restTimerProvider).resync());
      _refreshHealth();
    });
    // Independent startup steps: one failing must not block the others, and every failure is logged.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _step(() => ref.read(notificationServiceProvider).init());
      _step(_refreshHealth);
      _step(() => ref.read(rankLadderMigrationProvider.future));
      // Spotter no longer schedules workouts with WorkoutKit: remove, once, what earlier versions left in the Workout app.
      _step(_removeWorkoutKitLeftovers);
      _step(() => ref.read(cardioPlanControllerProvider).migrateToMondayWeeks());
      _step(() => ref.read(cardioFollowActionsProvider).launchCleanup());
      _step(() => ref.read(watchInboxProvider).drain());
      ref.read(watchSyncProvider.notifier).schedule(delay: const Duration(seconds: 8));
    });
  }

  Future<void> _step(Future<Object?> Function() f) async {
    try {
      await f();
    } catch (e, st) {
      // If the app is being torn down, the step was simply cancelled.
      if (mounted) ErrorLog.instance.recordCaught(e, st);
    }
  }

  Future<void> _removeWorkoutKitLeftovers() async {
    const flag = 'workoutkit_cleaned_v2';
    final db = ref.read(databaseProvider);
    if (await db.getSetting(flag) == 'true') return;
    await WorkoutKitCleanup().removeAllScheduled();
    await db.putSetting(flag, 'true');
  }

  /// Pulls fresh Health data on launch and whenever the app comes back to the foreground.
  Future<void> _refreshHealth() async {
    final settings = await ref.read(settingsProvider.future);
    if (!settings.onboarded || !settings.healthPermissionsRequested && !settings.useFakeHealth) return;
    await ref.read(healthSyncProvider.notifier).sync();
    // Types added after the first prompt (VO2 max, …) are asked for as soon as they are missing.
    await ref.read(cardioHealthAccessProvider).ensure();
  }

  @override
  void dispose() {
    _inboxSub?.cancel();
    _lifecycle.dispose();
    _onboarded.dispose();
    _router?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return settings.when(
      loading: () => MaterialApp(theme: buildAppTheme(), home: const Scaffold(body: Center(child: CircularProgressIndicator()))),
      error: (e, _) => MaterialApp(theme: buildAppTheme(), home: Scaffold(body: Center(child: Text('Failed to open database: $e')))),
      data: (s) {
        if (_router == null) {
          // No listeners yet, so this can't trigger a rebuild; avoids a bounce through /onboarding.
          _onboarded.value = s.onboarded;
          _router = buildRouter(_onboarded);
        }
        return MaterialApp.router(
          title: 'Spotter',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          darkTheme: buildAppTheme(),
          themeMode: ThemeMode.dark,
          routerConfig: _router,
          builder: (context, child) => KeyboardDismisser(child: child ?? const SizedBox.shrink()),
        );
      },
    );
  }
}
