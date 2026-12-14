import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';

import 'harness.dart';
import 'logger_helpers.dart';

/// The workout logger in all its states, for docs/redesign/{before,after}/logger:
///   tool/device_shots.sh SIM docs/redesign/after/logger &
///   flutter test integration_test/redesign_logger_shots_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/redesign/after/logger
/// Only keys and texts that exist in the old and the new logger are used, so the same script produces both sets.
String _csv() {
  String d(int daysAgo) {
    final t = DateTime.now().subtract(Duration(days: daysAgo));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} 08:00:00';
  }

  final rows = StringBuffer('Date,Duration,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE,Notes\n');
  for (final (day, ex, w, r) in [(7, 'Chest Press', 130.0, 8), (7, 'Machine Chest Fly', 140.0, 12), (7, 'Straight Arm Pulldown', 40.0, 12), (3, 'Chest Press', 135.0, 8)]) {
    for (var s = 0; s < 3; s++) {
      rows.write('${d(day)},01 hours 00 minutes 00 seconds,,$ex,$s,$w,$r,0,0,,\n');
    }
  }
  return rows.toString();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Logger states: active set, keypad, resting, superset, drop set, all done, finish', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await tester.runAsync(() async {
      final catalog = await ExerciseRepository(h.db!).watchCatalog().first;
      final s = LiftoffImportService(h.db!);
      await s.commit(await s.preview(_csv(), catalog: catalog), catalog: catalog, settings: const SettingsModel(), now: DateTime.now());
    });
    await h.pumpApp();
    final missing = <String>[];
    Future<void> step(String name, Future<void> Function() body) async {
      debugPrint('STEP $name');
      try {
        await body();
      } catch (e) {
        missing.add('$name: ${e.toString().split('\n').first}');
      }
    }

    await h.goTrain();
    await h.scrollToTop();
    await h.tap(find.text('Start').at(0));
    await h.waitFor(find.byKey(const ValueKey('workout-clock')));
    await h.settle(10);
    await step('active set', () async => h.deviceShot('1-active-set'));

    final sets = await activeSets(h);
    final names = sets.keys.toList();
    final first = sets[names.first]!;

    await step('keypad', () async {
      await openCell(h, first[0], 'kg');
      await h.settle(4);
      await h.deviceShot('2-keypad-open');
      await h.tap(find.byKey(const ValueKey('key-hide')));
    });

    await step('resting', () async {
      await checkSet(h, first[0]);
      await h.settle(6);
      await h.deviceShot('3-set-done-resting');
    });

    await step('drop set', () async {
      await h.tap(find.byKey(ValueKey('set-label-${first[1].id}')));
      await h.tap(find.byKey(const ValueKey('follow-drop')));
      await h.settle(8);
      await h.deviceShot('4-drop-set');
    });

    await step('superset', () async {
      final ex = (await tester.runAsync(() => h.db!.select(h.db!.sessionExercises).get()))!;
      final active = await tester.runAsync(() => (h.db!.select(h.db!.sessions)..where((t) => t.status.equals('active'))).getSingle());
      final mine = ex.where((e) => e.sessionId == active!.id).toList()..sort((a, b) => a.position.compareTo(b.position));
      await h.scrollToTop();
      await h.tap(find.byKey(ValueKey('menu-${mine[0].id}')));
      await h.tap(find.text('Superset with…'));
      await h.tap(find.byKey(ValueKey('superset-with-${mine[1].id}')));
      await h.settle(8);
      await h.scrollToTop();
      await h.deviceShot('5-superset');
    });

    await step('scrolled (sticky header)', () async {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -520));
      await h.settle(6);
      await h.deviceShot('6-scrolled');
      await h.scrollToTop();
    });

    await step('finish with sets left', () async {
      await h.scrollToTop();
      await h.tap(find.text('Finish'));
      await h.settle(10);
      await h.deviceShot('7-finish-sets-left');
      await tester.tapAt(const Offset(200, 40)); // the barrier: keep going
      await h.settle(8);
    });

    await step('all done', () async {
      for (var round = 0; round < 3; round++) {
        final all = await activeSets(h);
        for (final list in all.values) {
          for (final s in list) {
            final row = await setRow(h, s.id);
            if (row.completed) continue;
            final tick = find.descendant(of: find.byKey(ValueKey('set-${s.id}')), matching: find.byTooltip('Complete set'));
            if (tick.evaluate().isEmpty) {
              await h.waitFor(tick, reason: 'set ${s.id}');
            }
            await h.tap(tick);
            // A reason sheet only appears for sets that differ from the suggestion: not here.
          }
        }
      }
      await h.scrollToTop();
      await h.deviceShot('8-all-done');
    });

    await step('finish', () async {
      await h.scrollToTop();
      await h.tap(find.text('Finish'));
      await h.settle(10);
      await h.deviceShot('9-finish-all-done');
    });

    debugPrint('MISSING (${missing.length}):\n${missing.join('\n')}');
    await h.dispose();
  });
}
