import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';


import 'core/motion.dart';
import 'core/ui/morph.dart';
import 'shell/app_shell.dart';
import 'shell/in_tab_page.dart';
import 'features/cardio/presentation/cardio_details_screen.dart';
import 'features/cardio/presentation/engine_rank_up_screen.dart';
import 'features/cardio/presentation/cardio_screen.dart';
import 'features/cardio/presentation/engine_screen.dart';
import 'features/companion/presentation/mascot_lab_screen.dart';
import 'features/debug/presentation/animation_lab_screen.dart';
import 'features/debug/presentation/badge_gallery_screen.dart';
import 'features/debug/presentation/component_gallery_screen.dart';
import 'features/debug/presentation/engine_gallery_screen.dart';
import 'features/debug/presentation/badge_sheet_screen.dart';
import 'features/debug/presentation/debug_menu_screen.dart';
import 'features/debug/presentation/summary_preview.dart';
import 'features/import/presentation/liftoff_import_screen.dart';
import 'features/history/presentation/session_detail_screen.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/library/presentation/custom_exercise_screen.dart';
import 'features/library/presentation/exercise_detail_screen.dart';
import 'features/library/presentation/library_screen.dart';
import 'features/import/presentation/spotter_import_screen.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';
import 'features/profile/presentation/profile_screen.dart';
import 'features/ranks/presentation/rank_up_screen.dart';
import 'features/cardio/presentation/engine_ladder_screen.dart';
import 'features/ranks/presentation/ladder_screen.dart';
import 'features/ranks/presentation/rank_badge.dart' show rankLadderHero;
import 'features/ranks/presentation/progress_screen.dart';
import 'features/settings/presentation/error_log_screen.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'core/diagnostics/error_log.dart';
import 'features/cardio/presentation/live_screen.dart';
import 'features/cardio/presentation/plan_screen.dart';
import 'features/cardio/presentation/prep_screen.dart';
import 'features/cardio/presentation/result_screen.dart';
import 'features/cardio/presentation/setup_screen.dart';
import 'features/cardio/presentation/week_report_screen.dart';
import 'features/history/presentation/duplicate_audit_screen.dart';
import 'features/workout/presentation/log_past_screen.dart';
import 'features/workout/presentation/active_workout_screen.dart';
import 'features/workout/presentation/routine_editor_screen.dart';
import 'features/workout/presentation/after_workout_screens.dart';
import 'features/workout/presentation/summary_screen.dart';
import 'features/store/presentation/credits_step_screen.dart';
import 'features/store/presentation/inventory_screen.dart';
import 'features/store/presentation/my_card_screen.dart';
import 'features/profile/presentation/achievements_screen.dart';
import 'features/store/presentation/season_screens.dart';
import 'features/store/presentation/rewards_screens.dart';
import 'features/store/presentation/store_screen.dart';
import 'features/store/presentation/theme_preview_screen.dart';
import 'features/store/presentation/wallet_screen.dart';
import 'features/workout/presentation/train_screen.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>();

abstract final class Routes {
  static const onboarding = '/onboarding';
  static const home = '/home';
  static const train = '/train';
  /// The Library lives in Train now; old links still land there.
  static const library = '/library';
  static const progress = '/progress';
  static const profile = '/profile';
  static const workout = '/workout';
  static const summary = '/summary';
  static const watchLive = '/watch/live';
  static String logPast(DateTime day) => '/log-past?date=${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
  static const streak = '/streak';
  static const rankSequence = '/rank-sequence';
  static const badgeGallery = '/settings/debug/badges';
  static const gallery = '/settings/debug/gallery';
  static const badgeSheet = '/settings/debug/badge-sheet';
  static const engineGallery = '/settings/debug/engine';
  static const mascotLab = '/settings/debug/mascot-lab';
  static const pickExercise = '/pick-exercise';

  /// The same, for several at once: pops with a `List<String>`.
  static const pickExercises = '/pick-exercise?several=1';
  static const ladder = '/ladder';
  static const engineLadder = '/ladder/engine';

  /// The same, with the tag of the badge that flies there.
  static String ladderFrom(String hero) => '$ladder?from=$hero';
  static String engineLadderFrom(String hero) => '$engineLadder?from=$hero';
  static const newExercise = '/exercise-new';
  static const settings = '/settings';
  static const store = '/store';

  /// The store, open at a category (a `StoreShelf` name).
  static String storeAt(String shelf) => '/store?shelf=$shelf';
  static const wallet = '/store/wallet';
  static const inventory = '/inventory';
  static const season = '/season';
  static const achievements = '/achievements';
  static const myCard = '/my-card';
  static const rewardHistory = '/store/rewards';
  static String storePreview(String themeId) => '/store/preview/$themeId';
  static const creditsEarned = '/credits-earned';
  static const debug = '/settings/debug';
  static const errorLog = '/settings/errors';
  static const importLiftoff = '/settings/import-liftoff';

  /// Outside /settings: the first launch opens it too.
  static const importSpotter = '/import';
  static const duplicates = '/settings/duplicates';
  static const cardio = '/cardio';
  static const cardioEngine = '/cardio/engine';
  static const cardioSetup = '/cardio/setup';
  static const cardioPlan = '/cardio/plan';
  static String cardioWeek(int week) => '/cardio/week/$week';
  static const cardioLive = '/cardio/live';

  /// Before a session: one of the plan, or without [key] an easy one outside it.
  static String cardioPrep([String? key]) => key == null ? '/cardio/prep' : '/cardio/prep?key=$key';
  static String cardioResult(int id) => '/cardio/result/$id';
  static const animationLab = '/settings/animation-lab';
  static const cardioRankUp = '/cardio/rank-up';
  static String cardioDetails(int id) => '/cardio/details/$id';

  static String routine(int id) => '/routine/$id';
  static String exercise(String id) => '/exercise/${Uri.encodeComponent(id)}';
  static String exerciseHistory(String id) => '/exercise/${Uri.encodeComponent(id)}/history';
  static String editExercise(String id) => '/exercise/${Uri.encodeComponent(id)}/edit';
  static String session(int id) => '/session/$id';
}

/// The after-workout screens follow one another with a fade-through: each one dissolves into the next (no sideways push, which
/// would read as "going deeper"; this is a sequence).
CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) => CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      // 300 ms, as before: the screen underneath (and its Continue button) is gone no later than it used to be.
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: Motion.medium,
      transitionsBuilder: (context, a, _, child) {
        if (reduceMotion(context)) return child;
        final t = CurvedAnimation(parent: a, curve: Motion.enter, reverseCurve: Motion.exit);
        return FadeTransition(opacity: t, child: ScaleTransition(scale: Tween<double>(begin: 0.98, end: 1).animate(t), child: child));
      },
    );

/// The running workout as one surface: it grows out of the card or bar that was tapped and shrinks into the live bar when minimized.
final workoutPlace = MorphPlace();

/// A page that grows out of [place] and shrinks back into it.
CustomTransitionPage<void> _morphPage(GoRouterState state, MorphPlace place, Widget child) => CustomTransitionPage<void>(
      key: state.pageKey,
      child: child,
      transitionDuration: Motion.slow,
      reverseTransitionDuration: const Duration(milliseconds: 300),
      transitionsBuilder: (context, a, _, child) => MorphTransition(animation: a, place: place, child: child),
    );

/// An ordinary page: it slides in with the theme's page transition, shared elements fly to it, and it can be swiped back from the edge.
///
/// go_router builds these itself for a `GoRoute(builder:)`, but since version 18 it only recognizes the `MaterialApp` of the separate `material_ui`
/// package. For ours it fell back to a page without any transition (a cut in one frame), so every route here names its page.
MaterialPage<void> screenPage(GoRouterState state, Widget child) => MaterialPage<void>(
      key: state.pageKey,
      name: state.name ?? state.path,
      arguments: <String, String>{...state.pathParameters, ...state.uri.queryParameters},
      restorationId: state.pageKey.value,
      child: child,
    );

GoRouterPageBuilder _screen(Widget Function(BuildContext, GoRouterState) build) => (context, state) => screenPage(state, build(context, state));

GoRouter buildRouter(ValueListenable<bool> onboarded) {
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.home,
    refreshListenable: onboarded,
    redirect: (context, state) {
      final atOnboarding = state.matchedLocation == Routes.onboarding;
      if (!onboarded.value && !atOnboarding && state.matchedLocation != Routes.importSpotter) return Routes.onboarding;
      if (onboarded.value && atOnboarding) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.onboarding, pageBuilder: _screen((_, _) => const OnboardingScreen())),
      GoRoute(path: Routes.importSpotter, parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const SpotterImportScreen())),
      GoRoute(path: Routes.library, redirect: (_, _) => Routes.train),
      StatefulShellRoute(
        pageBuilder: (_, state, shell) => screenPage(state, AppShell(shell: shell)),
        navigatorContainerBuilder: (context, shell, children) => FadeBranches(currentIndex: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: Routes.home, pageBuilder: _screen((_, _) => const HomeScreen()))]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.train, pageBuilder: _screen((_, _) => const TrainScreen()))]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.cardio, pageBuilder: _screen((_, _) => const CardioScreen()), routes: [
              GoRoute(path: 'engine', pageBuilder: _screen((_, _) => const InTabPage(child: EngineScreen()))),
              GoRoute(path: 'details/:id', pageBuilder: _screen((_, s) => InTabPage(child: CardioDetailsScreen(id: int.parse(s.pathParameters['id']!))))),
              GoRoute(path: 'plan', pageBuilder: _screen((_, _) => const InTabPage(child: CardioPlanScreen()))),
              GoRoute(path: 'week/:n', pageBuilder: _screen((_, s) => InTabPage(child: WeekReportScreen(week: int.tryParse(s.pathParameters['n']!) ?? 0)))),
              GoRoute(path: 'setup', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, s) => CardioSetupScreen(only: s.uri.queryParameters['only']))),
              GoRoute(path: 'prep', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, s) => CardioPrepScreen(planKey: s.uri.queryParameters['key']))),
              GoRoute(path: 'live', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const CardioLiveScreen())),
              GoRoute(path: 'result/:id', parentNavigatorKey: rootNavigatorKey, pageBuilder: (_, s) => _fadePage(s, CardioResultScreen(id: int.parse(s.pathParameters['id']!)))),
              GoRoute(
                path: 'rank-up',
                parentNavigatorKey: rootNavigatorKey,
                pageBuilder: (context, _) => CustomTransitionPage<void>(transitionDuration: motion(context, Motion.medium), child: const EngineRankUpScreen(), transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child)),
              ),
            ]),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.progress, pageBuilder: _screen((_, s) => ProgressScreen.fromQuery(s.uri.queryParameters)))]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.profile, pageBuilder: _screen((_, _) => const ProfileScreen()))]),
        ],
      ),
      GoRoute(
        path: Routes.workout,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _morphPage(state, workoutPlace, const ActiveWorkoutScreen()),
      ),
      GoRoute(
        path: '/log-past',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, st) => LogPastWorkoutScreen(date: DateTime.tryParse(st.uri.queryParameters['date'] ?? '') ?? DateTime.now())),
      ),
      GoRoute(
        path: Routes.rankSequence,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fadePage(state, const RankStepScreen()),
      ),
      GoRoute(
        path: Routes.streak,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fadePage(state, const StreakStepScreen()),
      ),
      GoRoute(
        path: Routes.creditsEarned,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fadePage(state, const CreditsStepScreen()),
      ),
      GoRoute(
        path: Routes.store,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, s) => StoreScreen(shelf: s.uri.queryParameters['shelf'])),
        routes: [
          GoRoute(path: 'wallet', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const WalletScreen())),
          GoRoute(path: 'rewards', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const RewardHistoryScreen())),
          GoRoute(path: 'preview/:id', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, s) => ThemePreviewScreen(themeId: s.pathParameters['id']!))),
        ],
      ),
      GoRoute(
        path: Routes.summary,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (_, state) => _fadePage(state, const SummaryScreen()),
      ),
      GoRoute(path: Routes.inventory, parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const InventoryScreen())),
      GoRoute(path: Routes.achievements, parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const AchievementsScreen())),
      GoRoute(path: Routes.season, parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const SeasonScreen())),
      GoRoute(path: Routes.myCard, parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const MyCardScreen())),
      GoRoute(
        path: Routes.ladder,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, s) => LadderScreen(hero: s.uri.queryParameters['from'] ?? rankLadderHero)),
      ),
      GoRoute(
        path: Routes.engineLadder,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, s) => EngineLadderScreen(hero: s.uri.queryParameters['from'] ?? '')),
      ),
      GoRoute(
        path: Routes.pickExercise,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, s) => LibraryScreen(pickMode: true, several: s.uri.queryParameters['several'] == '1')),
      ),
      GoRoute(
        path: Routes.newExercise,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, _) => const CustomExerciseScreen()),
      ),
      GoRoute(
        path: '/routine/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, s) => RoutineEditorScreen(routineId: int.parse(s.pathParameters['id']!))),
      ),
      GoRoute(
        path: '/exercise/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, s) => ExerciseDetailScreen(exerciseId: s.pathParameters['id']!)),
        routes: [
          GoRoute(
            path: 'history',
            parentNavigatorKey: rootNavigatorKey,
            pageBuilder: _screen((_, s) => ExerciseDetailScreen(exerciseId: s.pathParameters['id']!, initialTab: ExerciseTab.stats)),
          ),
          GoRoute(
            path: 'edit',
            parentNavigatorKey: rootNavigatorKey,
            pageBuilder: _screen((_, s) => CustomExerciseScreen(editId: s.pathParameters['id']!)),
          ),
        ],
      ),
      GoRoute(
        path: '/session/:id',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, s) => SessionDetailScreen(sessionId: int.parse(s.pathParameters['id']!))),
      ),
      GoRoute(
        path: Routes.settings,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: _screen((_, _) => const SettingsScreen()),
        routes: [
          // Available in release builds too: that's how bugs get reported from the phone.
          GoRoute(path: 'errors', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const ErrorLogScreen())),
          GoRoute(path: 'import-liftoff', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const LiftoffImportScreen())),
          GoRoute(path: 'duplicates', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const DuplicateAuditScreen())),
          // Also in profile builds: the only fair way to judge an animation on a phone.
          if (!kReleaseMode) GoRoute(path: 'animation-lab', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const AnimationLabScreen())),
          if (kDebugMode)
            GoRoute(
              path: 'debug',
              parentNavigatorKey: rootNavigatorKey,
              pageBuilder: _screen((_, _) => const DebugMenuScreen()),
              routes: [
                GoRoute(path: 'badges', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const BadgeGalleryScreen())),
                GoRoute(path: 'gallery', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const ComponentGalleryScreen())),
                GoRoute(path: 'badge-sheet', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const BadgeSheetScreen())),
                GoRoute(path: 'engine', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const EngineGalleryScreen())),
                GoRoute(path: 'mascot-lab', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const MascotLabScreen())),
                GoRoute(path: 'summary-preview', parentNavigatorKey: rootNavigatorKey, pageBuilder: _screen((_, _) => const SummaryPreviewScreen())),
                GoRoute(
                  path: 'rank-up-preview',
                  parentNavigatorKey: rootNavigatorKey,
                  pageBuilder: _screen((_, _) => RankUpScreen(changes: demoRankUps(), onDone: () {}, loop: true)),
                ),
              ],
            ),
        ],
      ),
    ],
  );
  // Keep the error log's "current route" in sync.
  router.routerDelegate.addListener(() {
    ErrorLog.instance.currentRoute = router.routerDelegate.currentConfiguration.uri.toString();
  });
  return router;
}
