import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/import/domain/liftoff.dart' show lbPerKg;
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/workout/domain/set_kinds.dart';
import 'package:spotter/features/workout/domain/drop_suggestions.dart';

import 'harness.dart';

/// Big jump: hold + one drop set (docs/screenshots/logger-v3/hold). Chest Press 2×4–6 + 1×20 with last week's 35 × 22 on the ×20
/// slot (top of the 18–22 band): 40 kg is +14 %, and 40 × 18 needs 25 reps at 35, so the ×20 set holds 35 for 23, a suggested drop
/// follows it, and the prescription area reads "1×20 · Ready for 40 kg: 22 / 25 effective reps". Also the rest row, in full.
///
///   flutter test integration_test/big_jump_hold_shots_test.dart -d SIM --dart-define=SHOTS_DIR=REPO/docs/screenshots/logger-v3/hold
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
      (14, [(60.0, 5), (60.0, 4), (35.0, 21)]),
      (7, [(60.0, 5), (60.0, 5), (35.0, 22)]),
    ])
      for (final (i, (kg, reps)) in sets.indexed) '${d(days)},$dur,,Chest Press,$i,${lb(kg)},$reps,0,0,,2*4-6/20',
  ];
  return 'Date,Duration,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE,Notes\n${rows.join('\n')}\n';
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Big jump hold shots: the Chest Press ×20 slot holds with one drop and the "Ready for" line; the rest row', (tester) async {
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
    final sets = (await tester.runAsync(() => (db.select(db.workoutSets)
          ..where((t) => t.sessionExerciseId.equals(press.id))
          ..orderBy([(t) => OrderingTerm.asc(t.position)]))
        .get()))!;
    final working = sets.where((s) => s.isWorkingSet).toList();
    final twenty = working.last;
    debugPrint('SETS ${[for (final s in sets) '${s.isWarmup ? 'W' : s.setType ?? 'S'} ${s.weight}×${s.reps}'].join(', ')}');
    expect(twenty.weight, closeTo(35, 0.6), reason: 'the ×20 set holds 35');
    expect(twenty.reps, 23, reason: 'beat 22');
    final i = sets.indexWhere((s) => s.id == twenty.id);
    expect(i + 1, lessThan(sets.length));
    final drop = sets[i + 1];
    expect(drop.technique, suggestedDropTechnique);
    expect(sets.where((s) => s.technique == suggestedDropTechnique), hasLength(1), reason: 'one drop, after the last set only');

    debugPrint('STEP 1: the card top: "Rest 3:00" in full, the rank strip, the prescription with the "Ready for" line');
    await h.scrollToTop();
    final ready = find.byKey(ValueKey('jump-ready-${press.id}'));
    await h.waitFor(ready);
    expect((tester.widget<Text>(ready)).data, contains('Ready for 40 kg: 22 / 25 effective reps'));
    expect(find.byKey(ValueKey('rest-text-${press.id}')), findsOneWidget);
    await tester.ensureVisible(find.byKey(ValueKey('rest-text-${press.id}')));
    await h.settle(4);
    await h.deviceShot('1-chest-press-rest-row-and-ready-line');

    debugPrint('STEP 2: the ×20 set (35 × 23) and its suggested drop');
    await h.waitFor(find.byKey(ValueKey('suggested-drop-${drop.id}')));
    await Scrollable.ensureVisible(tester.element(find.byKey(ValueKey('suggested-drop-${drop.id}'))), alignment: 0.75);
    await h.settle(6);
    await h.deviceShot('2-chest-press-x20-hold-and-drop');

    debugPrint('STEP 3: the why (ⓘ): the readiness explained');
    await h.scrollToTop();
    await h.tap(find.byKey(ValueKey('prescription-${press.id}')));
    await h.waitFor(find.textContaining('Each drop rep counts 0.3', findRichText: true));
    await Scrollable.ensureVisible(tester.element(find.textContaining('Each drop rep counts 0.3', findRichText: true).first), alignment: 0.3);
    await h.settle(6);
    await h.deviceShot('3-chest-press-why-readiness');

    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
