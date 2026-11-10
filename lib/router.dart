import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';


import 'core/motion.dart';
import 'shell/app_shell.dart';
import 'shell/in_tab_page.dart';
import 'features/cardio/presentation/cardio_details_screen.dart';
import 'features/cardio/presentation/cardio_guide_screen.dart';
import 'features/cardio/presentation/cardio_find_screen.dart';
import 'features/cardio/presentation/cardio_prep_screen.dart';
import 'features/cardio/presentation/cardio_session_screen.dart';
import 'features/cardio/presentation/cardio_result_screen.dart';
import 'features/cardio/presentation/engine_rank_up_screen.dart';
import 'features/cardio/presentation/cardio_follow_screen.dart';
import 'features/cardio/presentation/cardio_screen.dart';
import 'features/cardio/presentation/engine_screen.dart';
import 'features/cardio/presentation/plan_screen.dart';
import 'features/cardio/presentation/questionnaire_screen.dart';
import 'features/debug/presentation/badge_gallery_screen.dart';
import 'features/debug/presentation/component_gallery_screen.dart';
import 'features/debug/presentation/engine_gallery_screen.dart';
import 'features/debug/presentation/prediction_check_screen.dart';
import 'features/debug/presentation/badge_sheet_screen.dart';
import 'features/debug/presentation/debug_menu_screen.dart';
import 'features/debug/presentation/exercise_audit_screen.dart';
import 'features/debug/presentation/media_matching_screen.dart';
import 'features/debug/presentation/summary_preview.dart';
import 'features/import/presentation/liftoff_import_screen.dart';
import 'features/history/presentation/session_detail_screen.dart';
import 'features/home/presentation/home_screen.dart';
import 'features/library/presentation/custom_exercise_screen.dart';
import 'features/library/presentation/exercise_detail_screen.dart';
import 'features/library/presentation/library_screen.dart';
import 'features/onboarding/presentation/onboarding_screen.dart';
import 'features/profile/presentation/profile_screen.dart';
import 'features/ranks/presentation/rank_up_screen.dart';
import 'features/ranks/presentation/ladder_screen.dart';
import 'features/ranks/presentation/progress_screen.dart';
import 'features/settings/presentation/error_log_screen.dart';
import 'features/settings/presentation/settings_screen.dart';
import 'core/diagnostics/error_log.dart';
import 'features/health_import/presentation/health_import_screen.dart';
import 'features/workout/presentation/log_past_screen.dart';
import 'features/workout/presentation/active_workout_screen.dart';
import 'features/workout/presentation/routine_editor_screen.dart';
import 'features/workout/presentation/after_workout_screens.dart';
import 'features/workout/presentation/summary_screen.dart';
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
  static String logPast(DateTime day, {String? health}) => '/log-past?date=${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}${health == null ? '' : '&hk=$health'}';
  static const healthImport = '/import/health';
  static const streak = '/streak';
  static const rankSequence = '/rank-sequence';
  static const badgeGallery = '/settings/debug/badges';
  static const gallery = '/settings/debug/gallery';
  static const badgeSheet = '/settings/debug/badge-sheet';
  static const engineGallery = '/settings/debug/engine';
  static const predictionCheck = '/settings/debug/prediction';
  static const mediaMatching = '/settings/debug/media';
  static const exerciseAudit = '/settings/debug/audit';
  static const pickExercise = '/pick-exercise';
  static const ladder = '/ladder';
  static const newExercise = '/exercise-new';
  static const settings = '/settings';
  static const debug = '/settings/debug';
  static const errorLog = '/settings/errors';
  static const importLiftoff = '/settings/import-liftoff';
  static const cardio = '/cardio';
  static const cardioSetup = '/cardio/setup';
  static const cardioPlan = '/cardio/plan';
  static const cardioGuide = '/cardio/guide';
  static const cardioEngine = '/cardio/engine';
  static const cardioPrep = '/cardio/prep';
  static String cardioSession(int id) => '/cardio/session/$id';
  static String cardioFind(int id) => '/cardio/find/$id';
  static String cardioFollow(int id) => '/cardio/follow/$id';
  static const cardioRankUp = '/cardio/rank-up';
  static String cardioResult(int id) => '/cardio/result/$id';
  static String cardioDetails(int id) => '/cardio/details/$id';

  static String routine(int id) => '/routine/$id';
  static String exercise(String id) => '/exercise/${Uri.encodeComponent(id)}';
  static String exerciseHistory(String id) => '/exercise/${Uri.encodeComponent(id)}/history';
  static String editExercise(String id) => '/exercise/${Uri.encodeComponent(id)}/edit';
  static String session(int id) => '/session/$id';
}

GoRouter buildRouter(ValueListenable<bool> onboarded) {
  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: Routes.home,
    refreshListenable: onboarded,
    redirect: (context, state) {
      final atOnboarding = state.matchedLocation == Routes.onboarding;
      if (!onboarded.value && !atOnboarding) return Routes.onboarding;
      if (onboarded.value && atOnboarding) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.onboarding, builder: (_, _) => const OnboardingScreen()),
      GoRoute(path: Routes.library, redirect: (_, _) => Routes.train),
      StatefulShellRoute(
        builder: (context, state, shell) => AppShell(shell: shell),
        navigatorContainerBuilder: (context, shell, children) => FadeBranches(currentIndex: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.train, builder: (_, _) => const TrainScreen())]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.cardio, builder: (_, _) => const CardioScreen(), routes: [
              // A multi-step flow: full screen, without the tab bar.
              GoRoute(path: 'setup', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const QuestionnaireScreen()),
              GoRoute(path: 'plan', builder: (_, _) => const InTabPage(child: CardioPlanScreen())),
              GoRoute(path: 'guide', builder: (_, _) => const InTabPage(child: CardioGuideScreen())),
              GoRoute(path: 'engine', builder: (_, _) => const InTabPage(child: EngineScreen())),
              GoRoute(path: 'details/:id', builder: (_, s) => InTabPage(child: CardioDetailsScreen(id: int.parse(s.pathParameters['id']!)))),
              GoRoute(path: 'prep', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const CardioPrepScreen()),
              GoRoute(path: 'session/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => CardioSessionScreen(id: int.parse(s.pathParameters['id']!))),
              GoRoute(path: 'find/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => CardioFindScreen(id: int.parse(s.pathParameters['id']!))),
              GoRoute(path: 'follow/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => CardioFollowScreen(id: int.parse(s.pathParameters['id']!))),
              GoRoute(
                path: 'rank-up',
                parentNavigatorKey: rootNavigatorKey,
                pageBuilder: (context, _) => CustomTransitionPage<void>(child: const EngineRankUpScreen(), transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child)),
              ),
              GoRoute(path: 'result/:id', parentNavigatorKey: rootNavigatorKey, builder: (_, s) => CardioResultScreen(id: int.parse(s.pathParameters['id']!))),
            ]),
          ]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.progress, builder: (_, s) => ProgressScreen.fromQuery(s.uri.queryParameters))]),
          StatefulShellBranch(routes: [GoRoute(path: Routes.profile, builder: (_, _) => const ProfileScreen())]),
        ],
      ),
      GoRoute(
        path: Routes.workout,
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const ActiveWorkoutScreen(),
      ),
      GoRoute(
        path: '/log-past',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, st) => LogPastWorkoutScreen(date: DateTime.tryParse(st.uri.queryParameters['date'] ?? '') ?? DateTime.now(), healthWorkoutId: st.uri.queryParameters['hk']),
      ),
      GoRoute(path: Routes.healthImport, parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const HealthImportScreen()),
      GoRoute(
        path: Routes.rankSequence,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, _) => CustomTransitionPage<void>(
          child: const RankStepScreen(),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        ),
      ),
      GoRoute(
        path: Routes.streak,
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, _) => CustomTransitionPage<void>(
          child: const StreakStepScreen(),
          transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
        ),
      ),
      GoRoute(
        path: Routes.summary,
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const SummaryScreen(),
      ),
      GoRoute(
        path: Routes.ladder,
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const LadderScreen(),
      ),
      GoRoute(
        path: Routes.pickExercise,
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const LibraryScreen(pickMode: true),
      ),
      GoRoute(
        path: Routes.newExercise,
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const CustomExerciseScreen(),
      ),
      GoRoute(
        path: '/routine/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => RoutineEditorScreen(routineId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: '/exercise/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => ExerciseDetailScreen(exerciseId: s.pathParameters['id']!),
        routes: [
          GoRoute(
            path: 'history',
            parentNavigatorKey: rootNavigatorKey,
            builder: (_, s) => ExerciseDetailScreen(exerciseId: s.pathParameters['id']!, initialTab: ExerciseTab.stats),
          ),
          GoRoute(
            path: 'edit',
            parentNavigatorKey: rootNavigatorKey,
            builder: (_, s) => CustomExerciseScreen(editId: s.pathParameters['id']!),
          ),
        ],
      ),
      GoRoute(
        path: '/session/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, s) => SessionDetailScreen(sessionId: int.parse(s.pathParameters['id']!)),
      ),
      GoRoute(
        path: Routes.settings,
        parentNavigatorKey: rootNavigatorKey,
        builder: (_, _) => const SettingsScreen(),
        routes: [
          // Available in release builds too: that's how bugs get reported from the phone.
          GoRoute(path: 'errors', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const ErrorLogScreen()),
          GoRoute(path: 'import-liftoff', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const LiftoffImportScreen()),
          if (kDebugMode)
            GoRoute(
              path: 'debug',
              parentNavigatorKey: rootNavigatorKey,
              builder: (_, _) => const DebugMenuScreen(),
              routes: [
                GoRoute(path: 'badges', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const BadgeGalleryScreen()),
                GoRoute(path: 'gallery', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const ComponentGalleryScreen()),
                GoRoute(path: 'badge-sheet', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const BadgeSheetScreen()),
                GoRoute(path: 'engine', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const EngineGalleryScreen()),
                GoRoute(path: 'prediction', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const PredictionCheckScreen()),
                GoRoute(path: 'media', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const MediaMatchingScreen()),
                GoRoute(path: 'audit', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const ExerciseAuditScreen()),
                GoRoute(path: 'summary-preview', parentNavigatorKey: rootNavigatorKey, builder: (_, _) => const SummaryPreviewScreen()),
                GoRoute(
                  path: 'rank-up-preview',
                  parentNavigatorKey: rootNavigatorKey,
                  builder: (_, _) => RankUpScreen(changes: demoRankUps(), onDone: () {}, loop: true),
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
