import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';
import 'logger_helpers.dart';

/// The experience tour (docs/experience): walks the key flows at a person's pace and asks the host for screenshots and screen
/// recordings. The same script runs on the original branch ("before") and on the experience branch ("after").
///   tool/experience_capture.sh SIM FOLDER &
///   flutter test integration_test/experience_tour_test.dart -d SIM --dart-define=SHOTS_DIR=FOLDER
/// Recordings: switching-tabs, exercise-page, logging-a-set, finishing-a-workout, rank-up.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Every frame is drawn, as on a phone in someone's hand: the recordings show the real animations.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Experience tour: screenshots and recordings of the key flows', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();

    // Empty states, before there is any data.
    await h.wait(800);
    await h.snap('e1-home-empty');
    await h.press(find.byKey(const ValueKey('tab-progress')));
    await h.wait(600);
    await h.snap('e2-progress-empty');
    await h.press(find.descendant(of: find.byType(TabBar), matching: find.text('History')));
    await h.wait(600);
    await h.snap('e3-history-empty');
    await h.press(find.byKey(const ValueKey('tab-cardio')));
    await h.wait(600);
    await h.snap('e4-cardio-empty');

    await seedExperience(h);
    await h.wait(1200);

    // ---- Tabs ----
    await h.snap('01-home');
    await h.swipe(-600);
    await h.wait(700);
    await h.snap('01b-home-scrolled');
    await h.scrollToTop();
    await h.startRecording('switching-tabs');
    await h.wait(600);
    for (final tab in ['tab-train', 'tab-cardio', 'tab-progress', 'tab-profile', 'tab-home']) {
      await h.press(find.byKey(ValueKey(tab)), after: 1000);
    }
    await h.stopRecording();
    for (final (tab, name) in [('tab-train', '02-train'), ('tab-cardio', '04-cardio'), ('tab-progress', '05-progress-body'), ('tab-profile', '09-profile')]) {
      await h.press(find.byKey(ValueKey(tab)), after: 900);
      await h.snap(name);
      if (tab == 'tab-progress') {
        await h.press(find.byKey(const ValueKey('mode-volume')), after: 900);
        await h.snap('05b-progress-volume');
        await h.press(find.byKey(const ValueKey('mode-ranks')), after: 600);
        for (final (i, label) in ['Ranks', 'Lifts', 'History'].indexed) {
          await h.press(find.descendant(of: find.byType(TabBar), matching: find.text(label)), after: 900);
          await h.snap('0${6 + i}-progress-${label.toLowerCase()}');
        }
      }
    }
    h.router.push(Routes.settings);
    await h.wait(1000);
    await h.snap('10-settings');
    h.router.pop();
    await h.wait(700);

    // ---- Exercise page ----
    await h.goLibrary();
    await h.wait(600);
    await h.snap('03-library');
    await tester.enterText(find.byType(TextField).first, 'machine chest press');
    await h.wait(900);
    FocusManager.instance.primaryFocus?.unfocus();
    await h.wait(500);
    await h.startRecording('exercise-page');
    await h.wait(500);
    await h.press(find.text('Machine Chest Press').first, after: 1600);
    await h.snap('11-exercise-about');
    await h.swipe(-320);
    await h.wait(700);
    for (final key in ['tab-rank', 'tab-stats', 'tab-history']) {
      await h.press(find.byKey(ValueKey(key)), after: 1300);
      await h.snap('12-exercise-$key');
    }
    h.router.pop();
    await h.wait(1000);
    await h.stopRecording();
    await tester.enterText(find.byType(TextField).first, '');
    await h.wait(400);
    FocusManager.instance.primaryFocus?.unfocus();

    // ---- Logging a set ----
    await h.goTrain();
    await h.scrollToTop();
    await h.wait(500);
    await h.startRecording('logging-a-set');
    await h.wait(500);
    await h.press(find.text('Start').at(0), after: 300);
    await h.waitFor(find.byKey(const ValueKey('workout-clock')), scroll: false);
    await h.wait(1400);
    await h.snap('20-logger');
    final sets = await activeSets(h);
    final first = sets.values.first;
    await h.press(find.byKey(ValueKey('cell-reps-${first[0].id}')), after: 700);
    await h.snap('21-logger-keypad');
    for (final d in ['1', '0']) {
      await h.press(find.byKey(ValueKey('key-$d')), hold: 70, after: 260);
    }
    await h.press(find.byKey(const ValueKey('key-hide')), after: 600);
    Finder check(int id) => find.descendant(of: find.byKey(ValueKey('set-$id')), matching: find.byTooltip('Complete set'));
    await h.press(check(first[0].id), after: 1800);
    await h.snap('22-logger-set-done');
    await h.press(find.byKey(const ValueKey('workout-clock')), after: 1300);
    await h.snap('23-rest-sheet');
    await h.press(find.text('Skip'), after: 900);
    if (first.length > 1) await h.press(check(first[1].id), after: 1800);
    await h.swipe(-420, ms: 500);
    await h.wait(900);
    await h.swipe(420, ms: 500);
    await h.wait(700);
    await h.stopRecording();

    // A Chest Press set above last time, so ranks move at Finish.
    final chest = sets['Chest Press'];
    if (chest != null && chest.first.id != first[0].id) {
      await openCell(h, chest[0], 'reps');
      await typeOnKeypad(h, '10');
      await h.tap(find.byKey(const ValueKey('key-hide')));
      await checkSet(h, chest[0]);
      await h.wait(600);
    }

    // ---- Finishing a workout ----
    await h.scrollToTop();
    await h.wait(600);
    await h.startRecording('finishing-a-workout');
    await h.wait(400);
    await h.press(find.text('Finish'), after: 300);
    await h.waitFor(find.byKey(const ValueKey('finish-confirm')), scroll: false);
    await h.wait(1100);
    await h.snap('30-finish-sheet');
    await h.press(find.byKey(const ValueKey('finish-confirm')), after: 600);
    if (find.byKey(const ValueKey('keep-routine')).evaluate().isNotEmpty) await h.press(find.byKey(const ValueKey('keep-routine')));
    await h.wait(700);
    await h.snap('31-calculating');
    await h.waitForSummary();
    await h.wait(3200);
    await h.snap('32-summary');
    await h.press(find.byKey(const ValueKey('after-continue')), after: 800);

    Future<bool> has(Key k) async => find.byKey(k).evaluate().isNotEmpty;
    // Rank: the full-screen rank-up plays by itself when the overall rank moved, then the sequence; Continue shows when it is over.
    final end = DateTime.now().add(const Duration(seconds: 50));
    var rankShot = false, streakShot = false;
    while (DateTime.now().isBefore(end)) {
      await h.wait(300);
      if (await has(const ValueKey('floating-tab-bar'))) break;
      if (find.byKey(const ValueKey('rank-up-continue')).evaluate().isNotEmpty) {
        await h.wait(1700);
        await h.snap('33-rank-up-overall');
        await h.passRankUp();
        continue;
      }
      final cont = find.byKey(const ValueKey('after-continue'));
      if (cont.evaluate().isEmpty) continue;
      if (await has(const ValueKey('rank-sequence'))) {
        await h.wait(700);
        if (!rankShot) await h.snap('34-rank-sequence');
        rankShot = true;
        await h.press(cont, after: 800);
      } else if (await has(const ValueKey('streak-celebration'))) {
        await h.wait(900);
        if (!streakShot) await h.snap('35-streak');
        streakShot = true;
        await h.press(cont, after: 800);
      } else if (await has(const ValueKey('credits-step'))) {
        await h.press(cont, after: 800);
      }
    }
    await h.waitFor(find.byKey(const ValueKey('floating-tab-bar')), scroll: false, reason: 'Home after the after-workout screens');
    await h.wait(1500);
    await h.snap('36-home-after-workout');
    await h.stopRecording();

    // ---- The rank-up moment ----
    await h.startRecording('rank-up');
    await h.wait(300);
    h.router.go('/settings/debug/rank-up-preview');
    await h.wait(2300);
    await h.snap('40-rank-up');
    await h.wait(900);
    await h.stopRecording();
    h.router.go(Routes.home);
    await h.wait(800);

    await h.quitCapture();
    await h.dispose();
  });
}
