import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/import/domain/liftoff.dart' show lbPerKg;
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/workout/domain/set_kinds.dart';
import 'package:spotter/features/workout/domain/drop_suggestions.dart';

import 'harness.dart';
import 'logger_helpers.dart';

/// Logger v3 screenshots (docs/screenshots/logger-v3): the active warm-up, the active working set, the plate sheet, and a suggested
/// drop after a missed set. Chest Press (plates on both sides) with two sessions of history, so the plates change from set to set.
///
///   flutter test integration_test/logger_v3_shots_test.dart -d SIM --dart-define=SHOTS_DIR=REPO/docs/screenshots/logger-v3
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

  testWidgets('Logger v3 shots: active warm-up, active working set, plate sheet, suggested drop after a missed set', (tester) async {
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
    final press = (await tester.runAsync(() => (db.select(db.sessionExercises)
          ..where((t) => t.sessionId.equals(session.id))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get()))!
        .firstWhere((e) => e.displayName == 'Chest Press');
    Future<List<WorkoutSet>> sets() async => (await tester.runAsync(() => (db.select(db.workoutSets)
          ..where((t) => t.sessionExerciseId.equals(press.id))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get()))!;
    var all = await sets();
    final warm = all.where((s) => s.isWarmup).toList();
    expect(warm, isNotEmpty);

    debugPrint('STEP 1: the active warm-up carries the plate chip; no caption lines');
    await h.scrollToTop();
    if (find.textContaining('warm-ups hidden').evaluate().isNotEmpty) {
      await h.tap(find.textContaining('warm-ups hidden'));
    }
    await h.waitFor(find.byKey(ValueKey('plate-chip-${warm.first.id}')));
    await h.deviceShot('1-active-warm-up');

    debugPrint('STEP 2: warm-ups done → the active working set, range in the REPS cell, its plate change');
    for (final w in warm) {
      await checkSet(h, w);
      await h.settle(4);
      if (find.text('Skip').evaluate().isNotEmpty) await h.tap(find.text('Skip'));
    }
    all = await sets();
    final set1 = all.firstWhere((s) => s.isWorkingSet);
    await h.scrollToTop();
    await h.waitFor(find.byKey(ValueKey('plate-chip-${set1.id}')));
    expect(find.byKey(ValueKey('reps-hint-${set1.id}')), findsOneWidget);
    await h.deviceShot('2-active-working-set');

    debugPrint('STEP 3: the plate sheet');
    await h.tap(find.byKey(ValueKey('plate-chip-${set1.id}')));
    await h.waitFor(find.byKey(const ValueKey('plate-sheet')), scroll: false);
    await h.deviceShot('3-plate-sheet');
    await tester.tapAt(const Offset(10, 60));
    await h.settle(6);

    debugPrint('STEP 4: set 1 logged at 2 reps (under 4–6) → a suggested drop right under it');
    await openCell(h, set1, 'reps');
    await typeOnKeypad(h, '2');
    await h.tap(find.byKey(const ValueKey('key-hide')));
    await h.settle(4);
    await checkSet(h, set1);
    await h.settle(10);
    all = await sets();
    final i = all.indexWhere((s) => s.id == set1.id);
    final drop = all[i + 1];
    expect(drop.technique, suggestedDropTechnique);
    expect(drop.adjustReason, missedRangeDropReason);
    await h.waitFor(find.byKey(ValueKey('suggested-drop-${drop.id}')));
    await h.deviceShot('4-suggested-drop-after-missed-set');

    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
