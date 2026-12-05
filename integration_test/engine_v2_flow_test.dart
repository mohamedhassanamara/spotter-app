import 'dart:convert';

import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/import/domain/liftoff.dart' show lbPerKg;
import 'package:spotter/features/library/data/exercise_repository.dart';

import 'harness.dart';

/// Chest Press (2 × 4–6, plates on both sides) twice: 60 kg for 6 then 4. Set 1 reached the top and set 2 is only one rep under the
/// bottom, so the weight goes up to 65 for set 1; set 2 would fall out of the range at 65, and going back to 60 only takes the 2.5 kg
/// plates off each side: easy, so set 2 is suggested at 60 with "remove 2.5 each side".
String _chestPressCsv() {
  String d(int daysAgo) {
    final t = DateTime.now().subtract(Duration(days: daysAgo));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} 11:00:00';
  }

  String lb(double kg) => (kg * lbPerKg).toStringAsFixed(6);
  const dur = '01 hours 00 minutes 00 seconds';
  final rows = [
    for (final (days, sets) in [
      (14, [(60.0, 5), (60.0, 4)]),
      (7, [(60.0, 6), (60.0, 4)]),
    ])
      for (final (i, (kg, reps)) in sets.indexed) '${d(days)},$dur,,Chest Press,$i,${lb(kg)},$reps,0,0,,2*4-6',
  ];
  return 'Date,Duration,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE,Notes\n${rows.join('\n')}\n';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Engine v2: a plate-loaded exercise shows a target per set, the plates to load and the change from set to set', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard(bodyweight: '106');
    final db = h.db!;
    await tester.runAsync(() async {
      final catalog = await ExerciseRepository(db).watchCatalog().first;
      final s = LiftoffImportService(db);
      await s.commit(await s.preview(_chestPressCsv(), catalog: catalog), catalog: catalog, settings: const SettingsModel(), now: DateTime.now());
    });
    await h.pumpApp();

    debugPrint('STEP Upper: start the workout');
    await h.goTrain();
    await h.waitFor(find.text('Upper'));
    await h.tap(find.text('Start').at(0));
    await h.waitFor(find.text('Chest Press'));

    final session = (await tester.runAsync(() => (db.select(db.sessions)..where((t) => t.status.equals('active'))).getSingle()))!;
    final exs = (await tester.runAsync(() => (db.select(db.sessionExercises)
          ..where((t) => t.sessionId.equals(session.id))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get()))!;
    final press = exs.firstWhere((e) => e.displayName == 'Chest Press');
    final sets = (await tester.runAsync(() => (db.select(db.workoutSets)
          ..where((t) => t.sessionExerciseId.equals(press.id))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get()))!;

    debugPrint('STEP per-set targets are stored: set 1 at 65, set 2 back at 60');
    final working = sets.where((s) => !s.isWarmup).toList();
    expect(working.length, 3, reason: 'the routine\'s sets, always: 2 × 4–6 and the 1 × 20 back-off');
    expect(working[0].weight, 65);
    expect(working[1].weight, 60, reason: 'set 2 stays at last time\'s weight: only plates come off');
    expect(working[0].suggestedWeight, 65);
    expect(working[1].suggestedWeight, 60);
    final json = jsonDecode(press.suggestionJson!) as Map<String, dynamic>;
    final stored = json['sets'] as List<dynamic>;
    expect(stored.length, 3);
    expect((stored[1] as Map<String, dynamic>)['wn'], 'remove 2.5 each side');
    expect((json['why'] as List<dynamic>).any((w) => (w as String).startsWith('Equipment: set 2 stays at 60 kg')), isTrue);

    debugPrint('STEP warm-ups only add plates');
    final warm = sets.where((s) => s.isWarmup).toList();
    expect(warm, isNotEmpty);
    for (var i = 1; i < warm.length; i++) {
      expect(warm[i].weight, greaterThan(warm[i - 1].weight));
    }
    expect(warm.last.weight, lessThan(65));

    debugPrint('STEP logger v3: no caption lines; the plate chip on the active set only, and its sheet');
    await h.scrollToTop();
    expect(find.byKey(ValueKey('target-line-${working[0].id}')), findsNothing);
    if (find.textContaining('warm-ups hidden').evaluate().isNotEmpty) {
      await h.tap(find.textContaining('warm-ups hidden'));
    }
    await h.waitFor(find.byKey(ValueKey('plate-chip-${warm.first.id}')), reason: 'the active warm-up shows its plates');
    expect(find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('plate-chip-')), findsOneWidget);
    expect(find.descendant(of: find.byKey(ValueKey('plate-chip-${warm.first.id}')), matching: find.textContaining('Load')), findsOneWidget);
    await h.tap(find.byKey(ValueKey('plate-chip-${warm.first.id}')));
    await h.waitFor(find.byKey(const ValueKey('plate-sheet')), scroll: false);
    await tester.tapAt(const Offset(10, 60));
    await h.settle(6);
    await h.shot('engine-v2-plates');

    debugPrint('STEP the why trail names the new stages');
    await h.tap(find.byKey(ValueKey('prescription-${press.id}')));
    await h.waitFor(find.byKey(ValueKey('why-${press.id}')));
    for (final stage in ['Base', 'Rule', 'Sets', 'Equipment', 'Weight']) {
      expect(find.descendant(of: find.byKey(ValueKey('why-${press.id}')), matching: find.textContaining(stage)), findsWidgets, reason: stage);
    }

    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
