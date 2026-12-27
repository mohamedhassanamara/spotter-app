import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:spotter/app.dart';
import 'package:spotter/core/content.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/diagnostics/error_log.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart' show liftoffStreakDays;

/// Shared helpers for the tap-driven flows. Every flow starts from a fresh install.
class AppHarness {
  AppHarness(this.tester);
  final WidgetTester tester;
  AppDatabase? db;

  /// Extra provider overrides (e.g. a fixture instead of the iOS document picker).
  List<Override> overrides = const [];

  /// Deletes the database (fresh install), opens a new one, launches the app.
  Future<void> launchFresh({List<Override> overrides = const []}) async {
    this.overrides = overrides;
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    // The owner's routines, which no build carries, straight from the repository (as test/flutter_test_config.dart does).
    const repo = String.fromEnvironment('REPO');
    if (repo.isNotEmpty) Content.ownerFile = (path) => File('$repo/$path').readAsString();
    liftoffStreakDays = 177;
    final docs = await getApplicationDocumentsDirectory();
    // Fresh means deleting the app's data: only ever on a simulator, never on somebody's phone.
    if (Platform.isIOS && !docs.path.contains('/CoreSimulator/')) fail('These flows delete the Spotter data on the device: run them on a simulator.');
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final f = File('${docs.path}/spotter.sqlite$suffix');
      if (f.existsSync()) f.deleteSync();
    }
    await ErrorLog.instance.init();
    await ErrorLog.instance.clear();
    db = AppDatabase.open();
    await bootstrapDatabase(db!);
    await pumpApp();
  }

  /// (Re)builds the widget tree on the current database, like a cold start.
  Future<void> pumpApp() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db!), ...overrides],
      child: const SpotterApp(),
    ));
    await settle();
  }

  Future<void> dispose() async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 100));
    await db?.close();
  }

  /// The Finish confirmation sheet (a quick summary): confirms it when it is showing.
  Future<void> confirmFinish() async {
    final confirm = find.byKey(const ValueKey('finish-confirm'));
    for (var i = 0; i < 10 && confirm.evaluate().isEmpty; i++) {
      await settle(2);
    }
    if (confirm.evaluate().isNotEmpty) await tap(confirm);
  }

  /// After Finish: waits for the first after-workout screen (Congratulations).
  Future<void> waitForSummary({String? reason}) =>
      waitFor(find.text('WORKOUT COMPLETE'), timeout: const Duration(seconds: 45), reason: reason ?? 'summary', scroll: false);

  /// After Continue on Congratulations: gets through the Rank screen the way a person would (a tap skips the full-screen rank-up,
  /// a tap fast-forwards the sequence, then Continue). Returns once the Streak screen or Home is showing.
  Future<void> passRankScreens() async {
    final end = DateTime.now().add(const Duration(seconds: 40));
    while (DateTime.now().isBefore(end)) {
      await settle(3);
      if (find.byKey(const ValueKey('streak-celebration')).evaluate().isNotEmpty) return;
      if (find.byKey(const ValueKey('floating-tab-bar')).evaluate().isNotEmpty) return; // Home
      if (find.byKey(const ValueKey('credits-step')).evaluate().isNotEmpty) return; // what it paid
      if (find.byKey(const ValueKey('rank-up-continue')).evaluate().isNotEmpty) {
        await tester.tapAt(const Offset(200, 160)); // to its end, then on
      } else if (find.byKey(const ValueKey('rank-sequence')).evaluate().isNotEmpty) {
        if (find.byKey(const ValueKey('after-continue')).evaluate().isNotEmpty) {
          await tester.tap(find.byKey(const ValueKey('after-continue')));
        } else {
          await tester.tap(find.byKey(const ValueKey('rank-sequence')));
        }
      }
    }
  }

  /// The full-screen rank-up, when it is showing: a tap goes to its end, Continue leaves it.
  Future<void> passRankUp() async {
    final go = find.byKey(const ValueKey('rank-up-continue'));
    for (var i = 0; i < 6 && go.evaluate().isNotEmpty; i++) {
      await tester.tapAt(const Offset(200, 160));
      await tester.pump(const Duration(milliseconds: 400));
      await settle(2);
    }
  }

  /// The last after-workout screen (XP, level, credits), when there is one: Done.
  Future<void> passRewards() async {
    await settle(6);
    final page = find.byKey(const ValueKey('credits-step'));
    if (page.evaluate().isEmpty) return;
    await tap(find.descendant(of: page, matching: find.byKey(const ValueKey('after-continue'))));
  }

  /// Leaves the after-workout screens for Home the way a person would: Skip (top right) on the Congratulations screen.
  Future<void> leaveSummary() async {
    if (find.byKey(const ValueKey('after-skip')).evaluate().isNotEmpty) {
      await tap(find.byKey(const ValueKey('after-skip')));
    } else {
      await tap(find.text('Done'));
    }
  }

  /// Opens one page of Settings (`spotter`, `gym`, `reminders`, `data`…) from a screen with the gear.
  Future<void> openSettings(String page) async {
    await tap(find.byTooltip('Settings'));
    await tap(find.byKey(ValueKey('settings-$page')));
    await settle(8);
  }

  /// Pumps frames (with real async gaps for DB work) without waiting for repeating animations.
  Future<void> settle([int frames = 12]) async {
    for (var i = 0; i < frames; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// Pumps until [finder] matches or fails with a helpful message.
  Future<void> waitFor(Finder finder, {Duration timeout = const Duration(seconds: 20), String? reason, bool scroll = true}) async {
    final end = DateTime.now().add(timeout);
    var attempts = 0;
    while (DateTime.now().isBefore(end)) {
      if (finder.evaluate().isNotEmpty) return;
      await settle(2);
      // Lists build lazily: after a few tries, scroll down like a person would.
      if (scroll && ++attempts > 3 && attempts % 2 == 0) await _scrollDown();
    }
    final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data ?? (e.widget as Text).textSpan?.toPlainText()).whereType<String>().take(60).join(' | ');
    throw TestFailure('Timed out waiting for ${reason ?? finder}\nOn screen: $texts');
  }

  Future<void> _scrollDown() async {
    final scrollables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    if (scrollables.evaluate().isEmpty) return;
    final position = tester.state<ScrollableState>(scrollables.last).position;
    final before = position.pixels;
    await tester.drag(scrollables.last, const Offset(0, -320), warnIfMissed: false);
    await settle(2);
    // A drag that starts on a platform view (the embedded YouTube player) goes to the web view, not
    // the list: move the list like the remaining visible part of the page would.
    if ((position.pixels - before).abs() < 1 && position.pixels < position.maxScrollExtent) {
      position.jumpTo((position.pixels + 320).clamp(0, position.maxScrollExtent));
      await settle(2);
    }
  }

  Future<void> scrollToTop() async {
    final scrollables = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down);
    if (scrollables.evaluate().isEmpty) return;
    for (var i = 0; i < 6; i++) {
      await tester.drag(scrollables.last, const Offset(0, 900), warnIfMissed: false);
    }
    // Every vertical list on the page (an outer list can hold a shrink-wrapped inner one): the drag may have missed a platform view.
    for (final e in scrollables.evaluate()) {
      final position = (e as StatefulElement).state is ScrollableState ? ((e.state) as ScrollableState).position : null;
      if (position != null && position.pixels > 0) position.jumpTo(0);
    }
    await settle(2);
  }

  Future<void> tap(Finder finder, {String? reason}) async {
    await waitFor(finder, reason: reason);
    await tester.ensureVisible(finder.first);
    await settle(2);
    await tester.tap(finder.first, warnIfMissed: false);
    await settle();
  }

  /// Taps what a moving page is about to show (nothing to scroll to).
  Future<void> tapNow(Finder finder) async {
    await waitFor(finder, scroll: false);
    await settle(10);
    await tester.tap(finder.first, warnIfMissed: false);
    await settle();
  }

  Future<void> longPress(Finder finder) async {
    await waitFor(finder);
    await tester.ensureVisible(finder.first);
    await settle(2);
    await tester.longPress(finder.first, warnIfMissed: false);
    await settle();
  }

  /// Onboarding with a bodyweight (needed for ranks and assisted lifts), no Health.
  Future<void> onboard({String bodyweight = '80'}) async {
    Finder key(String k) => find.byKey(ValueKey(k));
    await tapNow(key('onboarding-start'));
    await tapNow(key('onboarding-weight'));
    await tester.enterText(find.byType(EditableText).last, bodyweight);
    await settle(3);
    await tapNow(find.text('OK'));
    await tapNow(key('onboarding-next'));
    await tapNow(key('onboarding-own-plan'));
    await tapNow(key('onboarding-next')); // Health and alerts: not now.
    await tapNow(key('onboarding-look'));
    await waitFor(find.byKey(const ValueKey('tab-train')), reason: 'home after onboarding');
    // Program routines install right after the first frame.
    for (var i = 0; i < 30; i++) {
      final routines = await tester.runAsync(() => db!.select(db!.routines).get());
      if ((routines ?? const []).length == 5) break;
      await settle(3);
    }
  }

  /// Taps a bottom tab, named by its (old) outlined icon; the tabs are custom-drawn now, so they are found by key.
  Future<void> goTab(IconData icon) {
    final key = switch (icon) {
      Icons.home_outlined => 'tab-home',
      Icons.fitness_center_outlined => 'tab-train',
      Icons.local_fire_department_outlined => 'tab-cardio',
      Icons.insights_outlined => 'tab-progress',
      Icons.person_outline_rounded => 'tab-profile',
      _ => throw ArgumentError('not a tab icon: $icon'),
    };
    return tap(find.byKey(ValueKey(key)));
  }

  /// The Train tab on its Routines segment (also when Train is already the current tab).
  Future<void> goTrain() async {
    if (find.byKey(const ValueKey('train-seg-routines')).evaluate().isEmpty) await tap(find.byKey(const ValueKey('tab-train')));
    final seg = find.byKey(const ValueKey('train-seg-routines'));
    if (seg.evaluate().isNotEmpty) await tap(seg);
  }

  /// The Library lives inside Train (a "Routines | Library" segment).
  Future<void> goLibrary() async {
    // Tap the tab only when we are elsewhere (tapping the current tab resets its stack).
    if (find.byKey(const ValueKey('train-seg-library')).evaluate().isEmpty) await tap(find.byKey(const ValueKey('tab-train')));
    await tap(find.byKey(const ValueKey('train-seg-library')));
  }

  /// Saves what's on screen as [name].png in `--dart-define=SHOTS_DIR=<host folder>` (simulator runs
  /// can write there), else in the app's Documents/screenshots.
  Future<void> shot(String name) async {
    await settle(4);
    final view = tester.binding.renderViews.first;
    final layer = view.debugLayer! as OffsetLayer;
    // The root layer already applies the device pixel ratio: capture its physical-pixel bounds as is.
    final physical = view.size * tester.view.devicePixelRatio;
    await tester.runAsync(() async {
      final image = await layer.toImage(Offset.zero & physical, pixelRatio: 1);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      // SHOTS_DIR: a host folder (the simulator can write to it); otherwise the app's Documents.
      const hostDir = String.fromEnvironment('SHOTS_DIR');
      final base = hostDir.isNotEmpty ? hostDir : '${(await getApplicationDocumentsDirectory()).path}/screenshots';
      final dir = Directory(base)..createSync(recursive: true);
      File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
    debugPrint('SHOT $name');
  }

  /// A screenshot of the whole simulator screen (status bar, Dynamic Island, home indicator included), not
  /// just Flutter's layer. Needs `--dart-define=SHOTS_DIR=<host folder>` and a host loop that answers
  /// `.req-<name>` files with `xcrun simctl io <id> screenshot` (tool/device_shots.sh); without them it falls
  /// back to [shot].
  Future<void> deviceShot(String name) async {
    const hostDir = String.fromEnvironment('SHOTS_DIR');
    if (hostDir.isEmpty) return shot(name);
    await settle(6);
    final req = File('$hostDir/.req-$name');
    await tester.runAsync(() async {
      Directory(hostDir).createSync(recursive: true);
      req.writeAsStringSync(name);
      final end = DateTime.now().add(const Duration(seconds: 25));
      while (req.existsSync() && DateTime.now().isBefore(end)) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
      }
    });
    debugPrint('DEVICE SHOT $name');
  }

  /// Fails the flow if anything was written to the in-app error log.
  Future<void> expectNoLoggedErrors() async {
    await ErrorLog.instance.flush();
    final entries = await ErrorLog.instance.entries();
    expect(entries.map((e) => e.format()).toList(), isEmpty, reason: 'error log must stay empty');
  }
}
