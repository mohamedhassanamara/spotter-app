// Logger v3 widgets: the range inside the REPS cell, the plate chip on the active set only, the plate sheet, the suggested drop row,
// no overflow at 375 / 430 pt and text ×1.0 / ×1.3, the rest row in full, one ⓘ, the rank strip as one tap target, the "Ready for" line.
import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm, Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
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
import 'package:spotter/features/coach/domain/suggestion_engine.dart' show formatKg;
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/readiness/data/readiness_repository.dart';
import 'package:spotter/features/workout/data/session_repository.dart';
import 'package:spotter/features/workout/domain/drop_suggestions.dart';
import 'package:spotter/features/workout/domain/set_kinds.dart';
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
  final coach = CoachContext(
    history: TrainingHistory.empty,
    readiness: null,
    overloaded: const {},
    freezes: const {},
    increments: Increments.defaults,
    now: now,
  );

  Future<void> settle(WidgetTester tester, [int n = 15]) async {
    for (var i = 0; i < n; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// A Barbell Curl (plates on a bar, 8–12, 2 working sets of 40 kg) in an active session.
  Future<AppDatabase> open(WidgetTester tester, {double width = 430, double scale = 1}) async {
    final db = AppDatabase(NativeDatabase.memory());
    await tester.runAsync(() async {
      final ex = ExerciseRepository(db);
      await ex.ensureSeeded();
      final catalog = await ex.watchCatalog().first;
      final sessions = SessionRepository(db);
      final id = await sessions.start(name: 'Arms', coach: coach, catalog: catalog);
      await sessions.addExercise(
          sessionId: id, info: catalog[v2('Barbell_Curl')]!, range: const RepRange(8, 12), targetSets: 2, restSeconds: 90, targetRir: 0, coach: coach);
      // A new exercise starts on the empty bar; plan 40 kg (the suggestion itself, so logging it is no override).
      await db.customUpdate('UPDATE workout_sets SET weight = 40, suggested_weight = 40 WHERE is_warmup = 0');
    });
    tester.view.physicalSize = Size(width, 1600);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(db),
        notificationServiceProvider.overrideWithValue(_QuietNotifications()),
        clockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(theme: buildAppTheme(), home: const ActiveWorkoutScreen()),
    ));
    await settle(tester, 20);
    return db;
  }

  Future<void> close(WidgetTester tester, AppDatabase db) async {
    await tester.pumpWidget(const SizedBox());
    await settle(tester, 3);
    await tester.runAsync(db.close);
  }

  Future<List<WorkoutSet>> rows(WidgetTester tester, AppDatabase db) async =>
      (await tester.runAsync(() => (db.select(db.workoutSets)..orderBy([(t) => OrderingTerm.asc(t.position)])).get()))!;

  Iterable<String> keysStarting(String prefix) => find
      .byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith(prefix))
      .evaluate()
      .map((e) => (e.widget.key! as ValueKey<String>).value);

  Future<void> openDetails(WidgetTester tester) async {
    await tester.tap(find.byKey(ValueKey(keysStarting('prescription-').firstWhere((k) => !k.startsWith('prescription-info')))));
    await settle(tester);
  }

  testWidgets('range inside the REPS cell (only when it differs), no caption lines, plate chip on the active set only', (tester) async {
    final db = await open(tester);
    final sets = await rows(tester, db);
    final working = sets.where((s) => s.isWorkingSet).toList();
    final hint = find.descendant(of: find.byKey(ValueKey('cell-reps-${working.first.id}')), matching: find.byKey(ValueKey('reps-hint-${working.first.id}')));
    expect(hint, findsOneWidget);
    expect(tester.widget<Text>(hint).data, '8–12');
    expect(keysStarting('target-line-'), isEmpty);
    expect(keysStarting('adjusted-caption-'), isEmpty);
    // Exactly one plate chip, on the first set (the active one: a warm-up when there are warm-ups).
    final chips = keysStarting('plate-chip-').toList();
    expect(chips, ['plate-chip-${sets.first.id}']);
    expect(find.descendant(of: find.byKey(ValueKey(chips.single)), matching: find.textContaining('Load')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ValueKey(chips.single)), matching: find.textContaining('/ side')), findsOneWidget);
    await close(tester, db);
  });

  testWidgets('the plate sheet: to-scale visual, total, change from the previous set', (tester) async {
    final db = await open(tester);
    final first = (await rows(tester, db)).first;
    await tester.tap(find.byKey(ValueKey('plate-chip-${first.id}')));
    await settle(tester, 10);
    expect(find.byKey(const ValueKey('plate-sheet')), findsOneWidget);
    expect(find.byKey(const ValueKey('plate-visual')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const ValueKey('plate-total'))).data, '${formatKg(first.weight)} kg');
    expect(find.byKey(const ValueKey('plate-change')), findsOneWidget);
    await close(tester, db);
  });

  testWidgets('a working set logged below the range: a dimmed "Suggested drop" row right under it, no rest timer', (tester) async {
    final db = await open(tester);
    var sets = await rows(tester, db);
    final w1 = sets.firstWhere((s) => s.isWorkingSet);
    // Warm-ups out of the way, then set 1 at its suggested weight for 5 reps (below 8).
    await tester.runAsync(() async {
      final repo = SessionRepository(db);
      for (final s in sets.where((s) => s.isWarmup)) {
        await repo.completeSet(s, weight: s.weight, reps: s.reps, rpe: null, isWarmup: true, now: now);
      }
      await repo.updateSet(w1.id, reps: 5);
    });
    await settle(tester);
    await tester.tap(find.descendant(of: find.byKey(ValueKey('set-${w1.id}')), matching: find.byTooltip('Complete set')));
    await settle(tester, 25);
    sets = await rows(tester, db);
    final i = sets.indexWhere((s) => s.id == w1.id);
    final drop = sets[i + 1];
    expect(drop.kind, SetKind.drop);
    expect(drop.technique, suggestedDropTechnique);
    expect(drop.adjustReason, missedRangeDropReason);
    expect(find.byKey(ValueKey('suggested-drop-${drop.id}')), findsOneWidget);
    expect(find.text('Suggested drop'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(ValueKey('reps-hint-${drop.id}'))).data, 'aim ${drop.reps}+');
    expect(find.byKey(ValueKey('adjusted-${drop.id}')), findsOneWidget, reason: 'the "target changed" marker');
    final fade = tester.widget<AnimatedOpacity>(find.ancestor(of: find.byKey(ValueKey('set-label-${drop.id}')), matching: find.byType(AnimatedOpacity)).first);
    expect(fade.opacity, 0.5, reason: 'dimmed until accepted');
    expect(find.byKey(const ValueKey('dock-rest')), findsNothing, reason: 'no rest between a set and its drop');
    await close(tester, db);
  });

  for (final width in [375.0, 430.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('no overflow at $width pt, text ×$scale; "Rest 1:30" in full with the pencil and the switch', (tester) async {
        final db = await open(tester, width: width, scale: scale);
        expect(tester.takeException(), isNull);
        final sets = await rows(tester, db);
        expect(keysStarting('plate-chip-'), hasLength(1));
        final w1 = sets.firstWhere((s) => s.isWorkingSet);
        expect(find.byKey(ValueKey('reps-hint-${w1.id}')), findsOneWidget);
        // The rest label is never cut: its text fits the box it is laid out in. (It is one tap away, behind the line under the name.)
        await openDetails(tester);
        expect(tester.takeException(), isNull);
        final id = keysStarting('rest-text-').single;
        final text = tester.widget<Text>(find.byKey(ValueKey(id)));
        expect(text.data, 'Rest 1:30');
        final para = tester.renderObject<RenderParagraph>(find.descendant(of: find.byKey(ValueKey(id)), matching: find.byType(RichText)));
        expect(para.didExceedMaxLines, isFalse, reason: 'truncated at $width pt ×$scale');
        expect(keysStarting('rest-pencil-'), hasLength(1));
        expect(keysStarting('rest-switch-'), hasLength(1));
        expect(tester.getSize(find.byKey(ValueKey(id.replaceFirst('rest-text-', 'rest-edit-')))).height, greaterThanOrEqualTo(44));
        await close(tester, db);
      });
    }
  }

  testWidgets('one ⓘ per card (the prescription line); tapping anywhere on the rank strip opens the rank details', (tester) async {
    final db = await open(tester);
    // With a bodyweight, so the strip opens the rank details (without one it asks for it, from the same tap target).
    await tester.runAsync(() => BodyWeightRepository(db).addManual(80, at: now));
    await settle(tester);
    expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget, reason: 'the rank line has no ⓘ of its own');
    expect(keysStarting('rank-info-'), isEmpty);
    await openDetails(tester);
    final strip = find.byKey(ValueKey(keysStarting('rank-strip-').firstWhere((k) => !k.startsWith('rank-strip-badge') && !k.startsWith('rank-strip-label') && !k.startsWith('rank-strip-lp'))));
    final pres = find.byKey(ValueKey(keysStarting('prescription-').firstWhere((k) => !k.startsWith('prescription-info'))));
    // Tap targets: at least 44 pt tall, and they don't overlap.
    expect(tester.getSize(strip).height, greaterThanOrEqualTo(44));
    expect(tester.getSize(pres).height, greaterThanOrEqualTo(44));
    expect(tester.getRect(strip).overlaps(tester.getRect(pres)), isFalse);
    for (final part in ['rank-strip-badge-', 'rank-strip-lp-', 'rank-row-line2-']) {
      await tester.tap(find.byKey(ValueKey(keysStarting(part).single)));
      await settle(tester, 10);
      expect(find.byKey(const ValueKey('rank-detail-sheet')), findsOneWidget, reason: part);
      await tester.tapAt(const Offset(10, 10));
      await settle(tester, 10);
      expect(find.byKey(const ValueKey('rank-detail-sheet')), findsNothing);
    }
    await close(tester, db);
  });

  testWidgets('holding before a big jump: the "Ready for" line sits in the prescription area', (tester) async {
    final db = await open(tester);
    expect(keysStarting('jump-ready-'), isEmpty);
    await tester.runAsync(() async {
      final row = await db.select(db.sessionExercises).getSingle();
      final j = jsonDecode(row.suggestionJson!) as Map<String, dynamic>..['ready'] = 'Ready for 45 kg: 20 / 21 effective reps';
      await (db.update(db.sessionExercises)..where((t) => t.id.equals(row.id))).write(SessionExercisesCompanion(suggestionJson: Value(jsonEncode(j))));
    });
    await settle(tester);
    final line = find.byKey(ValueKey(keysStarting('jump-ready-').single));
    expect(tester.widget<Text>(line).data, 'Ready for 45 kg: 20 / 21 effective reps');
    expect(find.ancestor(of: line, matching: find.byKey(ValueKey(keysStarting('prescription-').firstWhere((k) => !k.startsWith('prescription-info'))))), findsOneWidget);
    expect(keysStarting('jump-ready-'), hasLength(1), reason: 'one line per slot, not a caption on every row');
    await close(tester, db);
  });
}
