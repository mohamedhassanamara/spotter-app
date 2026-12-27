import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/cardio/data/imported_session_repository.dart';
import 'package:spotter/features/cardio/domain/session_analysis.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';

import 'harness.dart';
import '../test/support/fake_cardio.dart';

/// Shared by the experience tour and the frame-timing run (docs/experience): the seed, real-time waits, presses that last
/// long enough to be seen, and the request files tool/experience_capture.sh answers.
const experienceDir = String.fromEnvironment('SHOTS_DIR');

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

/// Three weeks of lifting and one imported run, then a cold start.
Future<void> seedExperience(AppHarness h) async {
  await h.tester.runAsync(() async {
    final db = h.db!;
    final catalog = await ExerciseRepository(db).watchCatalog().first;
    final s = LiftoffImportService(db);
    await s.commit(await s.preview(_csv(), catalog: catalog), catalog: catalog, settings: const SettingsModel(), now: DateTime.now());
    final now = DateTime.now();
    final at = DateTime(now.year, now.month, now.day - 2, 6, 30);
    await ImportedSessionRepository(db).insertImported(
      healthWorkoutId: 'experience-run',
      activityType: 'running',
      title: 'Running',
      start: at,
      end: at.add(const Duration(minutes: 40)),
      analysis: const SessionAnalysis(durationSec: 2400, zoneSeconds: {1: 600, 2: 1800}, mainZone: 2, mainZonePct: 75, avgHr: 145, maxHr: 158, hrDriftPct: 2.1, hrRecovery1m: 25, load: 66),
      importedAt: at,
    );
  });
  await h.pumpApp();
}

extension ExperienceHarness on AppHarness {
  GoRouter get router => GoRouter.of(tester.element(find.byType(Scaffold).first));

  /// Real time passing (the frames keep coming: the binding is fully live).
  Future<void> wait(int ms) async {
    await tester.runAsync(() => Future<void>.delayed(Duration(milliseconds: ms)));
    await tester.pump();
  }

  /// A tap a person could have made: the finger stays down for a moment, so the press feedback shows.
  Future<void> press(Finder finder, {int hold = 110, int after = 500}) async {
    await waitFor(finder);
    await tester.ensureVisible(finder.first);
    await wait(120);
    final g = await tester.startGesture(tester.getCenter(finder.first));
    await wait(hold);
    await g.up();
    await wait(after);
  }

  Future<void> _request(String file) async {
    if (experienceDir.isEmpty) return;
    final f = File('$experienceDir/$file');
    await tester.runAsync(() async {
      Directory(experienceDir).createSync(recursive: true);
      f.writeAsStringSync('1');
      final end = DateTime.now().add(const Duration(seconds: 20));
      while (f.existsSync() && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
  }

  /// A screenshot of the whole simulator screen, without the settle of [AppHarness.deviceShot] (usable in the middle of a recording).
  Future<void> snap(String name) => _request('.req-$name');

  Future<void> startRecording(String name) async {
    await _request('.rec-start-$name');
    await wait(400);
  }

  Future<void> stopRecording() => _request('.rec-stop');

  Future<void> quitCapture() async {
    if (experienceDir.isEmpty) return;
    await tester.runAsync(() async => File('$experienceDir/.quit').writeAsStringSync('1'));
  }

  /// One slow scroll gesture of [dy] logical pixels on the last vertical list of the page.
  Future<void> swipe(double dy, {int ms = 350}) async {
    final scrollables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    if (scrollables.evaluate().isEmpty) return;
    await tester.timedDrag(scrollables.last, Offset(0, dy), Duration(milliseconds: ms), warnIfMissed: false);
  }
}
