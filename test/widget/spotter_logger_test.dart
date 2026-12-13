// Spotter in the logger: its bubble never covers the inputs, the set rows or the keypad (375 and 430 pt, one or two
// exercises, keypad open or not); tap repeats, long-press mutes for the workout.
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
import 'package:spotter/features/companion/application/companion_controller.dart';
import 'package:spotter/features/companion/data/voice.dart';
import 'package:spotter/features/companion/domain/companion.dart';
import 'package:spotter/features/companion/domain/message_library.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/presentation/active_workout_screen.dart';

import '../support/library_ids.dart';

class _QuietNotifications extends NotificationService {
  @override
  Future<void> init() async {}
  @override
  Future<void> scheduleRestDone(DateTime at, {String body = ''}) async {}
  @override
  Future<void> cancelRest() async {}
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final now = DateTime(2026, 12, 1, 18);
  final coach = CoachContext(history: TrainingHistory.empty, readiness: null, overloaded: const {}, freezes: const {}, increments: Increments.defaults, now: now);

  Future<void> settle(WidgetTester tester, [int n = 15]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<(AppDatabase, FakeVoiceService)> open(WidgetTester tester, {required double width, required int exercises}) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      final ex = ExerciseRepository(db);
      await ex.ensureSeeded();
      final catalog = await ex.watchCatalog().first;
      final sessions = SessionRepository(db);
      final id = await sessions.start(name: 'Arms', coach: coach, catalog: catalog);
      final curl = catalog[v2('Barbell_Curl')]!;
      final other = catalog.values.firstWhere((e) => e.id != curl.id && e.name.contains('Curl'));
      for (final info in [curl, other].take(exercises)) {
        await sessions.addExercise(sessionId: id, info: info, range: const RepRange(8, 12), targetSets: 2, restSeconds: 90, targetRir: 0, coach: coach);
      }
      await db.customUpdate('UPDATE workout_sets SET weight = 40, suggested_weight = 40 WHERE is_warmup = 0');
    });
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final voice = FakeVoiceService();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_QuietNotifications()),
        clockProvider.overrideWithValue(() => now),
        voiceServiceProvider.overrideWithValue(voice),
        messageLibraryProvider.overrideWith((ref) => MessageLibrary.parse(File('assets/companion/messages.json').readAsStringSync())),
      ],
      child: MaterialApp(theme: buildAppTheme(), home: const ActiveWorkoutScreen()),
    ));
    await settle(tester, 20);
    return (db, voice);
  }

  Future<void> close(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await tester.runAsync(db.close);
  }

  ProviderContainer container(WidgetTester tester) => ProviderScope.containerOf(tester.element(find.byType(ActiveWorkoutScreen)));

  Future<void> sayLongLine(WidgetTester tester) async {
    final c = container(tester).read(companionProvider.notifier);
    c.director.resetWorkout();
    await tester.runAsync(() => c.say(CompanionEvent.pr, values: {'exercise': 'Barbell Curl With A Very Long Name', 'prLabel': 'e1RM 62.5 kg'}));
    await settle(tester, 12); // the previous bubble (the greeting) has faded out
  }

  /// Everything the bubble must never cover.
  List<(String, Rect)> protectedRects(WidgetTester tester) => [
        for (final e in find
            .byWidgetPredicate((w) =>
                w.key is ValueKey<String> &&
                RegExp(r'^(cell-|swipe-row-|set-\d|prev-|effort-|workout-keypad)').hasMatch((w.key! as ValueKey<String>).value))
            .evaluate())
          if (e.renderObject is RenderBox && (e.renderObject! as RenderBox).hasSize)
            ((e.widget.key! as ValueKey<String>).value, tester.getRect(find.byWidget(e.widget))),
      ];

  for (final width in [375.0, 430.0]) {
    for (final exercises in [1, 2]) {
      testWidgets('the bubble never overlaps inputs, set rows or the keypad at $width pt, $exercises exercise(s)', (tester) async {
        final (db, _) = await open(tester, width: width, exercises: exercises);
        expect(find.byKey(const ValueKey('spotter-logger')), findsOneWidget);
        await sayLongLine(tester);
        final bubble = find.byKey(const ValueKey('spotter-bubble'));
        expect(bubble, findsOneWidget);
        final b = tester.getRect(bubble);
        final strip = tester.getRect(find.byKey(const ValueKey('spotter-strip')));
        expect(strip.contains(b.topLeft) && strip.contains(b.bottomRight - const Offset(0.01, 0.01)), isTrue, reason: 'bubble $b inside the strip $strip');
        for (final (k, r) in protectedRects(tester)) {
          expect(b.overlaps(r), isFalse, reason: 'bubble $b covers $k $r');
        }
        expect(b.overlaps(tester.getRect(find.byKey(const ValueKey('spotter-logger')))), isFalse, reason: 'nor the mascot');

        // Keypad open: still clear.
        final cell = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('cell-kg-')).first;
        await tester.tap(cell);
        await settle(tester, 12);
        expect(find.byKey(const ValueKey('workout-keypad')), findsOneWidget);
        await sayLongLine(tester);
        final b2 = tester.getRect(find.byKey(const ValueKey('spotter-bubble')));
        for (final (k, r) in protectedRects(tester)) {
          expect(b2.overlaps(r), isFalse, reason: 'keypad open: bubble $b2 covers $k $r');
        }
        await close(tester, db);
      });
    }
  }

  testWidgets('tap repeats the last line; long-press mutes Spotter for this workout', (tester) async {
    final (db, _) = await open(tester, width: 375, exercises: 2);
    await sayLongLine(tester);
    final c = container(tester).read(companionProvider.notifier);
    c.dismiss();
    await settle(tester, 10);
    expect(find.byKey(const ValueKey('spotter-bubble')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('spotter-logger')));
    await settle(tester, 10);
    expect(find.byKey(const ValueKey('spotter-bubble')), findsOneWidget, reason: 'the same line again');

    await tester.longPress(find.byKey(const ValueKey('spotter-logger')));
    await settle(tester, 10);
    expect(find.byKey(const ValueKey('spotter-muted-badge')), findsOneWidget);
    final said = await tester.runAsync(() => c.say(CompanionEvent.pr, values: {'exercise': 'Curl', 'prLabel': 'e1RM 60 kg'}));
    expect(said, isNull, reason: 'muted for this workout');
    await close(tester, db);
  });
}
