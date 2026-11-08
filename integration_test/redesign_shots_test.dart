import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/cardio/data/cardio_plan_repository.dart';
import 'package:spotter/features/cardio/data/cardio_session_repository.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/router.dart';

import 'harness.dart';
import 'logger_helpers.dart';

/// One screenshot of every screen, sheet and dialog of the redesign inventory (docs/redesign/INVENTORY.md), on seeded data.
/// Used for docs/redesign/before and docs/redesign/after:
///   tool/device_shots.sh SIM docs/redesign/before &
///   flutter test integration_test/redesign_shots_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/redesign/before
/// A screen that cannot be reached is reported at the end, not fatal: the inventory shows which ones are missing.
String _csv() {
  String d(int daysAgo) {
    final t = DateTime.now().subtract(Duration(days: daysAgo));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} 08:00:00';
  }

  const dur = '01 hours 00 minutes 00 seconds';
  final rows = StringBuffer('Date,Duration,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE,Notes\n');
  for (final (day, ex, w, r) in [
    (21, 'Chest Press', 130.0, 8), (21, 'Machine Chest Fly', 140.0, 12), (14, 'Lat Pulldown', 150.0, 8),
    (14, 'EZ Bar Curl', 80.0, 8), (12, 'Leg Press', 380.0, 10), (10, 'Chest Press', 143.3, 8),
    (10, 'Machine Chest Fly', 154.3, 12), (6, 'Lat Pulldown', 154.3, 8), (5, 'EZ Bar Curl', 88.2, 8),
    (3, 'Leg Press', 400.0, 10), (2, 'Chest Press', 145.0, 8), (1, 'Lat Pulldown', 160.0, 8),
  ]) {
    for (var s = 0; s < 3; s++) {
      rows.write('${d(day)},$dur,,$ex,$s,$w,$r,0,0,,\n');
    }
  }
  return rows.toString();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Redesign inventory: a screenshot of every screen', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    final missing = <String>[];

    GoRouter router() => GoRouter.of(tester.element(find.byType(Scaffold).first));
    Future<void> go(String path) async {
      router().go(path);
      await h.settle(8);
    }

    Future<void> push(String path) async {
      router().push(path);
      await h.settle(8);
    }

    Future<void> back() async {
      router().pop();
      await h.settle(5);
    }

    Future<void> snap(String name) async {
      await h.settle(6);
      await h.deviceShot(name);
    }

    /// Runs [body]; a failure is recorded, and the app is brought back to Home.
    Future<void> step(String name, Future<void> Function() body) async {
      debugPrint('STEP $name');
      try {
        await body();
      } catch (e) {
        missing.add('$name: ${e.toString().split('\n').first}');
        try {
          router().go(Routes.home);
          await h.settle(6);
        } catch (_) {}
      }
    }

    await snap('00-onboarding');
    await h.onboard();

    // Seed: lifting history, a cardio plan with a finished session today.
    await tester.runAsync(() async {
      final db = h.db!;
      final catalog = await ExerciseRepository(db).watchCatalog().first;
      final s = LiftoffImportService(db);
      await s.commit(await s.preview(_csv(), catalog: catalog), catalog: catalog, settings: const SettingsModel(), now: DateTime.now());
      final now = DateTime.now();
      final q = Questionnaire(
        healthGoals: const {HealthGoal.generalHealth},
        runAbility: RunAbility.fiveTo15,
        sessionsPerWeek: 3,
        preferredWeekdays: {now.weekday, (now.weekday + 1) % 7 + 1, (now.weekday + 3) % 7 + 1},
        equipment: const Equipment(outdoor: false, bike: true, elliptical: true),
      );
      final today = DateTime(now.year, now.month, now.day);
      final plan = generatePlan(PlanInput(questionnaire: q, level: 5, start: today));
      final session = plan.weeks.first.sessions.firstWhere((x) => x.dayOffset == 0, orElse: () => plan.weeks.first.sessions.first);
      await db.putSetting(CardioPlanSpec.kQuestionnaire, q.encode());
      await db.putSetting(CardioPlanSpec.kLevel, '5');
      await db.putSetting(CardioPlanSpec.kStart, today.toIso8601String());
      await db.putSetting('cardio_guide_seen', 'true');
      final repo = CardioSessionRepository(db);
      final at = DateTime(now.year, now.month, now.day - 2, 6, 30);
      final id = await repo.start(planned: session, at: at);
      await repo.finish(id,
          end: at.add(const Duration(minutes: 40)),
          result: SessionResult(completionPct: 100, timeInZonePct: 78, aboveZonePct: 6, avgHr: 145, maxHr: 158, hrDriftPct: 2.1, hrRecovery1m: 25, load: session.load, zoneSeconds: const {1: 600, 2: 1800}));
    });
    await h.pumpApp();

    await step('home', () async {
      await go(Routes.home);
      await snap('01-home');
      await h.scrollToTop();
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await snap('01b-home-scrolled');
    });
    await step('train', () async {
      await go(Routes.train);
      await h.tap(find.byKey(const ValueKey('train-seg-routines')));
      await snap('02-train-routines');
      await h.tap(find.byKey(const ValueKey('train-seg-library')));
      await snap('03-train-library');
      await h.tap(find.byType(TextField).first);
      await tester.enterText(find.byType(TextField).first, 'press');
      await snap('03b-library-search');
      FocusManager.instance.primaryFocus?.unfocus();
      await h.settle(3);
    });
    await step('routine editor', () async {
      final routineId = (await tester.runAsync(() => h.db!.select(h.db!.routines).get()))!.first.id;
      await go(Routes.train);
      await push(Routes.routine(routineId));
      await snap('04-routine-editor');
      await back();
    });
    await step('exercise page', () async {
      final catalog = await tester.runAsync(() => ExerciseRepository(h.db!).watchCatalog().first);
      final chest = catalog!.values.firstWhere((e) => e.name == 'Chest Press').id;
      await push(Routes.exercise(chest));
      await snap('05-exercise-about');
      for (final (i, label) in ['Rank', 'Stats', 'History'].indexed) {
        final tab = find.text(label);
        if (tab.evaluate().isEmpty) {
          missing.add('exercise page tab $label not found');
          continue;
        }
        await h.tap(tab.first);
        await snap('0${6 + i}-exercise-${label.toLowerCase()}');
      }
      await back();
    });
    await step('new exercise and picker', () async {
      await push(Routes.newExercise);
      await snap('09-new-exercise');
      await back();
      await push(Routes.pickExercise);
      await snap('10-pick-exercise');
      await back();
    });
    await step('cardio tab', () async {
      await go(Routes.cardio);
      await snap('11-cardio-tab');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
      await snap('11b-cardio-tab-scrolled');
    });
    await step('cardio plan, guide, engine', () async {
      await push(Routes.cardioPlan);
      await snap('12-cardio-plan');
      await back();
      await push(Routes.cardioGuide);
      await snap('13-cardio-guide');
      await back();
      await push(Routes.cardioEngine);
      await snap('14-cardio-engine');
      await back();
      await push(Routes.ladder);
      await snap('15-ladder');
      await back();
    });
    await step('cardio setup', () async {
      await push(Routes.cardioSetup);
      await snap('16-cardio-questionnaire');
      await back();
    });
    await step('cardio session details', () async {
      final rows = await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get());
      final id = rows!.first.id;
      await push(Routes.cardioDetails(id));
      await snap('17-cardio-details');
      await back();
    });
    await step('cardio prep and live', () async {
      await go(Routes.cardio);
      await push(Routes.cardioPrep);
      await snap('18-cardio-prep');
      await back();
    });
    await step('progress', () async {
      await go(Routes.progress);
      await snap('19-progress-body');
      for (final (i, label) in ['Ranks', 'Lifts', 'History'].indexed) {
        await h.tap(find.descendant(of: find.byType(TabBar), matching: find.text(label)));
        await snap('2$i-progress-${label.toLowerCase()}');
      }
    });
    await step('profile', () async {
      await go(Routes.profile);
      await snap('23-profile');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await snap('23b-profile-scrolled');
    });
    await step('settings', () async {
      await push(Routes.settings);
      await snap('24-settings');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await snap('24b-settings-scrolled');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -900));
      await snap('24c-settings-scrolled');
      await push(Routes.importLiftoff);
      await snap('25-import-liftoff');
      await back();
      await push(Routes.errorLog);
      await snap('26-error-log');
      await back();
      await push(Routes.debug);
      await snap('27-debug-menu');
      await back();
      await back();
    });
    await step('session detail', () async {
      final rows = await tester.runAsync(() => h.db!.select(h.db!.sessions).get());
      await push(Routes.session(rows!.first.id));
      await snap('28-session-detail');
      await back();
    });
    await step('workout logger', () async {
      await go(Routes.train);
      await h.tap(find.byKey(const ValueKey('train-seg-routines')));
      await h.scrollToTop();
      await h.tap(find.text('Start').at(0));
      await h.waitFor(find.byKey(const ValueKey('workout-clock')));
      await snap('30-workout');
      final sets = await activeSets(h);
      final first = sets.values.first.first;
      await openCell(h, first, 'kg');
      await snap('31-workout-keypad');
      await h.tap(find.byKey(const ValueKey('key-hide')));
      await checkSet(h, first);
      await snap('32-workout-set-done');
      await h.tap(find.byKey(const ValueKey('workout-clock')));
      await h.waitFor(find.text('Skip'), scroll: false);
      await snap('33-rest-sheet');
      await h.tap(find.text('Skip'));
      await h.settle(4);
      final active = await tester.runAsync(() => (h.db!.select(h.db!.sessions)..where((t) => t.status.equals('active'))).getSingle());
      final ex = (await tester.runAsync(() => (h.db!.select(h.db!.sessionExercises)..where((t) => t.sessionId.equals(active!.id))).get()))!.first;
      await h.tap(find.byKey(ValueKey('menu-${ex.id}')));
      await h.settle(3);
      await snap('34-exercise-menu');
      await tester.tapAt(const Offset(5, 400));
      await h.settle(3);
      await h.tap(find.text('Add exercise'));
      await h.settle(5);
      await snap('35-add-exercise');
      await back();
      await h.tap(find.byTooltip('Minimize workout'));
      await h.settle(6);
      await snap('36-mini-workout-bar');
      await push(Routes.workout);
    });
    await step('after workout', () async {
      await h.scrollToTop();
      await h.tap(find.text('Finish'));
      if (find.text('Finish workout?').evaluate().isNotEmpty) {
        await snap('37-finish-dialog');
        await h.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Finish')));
      }
      await h.waitForSummary();
      await snap('38-after-complete');
      await go('/settings/debug/rank-up-preview');
      await snap('39-rank-up');
      await go(Routes.rankSequence);
      await snap('40-rank-sequence');
      await go(Routes.streak);
      await snap('41-streak');
    });
    await step('cardio result and rank-up', () async {
      final rows = await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get());
      await go(Routes.cardioResult(rows!.first.id));
      await snap('42-cardio-result');
      await go(Routes.cardioRankUp);
      await snap('43-engine-rank-up');
    });

    debugPrint('MISSING SCREENS (${missing.length}):\n${missing.join('\n')}');
    await h.dispose();
  });
}
