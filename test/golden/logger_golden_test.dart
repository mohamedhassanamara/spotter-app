import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/core/notifications/notification_service.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/presentation/active_workout_screen.dart';

import 'golden_helpers.dart';

class _QuietNotifications extends NotificationService {
  @override
  Future<void> init() async {}
  @override
  Future<void> scheduleRestDone(DateTime at, {String body = ''}) async {}
  @override
  Future<void> cancelRest() async {}
}

/// The workout logger in its states: the active set, resting, the keypad open, and everything done.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  setUpAll(loadGoldenFonts);
  final now = DateTime(2026, 10, 12, 18);

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 15; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<AppDatabase> open(WidgetTester tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    CoachContext coach() => CoachContext(history: TrainingHistory.empty, readiness: null, overloaded: const {}, freezes: const {}, increments: Increments.defaults, now: now);
    await tester.runAsync(() async {
      final ex = ExerciseRepository(db);
      await ex.ensureSeeded(jsonOverride: File('assets/exercises.json').readAsStringSync());
      final catalog = await ex.watchCatalog().first;
      final sessions = SessionRepository(db);
      final id = await sessions.start(name: 'Push A', coach: coach(), catalog: catalog);
      for (final (exerciseId, sets) in [('Barbell_Curl', 3), ('Dumbbell_Bicep_Curl', 2)]) {
        final info = catalog[exerciseId] ?? catalog['Barbell_Curl']!;
        await sessions.addExercise(sessionId: id, info: info, range: const RepRange(8, 12), targetSets: sets, restSeconds: 90, targetRir: 2, coach: coach());
      }
    });
    useIphone(tester, height: 2556);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_QuietNotifications()),
        clockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(debugShowCheckedModeBanner: false, theme: buildAppTheme(), home: const ActiveWorkoutScreen()),
    ));
    await settle(tester);
    return db;
  }

  testWidgets('logger: active set, resting, keypad, all done', (tester) async {
    final db = await open(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/logger_1_active.png'));

    await tester.tap(find.byTooltip('Complete set').first);
    await settle(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/logger_2_resting.png'));

    final cell = find.byWidgetPredicate((w) => w.key is ValueKey && (w.key! as ValueKey).value.toString().startsWith('cell-kg-')).at(1); // set 1 is done: the next set's cell
    await tester.tap(cell);
    await settle(tester);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/logger_3_keypad.png'));
    await tester.tap(find.byKey(const ValueKey('key-hide')));
    await settle(tester);

    for (var i = 0; i < 6; i++) {
      final tick = find.byTooltip('Complete set');
      if (tick.evaluate().isEmpty) break;
      await tester.tap(tick.first);
      await settle(tester);
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/logger_4_all_done.png'));

    // Unmount first so no provider has a query in flight in the fake-async zone, then close the database.
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    await tester.runAsync(db.close);
  });
}
