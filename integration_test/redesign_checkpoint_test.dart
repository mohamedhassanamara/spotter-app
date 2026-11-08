import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/router.dart';

import 'harness.dart';

/// Phase 1 checkpoint: Home, the floating tab bar and its tab switch, the live workout bar, the component gallery.
String _csv() {
  String d(int daysAgo) {
    final t = DateTime.now().subtract(Duration(days: daysAgo));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} 08:00:00';
  }

  final rows = StringBuffer('Date,Duration,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE,Notes\n');
  for (final (day, ex, w, r) in [(21, 'Chest Press', 130.0, 8), (14, 'Lat Pulldown', 150.0, 8), (10, 'Chest Press', 143.3, 8), (3, 'Leg Press', 400.0, 10), (1, 'Lat Pulldown', 160.0, 8)]) {
    for (var s = 0; s < 3; s++) {
      rows.write('${d(day)},01 hours 00 minutes 00 seconds,,$ex,$s,$w,$r,0,0,,\n');
    }
  }
  return rows.toString();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Phase 1: Home, tab bar, live workout bar, gallery', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await tester.runAsync(() async {
      final catalog = await ExerciseRepository(h.db!).watchCatalog().first;
      final s = LiftoffImportService(h.db!);
      await s.commit(await s.preview(_csv(), catalog: catalog), catalog: catalog, settings: const SettingsModel(), now: DateTime.now());
    });
    await h.pumpApp();
    await h.settle(20);
    await h.deviceShot('home');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -600));
    await h.deviceShot('home-scrolled');
    await h.scrollToTop();

    await h.tap(find.byKey(const ValueKey('tab-train')));
    await tester.pump(const Duration(milliseconds: 120));
    await h.deviceShot('tab-switch-mid');
    await h.settle(10);
    await h.deviceShot('train-with-bar');
    await h.tap(find.byKey(const ValueKey('tab-progress')));
    await h.settle(10);
    await h.deviceShot('progress-with-bar');
    await h.tap(find.byKey(const ValueKey('tab-home')));
    await h.settle(10);

    await h.tap(find.byKey(const ValueKey('home-primary-action')));
    await h.waitFor(find.byKey(const ValueKey('workout-clock')));
    await h.tap(find.byTooltip('Minimize workout'));
    await h.settle(12);
    await h.deviceShot('live-bar-home');
    await h.tap(find.byKey(const ValueKey('tab-train')));
    await h.settle(10);
    await h.deviceShot('live-bar-train');

    GoRouter.of(tester.element(find.byType(Scaffold).first)).push(Routes.gallery);
    await h.settle(20);
    await h.deviceShot('gallery');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1400));
    await h.deviceShot('gallery-2');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1400));
    await h.deviceShot('gallery-3');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -1400));
    await h.deviceShot('gallery-4');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
