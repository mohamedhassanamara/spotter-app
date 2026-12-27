import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'harness.dart';
import 'logger_helpers.dart';
import 'streak_finish_flow_test.dart' show onlyWorkout;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> startUpperAndTick(AppHarness h, {int start = 0}) async {
    await h.goTrain();
    await h.scrollToTop();
    await h.waitFor(find.text('Start'));
    await h.tap(find.text('Start').at(start));
    await h.waitFor(find.text('Finish'), reason: 'workout opened');
    final sets = await activeSets(h);
    await checkSet(h, sets.values.first.first);
    await h.settle(3);
  }

  Future<void> tapFinish(AppHarness h) async {
    await h.scrollToTop();
    await h.tap(find.text('Finish'));
    await h.confirmFinish();
    await h.settle(6);
    if (find.text('Update routine?').evaluate().isNotEmpty) await h.tap(find.byKey(const ValueKey('keep-routine')));
  }

  testWidgets('After a workout: loader → Congratulations → Rank (overall first, then lifts, Continue only at the end) → Streak (flame) → Home; Skip everywhere',
      (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await tester.runAsync(() => onlyWorkout(h.db!, 1)); // trained yesterday: today's workout grows the streak
    await h.pumpApp();

    debugPrint('STEP Finish: straight to the results');
    await startUpperAndTick(h);
    await h.scrollToTop();
    await tester.tap(find.text('Finish'));
    await tester.pump(const Duration(milliseconds: 400));
    await h.confirmFinish();
    if (find.text('Update routine?').evaluate().isNotEmpty) {
      await tester.tap(find.byKey(const ValueKey('keep-routine')));
      await tester.pump(const Duration(milliseconds: 400));
    }

    debugPrint('STEP Congratulations: duration, effort, volume, PRs, XP');
    await h.waitForSummary(reason: 'Congratulations after the loader');
    for (final k in ['stat-duration', 'stat-effort', 'stat-volume', 'stat-prs']) {
      expect(find.byKey(ValueKey(k)), findsOneWidget, reason: k);
    }
    expect(find.byKey(const ValueKey('streak-celebration')), findsNothing);
    await h.shot('after-1-congratulations');

    debugPrint('STEP Continue → Rank: nothing auto-advances, Continue only after the animations');
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await tester.pump(const Duration(seconds: 1)); // the page transition
    await h.settle(4);
    if (find.byKey(const ValueKey('rank-up-continue')).evaluate().isNotEmpty) {
      await h.shot('after-2a-rank-up');
      await h.passRankUp();
    }
    if (find.byKey(const ValueKey('rank-sequence')).evaluate().isNotEmpty) {
      await h.shot('after-2b-rank');
      expect(find.byKey(const ValueKey('rank-sequence')).hitTestable(), findsOneWidget, reason: "Spotter's bubble covers only the top");
      await tester.tap(find.byKey(const ValueKey('rank-sequence'))); // fast-forward
      await h.settle(6);
      expect(find.byKey(const ValueKey('rank-sequence')), findsOneWidget, reason: 'a tap does not leave');
      await h.waitFor(find.byKey(const ValueKey('after-continue')), timeout: const Duration(seconds: 15), scroll: false);
      await tester.tap(find.byKey(const ValueKey('after-continue')));
    }

    debugPrint('STEP Streak: the flame, then Continue → Home');
    // Looked at the moment it opens: the show takes about two seconds, and a busy simulator can be slow to get round to it.
    for (var i = 0; i < 200 && find.byKey(const ValueKey('streak-celebration')).evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 40));
    }
    // On its own page: the Rank page is still sliding away with its button.
    final streakPage = find.ancestor(of: find.byKey(const ValueKey('streak-celebration')), matching: find.byType(Scaffold)).first;
    expect(find.descendant(of: streakPage, matching: find.byKey(const ValueKey('after-continue'))), findsNothing, reason: 'Continue waits for the flame');
    await h.settle(10);
    await h.shot('after-3-streak');
    await h.waitFor(find.byKey(const ValueKey('after-continue')), timeout: const Duration(seconds: 10), scroll: false, reason: 'Continue after the flame');
    expect(find.text('2-day streak'), findsOneWidget);
    await h.tap(find.byKey(const ValueKey('after-continue')));

    debugPrint('STEP What it paid: XP into the level, then Done → Home');
    await h.waitFor(find.byKey(const ValueKey('reward-xp')), scroll: false, reason: 'the XP on the last screen');
    await tester.pump(const Duration(seconds: 2));
    await h.settle(10);
    await h.shot('after-4-rewards');
    await h.passRewards();
    await h.waitFor(find.text('OVERALL RANK'), scroll: false, reason: 'Home after the last screen');

    debugPrint('STEP second workout the same day: no Streak screen; Skip on Congratulations goes straight Home');
    await startUpperAndTick(h, start: 1);
    await tapFinish(h);
    await h.waitForSummary();
    await h.tap(find.byKey(const ValueKey('after-skip')));
    await h.waitFor(find.text('OVERALL RANK'), scroll: false, reason: 'Skip went straight Home');

    debugPrint('STEP Skip from the Rank / Streak screen too');
    await tester.runAsync(() => onlyWorkout(h.db!, 1));
    await h.pumpApp();
    await startUpperAndTick(h, start: 2);
    await tapFinish(h);
    await h.waitForSummary();
    await h.tap(find.byKey(const ValueKey('after-continue')));
    await h.settle(10);
    if (find.byKey(const ValueKey('after-skip')).evaluate().isNotEmpty) {
      await h.tap(find.byKey(const ValueKey('after-skip')));
    } else {
      await h.passRankUp(); // no Skip until the full-screen rank-up is over
      await h.settle(6);
      if (find.byKey(const ValueKey('after-skip')).evaluate().isNotEmpty) await h.tap(find.byKey(const ValueKey('after-skip')));
    }
    await h.waitFor(find.text('OVERALL RANK'), scroll: false, reason: 'Skip from a later screen goes Home');

    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
