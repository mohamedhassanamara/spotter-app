import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/notifications/notification_service.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/home/presentation/home_screen.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/presentation/exercise_detail_screen.dart';
import 'package:spotter/features/profile/presentation/profile_screen.dart';
import 'package:spotter/features/settings/presentation/settings_screen.dart';
import 'package:spotter/features/ranks/presentation/progress_screen.dart';
import 'package:spotter/features/workout/presentation/train_screen.dart';

import 'golden_helpers.dart';

import '../support/library_ids.dart';

class _QuietNotifications extends NotificationService {
  @override
  Future<void> init() async {}
  @override
  Future<void> scheduleRestDone(DateTime at, {String body = 'Rest is over. Next set!'}) async {}
  @override
  Future<void> cancelRest() async {}
  @override
  Future<void> scheduleStreakReminder(DateTime at, {required String body}) async {}
  @override
  Future<void> cancelStreakReminder() async {}
}

/// The main screens on three weeks of seeded lifting, at rest (entrances over): the tabs, Progress's four views, an exercise page
/// and Settings.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(loadGoldenFonts);
  final now = DateTime(2026, 10, 12, 18);

  String csv() {
    String d(int daysAgo) {
      final t = now.subtract(Duration(days: daysAgo));
      String two(int v) => v.toString().padLeft(2, '0');
      return '${t.year}-${two(t.month)}-${two(t.day)} 08:00:00';
    }

    const dur = '01 hours 00 minutes 00 seconds';
    final rows = StringBuffer('Date,Duration,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE,Notes\n');
    for (final (day, ex, w, r) in [
      (21, 'Chest Press', 130.0, 8), (21, 'Machine Chest Fly', 140.0, 12), (14, 'Lat Pulldown', 150.0, 8),
      (14, 'EZ Bar Curl', 80.0, 8), (12, 'Leg Press', 380.0, 10), (10, 'Chest Press', 143.3, 8),
      (6, 'Lat Pulldown', 154.3, 8), (5, 'EZ Bar Curl', 88.2, 8), (3, 'Leg Press', 400.0, 10),
      (2, 'Chest Press', 145.0, 8), (1, 'Lat Pulldown', 160.0, 8),
    ]) {
      for (var s = 0; s < 3; s++) {
        rows.write('${d(day)},$dur,,$ex,$s,$w,$r,0,0,,\n');
      }
    }
    return rows.toString();
  }

  Future<void> settle(WidgetTester tester, [int n = 25]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  Future<AppDatabase> open(WidgetTester tester, Widget screen) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      final ex = ExerciseRepository(db);
      await bootstrapDatabase(db);
      final catalog = await ex.watchCatalog().first;
      await db.into(db.bodyWeights).insert(BodyWeightsCompanion.insert(measuredAt: now.subtract(const Duration(days: 1)), kg: 80, source: 'manual'));
      final s = LiftoffImportService(db);
      await s.commit(await s.preview(csv(), catalog: catalog), catalog: catalog, settings: const SettingsModel(), now: now);
    });
    useIphone(tester);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_QuietNotifications()),
        clockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: screen),
    ));
    await settle(tester);
    return db;
  }

  Future<void> close(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 4);
    await tester.runAsync(db.close);
  }

  testWidgets('exercise stats: the e1RM chart, drawn, then with a point selected', (tester) async {
    final db = await open(tester, const ProgressScreen(initialTab: 1));
    // The lift with the most sessions in the seed.
    final rows = await tester.runAsync(() => db.customSelect('SELECT exercise_id AS id, COUNT(DISTINCT session_id) AS n FROM session_exercises GROUP BY exercise_id ORDER BY n DESC LIMIT 1').get());
    final id = rows!.first.read<String>('id');
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_QuietNotifications()),
        clockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: ExerciseDetailScreen(exerciseId: id, initialTab: ExerciseTab.stats)),
    ));
    await settle(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_screen_exercise_stats.png'));
    final plot = tester.getRect(find.byKey(const ValueKey('e1rm-plot')));
    await tester.tapAt(plot.center);
    await settle(tester, 6);
    expect(find.byKey(const ValueKey('e1rm-tooltip')), findsOneWidget, reason: 'a tap selects the nearest session');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_screen_exercise_stats_selected.png'));
    await close(tester, db);
  });

  for (final (name, screen) in <(String, Widget)>[
    ('home', const HomeScreen()),
    ('train', const TrainScreen()),
    ('progress_cardio', const ProgressScreen(initialTab: 3)),
    ('profile', const ProfileScreen()),
    ('progress_body', const ProgressScreen()),
    ('progress_lifts', const ProgressScreen(initialTab: 1)),
    ('progress_history', const ProgressScreen(initialTab: 2)),
    ('exercise', ExerciseDetailScreen(exerciseId: v2('Barbell_Curl'))),
    ('exercise_rank', ExerciseDetailScreen(exerciseId: v2('Barbell_Curl'), initialTab: ExerciseTab.rank)),
    ('settings', const SettingsScreen()),
  ]) {
    testWidgets('$name at rest', (tester) async {
      final db = await open(tester, screen);
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_screen_$name.png'));
      await close(tester, db);
    });
  }
}
