import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_providers.dart';
import 'package:spotter/core/theme/theme_registry.dart';
import 'package:spotter/features/ranks/presentation/anatomy_graph.dart';
import 'package:spotter/router.dart';
import 'package:spotter/features/cardio/domain/engine_rank.dart';
import 'package:spotter/features/cardio/presentation/engine_rank_up_screen.dart';
import 'package:spotter/features/debug/presentation/summary_preview.dart';
import 'package:spotter/features/store/data/daily_task_log.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/store/domain/daily_tasks.dart';
import 'package:spotter/features/workout/data/finish_service.dart';

import 'experience_support.dart';
import 'harness.dart';
import 'logger_helpers.dart';

/// The polish tour (docs/polish): one short recording per moment, at a person's pace. The same script runs on the commit before the
/// polish branch ("before") and on the branch ("after"), so the two can be compared frame by frame.
///   bash tool/experience_capture.sh SIM FOLDER &
///   flutter test integration_test/polish_tour_test.dart -d SIM --dart-define=SHOTS_DIR=FOLDER [--dart-define=PART=logger|home|art]
const _part = String.fromEnvironment('PART');
bool _runs(String p) => _part.isEmpty || _part.split(',').contains(p);

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Polish tour: the recordings of docs/polish', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1500);

    Future<void> clip(String name, Future<void> Function() body) async {
      await h.startRecording(name);
      await body();
      await h.wait(500);
      await h.stopRecording();
    }

    bool has(Finder f) => f.evaluate().isNotEmpty;
    Finder key(String k) => find.byKey(ValueKey(k));

    if (_runs('home')) {
      await clip('home-scroll', () async {
        for (var i = 0; i < 4; i++) {
          await h.swipe(-420, ms: 450);
          await h.wait(500);
        }
        await h.scrollToTop();
      });
      await clip('home-ladder', () async {
        await h.wait(400);
        await h.press(key('home-rank-ladder'), after: 1100);
        h.router.pop();
        await h.wait(900);
      });
      await clip('home-tabs', () async {
        await h.goTab(Icons.person_outline_rounded);
        await h.wait(700);
        await h.goTab(Icons.home_outlined);
        await h.wait(900);
      });
      await clip('home-start-resume', () async {
        final start = find.textContaining(RegExp(r'^Start '));
        for (var i = 0; i < 6 && !has(start.hitTestable()); i++) {
          await h.swipe(-260, ms: 300);
          await h.wait(250);
        }
        await h.press(start.first, after: 1500);
        await h.press(find.byTooltip('Minimize workout').evaluate().isEmpty ? find.bySemanticsLabel('Minimize workout') : find.byTooltip('Minimize workout'), after: 1200);
        final resume = find.textContaining(RegExp(r'^Resume '));
        for (var i = 0; i < 6 && !has(resume.hitTestable()); i++) {
          await h.swipe(200, ms: 250);
          await h.wait(200);
        }
        await h.press(find.textContaining(RegExp(r'^Resume ')).first, after: 1200);
      });
      if (_part == 'home') {
        await h.quitCapture();
        await h.dispose();
        return;
      }
      h.router.pop();
      await tester.runAsync(() async {
        final box = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
        final sessions = box.read(sessionRepositoryProvider);
        await sessions.discard((await sessions.activeSession())!.id);
      });
      await h.wait(600);
    }

    if (_runs('flames')) {
      h.router.push('/settings/animation-lab');
      await h.wait(1200);
      for (final f in ['A', 'B']) {
        for (var i = 0; i < 4 && !has(key('lab-$f').hitTestable()); i++) {
          await h.swipe(500, ms: 200);
          await h.wait(300);
        }
        await clip('flame-$f', () async {
          await h.press(key('lab-$f'), after: 2600);
          // Without h.press's scroll: the flame has to stay in the picture.
          await h.tester.tapAt(h.tester.getCenter(key('lab-tick')));
          await h.wait(3000);
        });
      }
      if (_part == 'flames') {
        await h.quitCapture();
        await h.dispose();
        return;
      }
    }

    // The moments a seeded workout does not reach by itself, each on its real screen.
    if (_runs('steps')) {
      final box = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      final d = demoSummary();
      box.read(lastSummaryProvider.notifier).set(SessionSummary(
            sessionId: 0, name: d.name, duration: d.duration, volume: d.volume, workingSets: d.workingSets, prs: d.prs, xpSession: d.xpSession, xpBonus: d.xpBonus,
            levelBefore: d.levelBefore, levelAfter: d.levelAfter, rankChanges: d.rankChanges, overrideSets: 0, flags: const [], achievements: d.achievements,
            questsCompleted: d.questsCompleted, healthSaved: true, disciplinePct: d.disciplinePct, streakBefore: 29, streakAfter: 30,
            credits: const [PaidCredit(reason: CreditReason.workout, amount: 20, note: 'Workout'), PaidCredit(reason: CreditReason.pr, amount: 15, note: 'Record')],
          ));
      await clip('art-streak', () async {
        h.router.go(Routes.streak);
        await h.wait(6500);
      });
      h.router.go(Routes.home);
      await h.wait(700);
      await clip('art-credits', () async {
        h.router.go(Routes.creditsEarned);
        await h.wait(2800);
      });
      h.router.go(Routes.home);
      await h.wait(700);
      box.read(pendingEngineRankUpProvider.notifier).set((engineRankFromPercentile(58), engineRankFromPercentile(62)));
      await clip('art-engine-rank-up', () async {
        h.router.go(Routes.cardioRankUp);
        await h.wait(5000);
      });
      h.router.go(Routes.home);
      await tester.runAsync(() => DailyTaskLog(h.db!).markDone(DateTime.now(), DailyTaskKind.values));
      await h.wait(900);
      await h.scrollToTop();
      final claim = find.text('CLAIM');
      final daily = find.descendant(of: key('daily-tasks'), matching: claim);
      for (var i = 0; i < 8 && !has(daily.hitTestable()); i++) {
        await h.swipe(-240, ms: 300);
        await h.wait(250);
      }
      await clip('art-claim', () async {
        await h.press(daily.first, after: 2600);
        await tester.tapAt(const Offset(200, 90));
        await h.wait(1200);
      });
      if (_part == 'steps') {
        await h.quitCapture();
        await h.dispose();
        return;
      }
    }

    // The screens finished after the checkpoint.
    if (_runs('screens')) {
      await clip('screen-progress', () async {
        await h.press(key('tab-progress'), after: 1400);
        for (final label in ['Ranks', 'Lifts', 'Body']) {
          final f = find.text(label).hitTestable();
          if (has(f)) await h.press(f.first, after: 900);
        }
        for (final m in BodyGraphMode.values.reversed) {
          if (has(key('mode-${m.name}').hitTestable())) await h.press(key('mode-${m.name}'), after: 900);
        }
      });
      await clip('screen-library', () async {
        await h.press(key('tab-train'), after: 800);
        await h.press(key('train-seg-library'), after: 1000);
        await h.swipe(-900, ms: 200);
        await h.wait(700);
        await h.swipe(900, ms: 200);
        await h.wait(700);
        final chip = key('filter-in-routines').hitTestable();
        if (has(chip)) {
          await h.press(chip, after: 900);
          await h.press(key('filter-in-routines'), after: 900);
        }
        await h.press(key('train-seg-routines'), after: 700);
      });
      await clip('screen-cardio-profile', () async {
        await h.press(key('tab-cardio'), after: 1300);
        await h.press(key('tab-profile'), after: 1300);
        await h.press(key('tab-cardio'), after: 900);
        await h.press(key('tab-profile'), after: 900);
      });
      await clip('screen-store', () async {
        h.router.push(Routes.store);
        await h.wait(1500);
        for (var i = 0; i < 3; i++) {
          await h.swipe(-500, ms: 300);
          await h.wait(500);
        }
        h.router.pop();
        await h.wait(700);
      });
      h.router.go(Routes.home);
      await h.wait(800);
      final box = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      await clip('screen-theme', () async {
        final ids = [for (final t in ThemeRegistry.all) t.id];
        for (final id in [ids[1], ids[0]]) {
          await tester.runAsync(() => box.read(storeActionsProvider).equipTheme(id));
          await h.wait(1300);
        }
      });
      if (_part == 'screens') {
        await h.quitCapture();
        await h.dispose();
        return;
      }
    }

    await h.goTrain();
    await h.scrollToTop();
    await h.wait(500);
    await h.press(find.text('Start').at(0), after: 300);
    await h.waitFor(key('workout-clock'), scroll: false);
    await h.wait(1600);
    final sets = await activeSets(h);
    final first = sets.values.first;
    Finder check(int id) => find.descendant(of: key('set-$id'), matching: find.byTooltip('Complete set'));

    if (_runs('logger')) {
      await clip('logger-complete-sets', () async {
        await h.press(check(first[0].id), after: 1700);
        if (first.length > 1) await h.press(check(first[1].id), after: 1700);
      });
      await clip('logger-uncheck', () async {
        await h.press(find.descendant(of: key('set-${first[0].id}'), matching: find.byTooltip('Mark not done')), after: 1000);
        await h.press(check(first[0].id), after: 1400);
      });
      final open = sets.values.skip(1).first;
      await clip('logger-keypad', () async {
        await h.press(key('cell-kg-${open[0].id}'), after: 700);
        await h.press(key('key-plus-inc'), hold: 70, after: 260);
        await h.press(key('key-next'), hold: 70, after: 600);
        await h.press(key('key-1'), hold: 70, after: 200);
        await h.press(key('key-0'), hold: 70, after: 300);
        await h.press(key('key-next'), hold: 70, after: 700);
        await h.press(key('key-hide'), hold: 70, after: 700);
      });
      await clip('logger-add-delete-undo', () async {
        final add = find.text('ADD SET');
        await h.press(add.first, after: 1100);
        final all = (await activeSets(h)).values.expand((s) => s).toList();
        final added = all.firstWhere((s) => !sets.values.expand((x) => x).any((o) => o.id == s.id), orElse: () => all.last);
        await tester.timedDrag(key('swipe-row-${added.id}'), const Offset(-330, 0), const Duration(milliseconds: 280), warnIfMissed: false);
        await h.wait(1100);
        if (has(find.text('Undo'))) await h.press(find.text('Undo'), after: 1100);
      });
      await clip('logger-missed-drop', () async {
        final s = open[0];
        await h.press(key('cell-reps-${s.id}'), after: 500);
        await h.press(key('key-2'), hold: 70, after: 250);
        await h.press(check(s.id), after: 900);
        // Heavier than suggested and short of the range: the reason sheet comes first.
        final reason = find.descendant(of: find.byType(BottomSheet), matching: find.byType(ListTile));
        if (has(reason)) await h.press(reason.first, after: 900);
        await h.wait(1500);
      });
      await clip('logger-collapse', () async {
        await h.press(find.byTooltip('Collapse').first, after: 800);
        await h.press(find.byTooltip('Expand').first, after: 200);
        // A tap in the middle of the animation.
        await h.press(find.byTooltip('Collapse').first, after: 90);
        await h.press(find.byTooltip('Expand').first, after: 900);
        if (has(find.text('Hide warm-ups'))) {
          await h.press(find.text('Hide warm-ups').first, after: 800);
          await h.press(find.text('Show warm-ups').first, after: 800);
        }
      });
      await clip('logger-switch-exercise', () async {
        final nav = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('exercise-nav-'));
        for (final i in [2, 1, 0]) {
          if (nav.evaluate().length > i) await h.press(nav.at(i), after: 900);
        }
      });
      await clip('logger-minimize', () async {
        await h.press(find.byTooltip('Minimize workout').evaluate().isEmpty ? find.bySemanticsLabel('Minimize workout') : find.byTooltip('Minimize workout'), after: 1100);
        h.router.push(Routes.workout);
        await h.wait(1100);
      });
    }

    if (_runs('art')) {
      // The logger part may already have ticked some of them.
      final chest = (await activeSets(h))['Chest Press']?.where((s) => !s.completed).firstOrNull;
      if (chest != null) {
        await openCell(h, chest, 'reps');
        await typeOnKeypad(h, '10');
        await h.tap(key('key-hide'));
        await h.wait(400);
        await checkSet(h, chest);
      } else {
        final left = check(first[0].id);
        if (has(left)) await h.press(left);
      }
      await h.wait(800);
      await h.scrollToTop();
      await clip('art-after-workout', () async {
        await h.press(find.text('Finish'), after: 700);
        await h.press(key('finish-confirm'), after: 500);
        if (has(key('keep-routine'))) await h.press(key('keep-routine'));
        await h.waitForSummary();
        await h.wait(2600);
        final end = DateTime.now().add(const Duration(seconds: 70));
        while (DateTime.now().isBefore(end) && !has(key('floating-tab-bar'))) {
          final cont = key('after-continue');
          if (has(key('rank-up-continue'))) {
            await h.wait(4000);
            await h.passRankUp();
          } else if (has(cont)) {
            await h.wait(1500);
            if (has(cont)) await h.press(cont, after: 400);
          } else {
            await h.wait(300);
          }
        }
        await h.wait(1200);
      });
      await clip('art-claims', () async {
        await h.scrollToTop();
        final claim = find.text('CLAIM');
        for (var i = 0; i < 5 && !has(claim); i++) {
          await h.swipe(-320, ms: 350);
          await h.wait(300);
        }
        if (has(claim)) await h.press(claim.first, after: 3000);
      });
      h.router.go(Routes.home);
      await h.wait(900);
      final box = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      await tester.runAsync(() => CreditsRepository(h.db!).debugAdjustTo(2400, DateTime.now()));
      box.read(creditsBalanceProvider);
      for (final (name, route, ms) in [
        ('art-rank-up', '/settings/debug/rank-up-preview', 4200),
        ('art-level-up-pr-achievement', '/settings/debug/summary-preview', 6000),
        ('art-engine-rank-up', Routes.cardioRankUp, 4500),
        ('art-engine-orb', Routes.engineGallery, 3000),
        ('art-mascot', Routes.mascotLab, 4000),
      ]) {
        await clip(name, () async {
          h.router.go(route);
          await h.wait(ms);
        });
        h.router.go(Routes.home);
        await h.wait(900);
      }
      h.router.push(Routes.store);
      await h.wait(1500);
      final item = key('store-item-cos:shaker');
      await h.scrollToTop();
      await h.tap(key('store-tab-gear'));
      await h.waitFor(item);
      await tester.ensureVisible(item);
      await h.wait(400);
      await clip('art-purchase', () async {
        await h.press(item, after: 900);
        await h.press(key('purchase-confirm'), after: 3200);
      });
    }

    await h.quitCapture();
    await h.dispose();
  });
}
