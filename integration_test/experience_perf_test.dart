import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:spotter/app_providers.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/cardio/domain/engine_rank.dart';
import 'package:spotter/features/cardio/presentation/engine_rank_up_screen.dart';
import 'package:spotter/features/debug/presentation/summary_preview.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/domain/credit_rules.dart';
import 'package:spotter/features/workout/data/finish_service.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';
import 'logger_helpers.dart';

/// Frame timings of the three heaviest screens (Home, the workout logger, Progress → Body), while scrolling and interacting.
/// The same script runs before and after the experience work; the numbers go to `<SHOTS_DIR>/perf.json` and to the log.
///   flutter test integration_test/experience_perf_test.dart -d SIM --dart-define=SHOTS_DIR=FOLDER
/// On a simulator this is a debug build: the absolute numbers are several times slower than a release build on a phone.
/// What it shows is the difference between two runs of the same script.
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Frame timings: Home, logger, Progress body', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1500);

    final results = <String, Map<String, Object>>{};

    Future<void> measure(String name, Future<void> Function() body) async {
      final frames = <FrameTiming>[];
      void collect(List<FrameTiming> t) => frames.addAll(t);
      SchedulerBinding.instance.addTimingsCallback(collect);
      await body();
      await h.wait(1200); // timings are reported in batches, up to a second late
      SchedulerBinding.instance.removeTimingsCallback(collect);
      double ms(Duration d) => d.inMicroseconds / 1000;
      Map<String, Object> stats(List<double> v) {
        v.sort();
        double pct(double p) => v.isEmpty ? 0 : v[((v.length - 1) * p).round()];
        final avg = v.isEmpty ? 0.0 : v.reduce((a, b) => a + b) / v.length;
        String f(double x) => x.toStringAsFixed(2);
        return {'avg': f(avg), 'p50': f(pct(0.5)), 'p90': f(pct(0.9)), 'p99': f(pct(0.99)), 'max': f(v.isEmpty ? 0 : v.last)};
      }

      final total = [for (final f in frames) ms(f.buildDuration) + ms(f.rasterDuration)];
      results[name] = {
        'frames': frames.length,
        'build_ms': stats([for (final f in frames) ms(f.buildDuration)]),
        'raster_ms': stats([for (final f in frames) ms(f.rasterDuration)]),
        'over_8_3ms_pct': (total.where((t) => t > 8.34).length * 100 / (total.isEmpty ? 1 : total.length)).toStringAsFixed(1),
        'over_16_7ms_pct': (total.where((t) => t > 16.67).length * 100 / (total.isEmpty ? 1 : total.length)).toStringAsFixed(1),
      };
      debugPrint('PERF $name ${jsonEncode(results[name])}');
    }

    Future<void> scrollRounds(int rounds) async {
      for (var i = 0; i < rounds; i++) {
        await h.swipe(-520, ms: 300);
        await h.wait(650);
      }
      for (var i = 0; i < rounds; i++) {
        await h.swipe(520, ms: 300);
        await h.wait(650);
      }
    }

    // Home: the rank hero, readiness, recovery, quests and the streak card.
    await h.scrollToTop();
    await measure('home_scroll', () => scrollRounds(3));

    // Tab switches (every tab's first frame included).
    await measure('tab_switches', () async {
      for (final tab in ['tab-train', 'tab-cardio', 'tab-progress', 'tab-profile', 'tab-home', 'tab-progress', 'tab-home']) {
        await h.press(find.byKey(ValueKey(tab)), after: 700);
      }
    });

    // Progress → Body: the anatomy map, its mode switch and the region cards.
    await h.press(find.byKey(const ValueKey('tab-progress')), after: 900);
    await measure('progress_body', () async {
      await scrollRounds(2);
      for (final m in ['mode-volume', 'mode-recovery', 'mode-ranks']) {
        await h.press(find.byKey(ValueKey(m)), after: 800);
      }
      await scrollRounds(1);
    });

    // The logger: a whole routine, scrolling under the pinned headers, the keypad, a set ticked.
    await h.goTrain();
    await h.scrollToTop();
    await h.press(find.text('Start').at(0), after: 300);
    await h.waitFor(find.byKey(const ValueKey('workout-clock')), scroll: false);
    await h.wait(1500);
    final first = (await activeSets(h)).values.first;
    await measure('logger', () async {
      await scrollRounds(3);
      await h.press(find.byKey(ValueKey('cell-reps-${first[0].id}')), after: 600);
      for (final d in ['1', '0']) {
        await h.press(find.byKey(ValueKey('key-$d')), hold: 60, after: 200);
      }
      await h.press(find.byKey(const ValueKey('key-hide')), after: 500);
      await h.press(find.descendant(of: find.byKey(ValueKey('set-${first[0].id}')), matching: find.byTooltip('Complete set')), after: 1500);
      await scrollRounds(2);
    });

    // The celebrations, each from its first frame (shaders compile and warm up inside the measurement, as for a user).
    final box = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    final d = demoSummary();
    box.read(lastSummaryProvider.notifier).set(SessionSummary(
          sessionId: 0, name: d.name, duration: d.duration, volume: d.volume, workingSets: d.workingSets, prs: d.prs, xpSession: d.xpSession, xpBonus: d.xpBonus,
          levelBefore: d.levelBefore, levelAfter: d.levelAfter, rankChanges: d.rankChanges, overrideSets: 0, flags: const [], achievements: d.achievements,
          questsCompleted: d.questsCompleted, healthSaved: true, disciplinePct: d.disciplinePct, streakBefore: 29, streakAfter: 30,
          credits: const [PaidCredit(reason: CreditReason.workout, amount: 20, note: 'Workout')],
        ));
    h.router.go(Routes.home);
    await h.wait(900);
    await measure('streak', () async {
      h.router.go(Routes.streak);
      await h.wait(5000);
    });
    h.router.go(Routes.home);
    await h.wait(700);
    await measure('rank_sequence', () async {
      h.router.go(Routes.rankSequence);
      await h.wait(6000);
    });
    h.router.go(Routes.home);
    await h.wait(700);
    box.read(pendingEngineRankUpProvider.notifier).set((engineRankFromPercentile(58), engineRankFromPercentile(62)));
    await measure('engine_rank_up', () async {
      h.router.go(Routes.cardioRankUp);
      await h.wait(4500);
    });
    h.router.go(Routes.home);
    await h.wait(700);

    binding.reportData = results;
    if (experienceDir.isNotEmpty) {
      await tester.runAsync(() async {
        Directory(experienceDir).createSync(recursive: true);
        File('$experienceDir/perf.json').writeAsStringSync(const JsonEncoder.withIndent('  ').convert(results));
      });
    }
    await h.dispose();
  });
}
