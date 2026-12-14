import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/router.dart';

import 'harness.dart';

String _csv() {
  String d(int daysAgo) {
    final t = DateTime.now().subtract(Duration(days: daysAgo));
    String two(int v) => v.toString().padLeft(2, '0');
    return '${t.year}-${two(t.month)}-${two(t.day)} 08:00:00';
  }

  final rows = StringBuffer('Date,Duration,Workout Name,Exercise Name,Set Order,Weight,Reps,Distance,Seconds,RPE,Notes\n');
  for (final (day, ex, w, r) in [(21, 'Chest Press', 130.0, 8), (14, 'Lat Pulldown', 150.0, 8), (3, 'Leg Press', 400.0, 10), (1, 'EZ Bar Curl', 60.0, 10)]) {
    for (var s = 0; s < 3; s++) {
      rows.write('${d(day)},01 hours 00 minutes 00 seconds,,$ex,$s,$w,$r,0,0,,\n');
    }
  }
  return rows.toString();
}

/// Nothing is ever hidden behind the floating tab bar: every main tab scrolls its last element fully above it, sheets open above it
/// (root navigator) and clear the bottom safe area, snackbars float above it, multi-step flows have no tab bar.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tabs, sheets and snackbars never sit under the tab bar', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await tester.runAsync(() async {
      final catalog = await ExerciseRepository(h.db!).watchCatalog().first;
      final s = LiftoffImportService(h.db!);
      await s.commit(await s.preview(_csv(), catalog: catalog), catalog: catalog, settings: const SettingsModel(), now: DateTime.now());
    });
    await h.pumpApp();
    await h.settle(15);

    final problems = <String>[];
    final view = tester.view;
    final screenH = view.physicalSize.height / view.devicePixelRatio;
    final safeBottom = view.padding.bottom / view.devicePixelRatio;
    double barTop() => tester.getRect(find.byKey(const ValueKey('floating-tab-bar'))).top;

    /// The tallest vertical scrollable on screen, scrolled to its end.
    Future<void> scrollToEnd() async {
      for (var k = 0; k < 8; k++) {
        for (final e in find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).evaluate()) {
          final pos = ((e as StatefulElement).state as ScrollableState).position;
          if (pos.hasPixels && pos.viewportDimension > 300) pos.jumpTo(pos.maxScrollExtent);
        }
        await h.settle(2);
      }
    }

    /// The lowest text inside the main scrollable must end above the tab bar, and be reachable (a tap there lands on the text).
    Future<void> checkLastElement(String name, {bool bar = true}) async {
      await scrollToEnd();
      final viewport = find
          .byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)
          .evaluate()
          .map((e) => (e.renderObject! as RenderBox))
          .where((b) => b.size.height > 300)
          .map((b) => b.localToGlobal(Offset.zero) & b.size)
          .toList();
      if (viewport.isEmpty) {
        problems.add('$name: no scrollable found');
        return;
      }
      Rect? last;
      Element? lastEl;
      for (final e in find.byType(Text).evaluate()) {
        final box = e.renderObject;
        if (box is! RenderBox || !box.attached || !box.hasSize) continue;
        // Only content of the scrollable (not the tab bar's or the live bar's own labels).
        final sc = Scrollable.maybeOf(e);
        if (sc == null || sc.axisDirection != AxisDirection.down) continue;
        final r = box.localToGlobal(Offset.zero) & box.size;
        // ignore: use_build_context_synchronously
        final sb = sc.context.findRenderObject();
        if (sb is! RenderBox || sb.size.height <= 300 || !((sb.localToGlobal(Offset.zero) & sb.size).contains(r.center))) continue;
        if (r.height <= 0) continue;
        if (r.bottom > screenH || r.top < 0) continue; // not on screen (scrolled out of the viewport)
        if (last == null || r.bottom > last.bottom) {
          last = r;
          lastEl = e;
        }
      }
      if (last == null) {
        problems.add('$name: no visible text');
        return;
      }
      // On a root page there is no tab bar: the limit is the bottom safe area.
      final top = bar ? barTop() : screenH - safeBottom + 2;
      if (last.bottom > top - 2) problems.add('$name: the last element ("${(lastEl!.widget as Text).data}") ends at ${last.bottom.toStringAsFixed(0)}, under the tab bar (top $top)');
      final hit = tester.hitTestOnBinding(last.center);
      if (!hit.path.any((e) => e.target == lastEl!.renderObject)) problems.add('$name: a tap on the last element ("${(lastEl!.widget as Text).data}" at $last) does not reach it');
    }

    Future<void> goTab(String key) async {
      await h.tap(find.byKey(ValueKey(key)));
      await h.settle(8);
    }

    debugPrint('STEP last element of every tab is above the tab bar');
    await goTab('tab-home');
    await checkLastElement('Home');
    await goTab('tab-train');
    await h.tap(find.byKey(const ValueKey('train-seg-routines')));
    await checkLastElement('Train / Routines');
    await h.tap(find.byKey(const ValueKey('train-seg-library')));
    await h.settle(6);
    await checkLastElement('Train / Library');
    await goTab('tab-cardio');
    await checkLastElement('Cardio');
    await goTab('tab-progress');
    for (final label in ['Body', 'Ranks', 'Lifts', 'History']) {
      await h.tap(find.descendant(of: find.byType(TabBar), matching: find.text(label)));
      await h.settle(6);
      await checkLastElement('Progress / $label');
    }
    await goTab('tab-profile');
    await checkLastElement('Profile');

    debugPrint('STEP pages pushed inside a tab: Cardio → Engine (in the tab, above the bar) and Progress → ladder (a root page)');
    await goTab('tab-cardio');
    final router = GoRouter.of(tester.element(find.byType(Scaffold).last));
    router.push(Routes.cardioEngine);
    await h.settle(12);
    if (find.byKey(const ValueKey('floating-tab-bar')).evaluate().isEmpty) problems.add('Engine: the tab bar is not showing (it is a page inside the tab)');
    await checkLastElement('Cardio / Engine');
    router.pop();
    await h.settle(6);
    await goTab('tab-progress');
    GoRouter.of(tester.element(find.byType(Scaffold).last)).push(Routes.ladder);
    await h.settle(12);
    await checkLastElement('Progress / Ladder', bar: false);
    GoRouter.of(tester.element(find.byType(Scaffold).last)).pop();
    await h.settle(6);

    debugPrint('STEP sheets open above the tab bar and clear the bottom safe area');
    for (final tab in ['tab-home', 'tab-train', 'tab-cardio', 'tab-progress', 'tab-profile']) {
      await goTab(tab);
      final ctx = tester.element(find.byType(Scaffold).last);
      showAppSheet<void>(
        context: ctx,
        builder: (_) => AppSheet(title: 'Sheet from $tab', children: [for (var i = 0; i < 3; i++) ListRow(title: Text('row $i')), const ListRow(key: ValueKey('sheet-last'), title: Text('last row'), chevron: false)]),
      );
      await h.settle(14);
      final last = tester.getRect(find.byKey(const ValueKey('sheet-last')));
      if (last.bottom > screenH - safeBottom + 0.5) problems.add('sheet from $tab: the last row ends at ${last.bottom}, inside the bottom safe area (${screenH - safeBottom})');
      final barBox = tester.renderObject(find.byKey(const ValueKey('floating-tab-bar'), skipOffstage: false));
      final hit = tester.hitTestOnBinding(tester.getRect(find.byKey(const ValueKey('floating-tab-bar'))).center);
      if (hit.path.any((e) => e.target == barBox)) problems.add('sheet from $tab: the tab bar is not covered by the sheet or its barrier');
      await tester.tapAt(const Offset(200, 50)); // the barrier
      await h.settle(8);
      if (find.byKey(const ValueKey('sheet-last')).evaluate().isNotEmpty) problems.add('sheet from $tab did not close from the barrier');
    }

    debugPrint('STEP snackbars float above the tab bar');
    for (final tab in ['tab-home', 'tab-train', 'tab-cardio', 'tab-progress', 'tab-profile']) {
      await goTab(tab);
      final ctx = tester.element(find.byType(Scaffold).last);
      ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Hello snack'), duration: Duration(seconds: 30)));
      await h.settle(8);
      final snack = tester.getRect(find.byType(SnackBar));
      if (snack.bottom > barTop() + 0.5) problems.add('snackbar on $tab ends at ${snack.bottom}, under the tab bar (top ${barTop()})');
      ScaffoldMessenger.of(ctx).clearSnackBars();
      await h.settle(4);
    }

    debugPrint('STEP the questionnaire is a full-screen flow without the tab bar');
    await goTab('tab-cardio');
    await h.tap(find.byKey(const ValueKey('cardio-setup')));
    await h.waitFor(find.byKey(const ValueKey('q-goal-health')));
    if (find.byKey(const ValueKey('tab-home')).evaluate().isNotEmpty) problems.add('questionnaire: the tab bar is visible');
    final next = tester.getRect(find.byKey(const ValueKey('q-next')));
    if (next.bottom > screenH - safeBottom) problems.add('questionnaire: Next is inside the bottom safe area');

    if (problems.isNotEmpty) debugPrint('OVERLAP PROBLEMS:\n${problems.join('\n')}');
    expect(problems, isEmpty, reason: problems.join('\n'));
    await h.dispose();
  });
}
