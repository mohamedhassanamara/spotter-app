import 'features/companion/application/spotter_notifications.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app_providers.dart';
import 'core/ui/theme_fade.dart';
import 'core/diagnostics/error_log.dart';
import 'core/theme/app_theme.dart';
import 'core/ui/mythic_effects.dart';
import 'core/widgets/keyboard_dismisser.dart';
import 'features/cardio/data/cardio_live.dart';
import 'features/cardio/data/cardio_plan.dart';
import 'features/cardio/data/engine_moment.dart';
import 'features/cardio/data/health_access.dart';
import 'features/cardio/presentation/engine_rank_up_screen.dart';
import 'features/gamification/data/streak_service.dart';
import 'features/tutorials/presentation/exercise_demo.dart';
import 'features/workout/data/equipment_sync.dart';
import 'features/workout/data/session_repository.dart' show workoutProgress;
import 'features/workout/data/workout_activity_sync.dart';
import 'features/workout/presentation/rest_timer.dart';
import 'features/store/data/app_icon.dart';
import 'features/store/data/store_providers.dart';
import 'features/watch/data/watch_sync.dart';
import 'features/widgets/data/widget_sync.dart';
import 'features/workout/presentation/workout_actions.dart';
import 'features/companion/rig/mascot_pose.dart';
import 'features/ranks/domain/weight_rank_change.dart';
import 'features/ranks/presentation/weight_change_popup.dart';
import 'router.dart';

class SpotterApp extends ConsumerStatefulWidget {
  const SpotterApp({super.key});

  @override
  ConsumerState<SpotterApp> createState() => _SpotterAppState();
}

class _SpotterAppState extends ConsumerState<SpotterApp> {
  late final AppLifecycleListener _lifecycle;
  Timer? _hourTick;

  void _syncHour() {
    final now = ref.read(clockProvider)();
    ActiveTheme.setDrive(DynamicDrive.timeOfDay, (now.hour * 60 + now.minute) / (24 * 60));
  }
  final _onboarded = ValueNotifier<bool>(false);
  GoRouter? _router;

  @override
  void initState() {
    super.initState();
    // Equipping a theme (or the store's preview) redraws everything: colors are read from the active theme at build and paint time.
    ActiveTheme.notifier.addListener(_onTheme);
    ref.listenManual(settingsProvider, (_, next) {
      final v = next.value?.onboarded;
      if (v != null) _onboarded.value = v;
    }, fireImmediately: true);
    // Exercise ↔ ExerciseDB matching and GIF prefetch for routine exercises (re-runs when routines change).
    ref.listenManual(mediaBootstrapProvider, (_, next) {
      if (next.hasError) ErrorLog.instance.recordCaught(next.error!, next.stackTrace ?? StackTrace.current);
    });
    // The streak's last-chance reminder follows the streak and the Settings toggle.
    // In Spotter's voice when Spotter is on.
    ref.listenManual(spotterStreakReminderProvider, (_, plan) {
      final n = ref.read(notificationServiceProvider);
      _step(() => plan == null ? n.cancelStreakReminder() : n.scheduleStreakReminder(plan.at, body: plan.body));
    }, fireImmediately: true);
    // Spotter's rest-day note (21:00 on a day off that keeps the streak).
    ref.listenManual(spotterRestDayNoteProvider, (_, plan) {
      final n = ref.read(notificationServiceProvider);
      _step(() => plan == null ? n.cancelRestDayNote() : n.scheduleRestDayNote(plan.at, body: plan.body));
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
    // Spotter wears what the store says (everywhere the rig is drawn).
    ref.listenManual(equippedCosmeticsProvider, (_, next) {
      final m = next.value ?? const {};
      spotterWardrobe.value = outfitOf(m);
    }, fireImmediately: true);
    // The ego penalty locks themes: the default while it does, the equipped one again once it lifts.
    ref.listenManual(penaltyTierProvider, (prev, next) {
      if (prev == null || prev.locksLooks == next.locksLooks) return;
      _step(() async {
        ActiveTheme.equip(await shownTheme(ref.read(databaseProvider)));
        return null;
      });
    });
    // Legendary themes move along their gradient: with the sets of the workout, the hour, and the streak.
    ref.listenManual(activeSessionProvider, (_, next) => ActiveTheme.setDrive(DynamicDrive.workout, workoutProgress(next.value)), fireImmediately: true);
    ref.listenManual(dayStreakProvider, (_, s) => ActiveTheme.setDrive(DynamicDrive.streak, (s?.days ?? 0) / 60), fireImmediately: true);
    // A new latest weigh-in (typed in Settings or synced from Apple Health) re-scores every lift: say so, and show the global rank move on tap.
    ref.listenManual(latestBodyWeightProvider, (prev, next) {
      final a = prev?.value, b = next.value;
      final moved = detectWeightChange(prev: a == null ? null : (id: a.id, kg: a.kg), next: b == null ? null : (id: b.id, kg: b.kg));
      if (moved == null) return;
      _step(() async {
        final ranks = await ref.read(ranksProvider.future);
        final nav = rootNavigatorKey.currentState;
        if (mounted && nav != null) showWeightChangePopup(nav, weightRankChange(ranks, fromKg: moved.fromKg, toKg: moved.toKg));
        return null;
      });
    });
    // Home and lock screen widgets.
    // Listened to, not only read: what a provider without listeners listens to is paused, and it would go on with old values.
    ref.listenManual(widgetSyncProvider, (_, _) {});
    ref.read(widgetSyncProvider).start();
    ref.read(widgetWriterProvider).onLink((path) => _step(() => _openWidget(path)));
    // The Apple Watch: a workout finished there shows its summary here, now or when the app is opened.
    ref.listenManual(watchSyncProvider, (_, _) {});
    ref.read(watchSyncProvider)
      ..onFinishedOnWatch = _showWatchSummary
      ..onCardioFinishedOnWatch = _showCardioResult
      ..start();
    _syncHour();
    _hourTick = Timer.periodic(const Duration(minutes: 5), (_) => _syncHour());
    // Midnight while the app is open: a missed day may need a streak shield.
    ref.listenManual(dayTickProvider, (_, _) => _step(() => ref.read(storeStartupProvider).run()));
    _lifecycle = AppLifecycleListener(onPause: () {
      _step(() => ref.read(storeRepositoryProvider).markAway(ref.read(clockProvider)()));
    }, onResume: () {
      if (_summaryWaiting) _showWatchSummary();
      if (_cardioWaiting case final id?) _showCardioResult(id);
      _step(() => ref.read(watchSyncProvider).drain());
      _syncHour();
      ref.read(dayTickProvider.notifier).bump();
      _step(_cardio);
      _step(() => ref.read(restTimerProvider).resync());
      _step(() => ref.read(storeStartupProvider).run());
      _refreshHealth();
    });
    // Independent startup steps: one failing must not block the others, and every failure is logged.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _step(() => ref.read(notificationServiceProvider).init());
      _step(_refreshHealth);
      _step(() => ref.read(rankLadderMigrationProvider.future));
      _step(_cardio);
      // The store: starting balance (once), starter rewards, and a streak shield spent if a missed day needs one. Before the
      // streak recompute, so it sees the covered day.
      _step(() async {
        await ref.read(storeStartupProvider).run();
        return ref.read(streakRecomputeProvider).run();
      });
    });
  }

  bool _summaryWaiting = false;

  void _showWatchSummary() {
    _summaryWaiting = WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed;
    if (!_summaryWaiting) _show(Routes.summary);
  }

  int? _cardioWaiting;

  void _showCardioResult(int id) {
    final here = WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _cardioWaiting = here ? null : id;
    if (here) _show(Routes.cardioResult(id));
  }

  /// A tap on a widget: the running workout, the ladder, or just the app as it was. Only the Start button starts the next workout.
  Future<void> _openWidget(String path) async {
    if (!(await ref.read(settingsProvider.future)).onboarded) return;
    if (path == '/start') {
      final sessions = ref.read(sessionRepositoryProvider);
      if (await sessions.loadActive() == null) {
        final routines = await ref.read(routinesProvider.future), history = await ref.read(historyProvider.future);
        final next = nextRoutine(routines, history.sessions.reversed.where((s) => s.routineId != null).firstOrNull?.routineId);
        if (next == null || next.exercises.isEmpty) return;
        await prepareWorkout(ref.read, routine: next);
      }
      return _show(Routes.workout);
    }
    if (path == Routes.ladder || path == Routes.workout && await ref.read(sessionRepositoryProvider).loadActive() != null) _show(path);
  }

  /// Opens [path] over whatever is there. The tabs stay underneath, so going back works.
  void _show(String path) => WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      final router = _router;
      if (!mounted || router == null) return;
      final open = router.routerDelegate.currentConfiguration.matches.map((m) => m.matchedLocation);
      if (open.lastOrNull == path) return;
      // The screen of the running session goes on to its result by itself.
      if (open.lastOrNull == Routes.cardioLive && path.startsWith('/cardio/result/')) return;
      // The summary takes the place of the workout it belongs to; a workout with something over it is come back to.
      if (path == Routes.summary && open.lastOrNull == Routes.workout) {
        router.pushReplacement(path);
      } else if (open.contains(path)) {
        rootNavigatorKey.currentState?.popUntil((r) => r.settings.name == path || r.isFirst);
        if (router.routerDelegate.currentConfiguration.matches.lastOrNull?.matchedLocation != path) router.push(path);
      } else {
        router.push(path);
      }
    })
    ..scheduleFrame();

  Future<void> _step(Future<Object?> Function() f) async {
    try {
      await f();
    } catch (e, st) {
      // If the app is being torn down, the step was simply cancelled.
      if (mounted) ErrorLog.instance.recordCaught(e, st);
    }
  }

  /// A new week of the cardio plan is fitted to the last one; a session cut short by the app being closed gets what it was due.
  Future<void> _cardio() async {
    await ref.read(cardioReplannerProvider).run();
    await ref.read(cardioRunnerProvider).settle();
  }

  /// Pulls fresh Health data on launch and whenever the app comes back to the foreground.
  Future<void> _refreshHealth() async {
    final settings = await ref.read(settingsProvider.future);
    if (!settings.onboarded || !settings.healthPermissionsRequested) return;
    await ref.read(healthSyncProvider.notifier).sync();
    // Types added after the first prompt (VO2 max, …) are asked for as soon as they are missing.
    await ref.read(cardioHealthAccessProvider).ensure();
    await _engineRankUp();
  }

  bool _on(Set<String> pages) {
    final at = _router?.routerDelegate.currentConfiguration;
    return at != null && at.isNotEmpty && pages.contains(at.uri.path) && at.last is! ImperativeRouteMatch;
  }

  bool _lookingAtEngine = false;

  /// A cardio rank-up nobody has seen: its VO2 max reached Health after the session was over. Shown on Home or Cardio, never during a workout.
  Future<void> _engineRankUp() async {
    const pages = {Routes.home, Routes.cardio};
    if (_lookingAtEngine || !_on(pages)) return;
    _lookingAtEngine = true;
    try {
      final settings = await ref.read(settingsProvider.future);
      if (!settings.onboarded || !settings.healthPermissionsRequested) return;
      final up = (await ref.read(engineMomentProvider).check()).up;
      if (up == null || await ref.read(sessionRepositoryProvider).loadActive() != null || await ref.read(cardioRunnerProvider).current() != null) return;
      // Null: not told yet, right after the launch.
      final life = WidgetsBinding.instance.lifecycleState;
      if (!mounted || !_on(pages) || life != null && life != AppLifecycleState.resumed) return;
      ref.read(pendingEngineRankUpProvider.notifier).set(up);
      _show(Routes.cardioRankUp);
      await ref.read(engineMomentProvider).shown(up.$2);
    } finally {
      _lookingAtEngine = false;
    }
  }

  /// Back on Home with nothing over it: the moment for the app icon to catch up with the overall rank, and for a cardio rank-up that came late.
  void _onPage() {
    _step(_engineRankUp);
    if (_on({Routes.home})) _step(() => ref.read(appIconSyncProvider).run());
  }

  void _onTheme() {
    if (!mounted) return;
    setState(() {});
    void visit(Element e) {
      e.markNeedsBuild();
      if (e is RenderObjectElement) e.renderObject.markNeedsPaint();
      e.visitChildren(visit);
    }

    (context as Element).visitChildren(visit);
  }

  @override
  void dispose() {
    ActiveTheme.notifier.removeListener(_onTheme);
    _hourTick?.cancel();
    _lifecycle.dispose();
    _onboarded.dispose();
    _router?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    return settings.when(
      // The settings load in a few frames: the app's own background, not a spinner that flashes and vanishes.
      loading: () => MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: const Scaffold()),
      error: (e, _) => MaterialApp(theme: buildAppTheme(), home: Scaffold(body: Center(child: Text('Failed to open database: $e')))),
      data: (s) {
        if (_router == null) {
          // No listeners yet, so this can't trigger a rebuild; avoids a bounce through /onboarding.
          _onboarded.value = s.onboarded;
          _router = buildRouter(_onboarded)..routerDelegate.addListener(_onPage);
        }
        return MaterialApp.router(
          title: 'Spotter',
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          darkTheme: buildAppTheme(),
          themeMode: ActiveTheme.pack.isLight ? ThemeMode.light : ThemeMode.dark,
          routerConfig: _router,
          builder: (context, child) => ThemeFade(themeId: ActiveTheme.pack.id, child: MythicAmbience(child: KeyboardDismisser(child: child ?? const SizedBox.shrink()))),
        );
      },
    );
  }
}
