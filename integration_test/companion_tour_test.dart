import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/companion/application/companion_controller.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/router.dart';

import 'experience_support.dart';
import 'harness.dart';
import 'logger_helpers.dart';

/// Spotter tour (docs/companion): every character in every state (lab), the state transitions as recordings, Home, Settings →
/// Spotter, the logger with its bubble, the after-workout screens; logs the voice the device picks.
///   bash tool/experience_capture.sh SIM docs/companion &
///   flutter test integration_test/companion_tour_test.dart -d SIM --dart-define=SHOTS_DIR=$PWD/docs/companion
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('Spotter tour: states, transitions, Home, Settings, logger, after-workout', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    await seedExperience(h);
    await h.wait(1500);
    ProviderContainer c() => ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));

    // The voice this device would use.
    final voice = c().read(voiceServiceProvider);
    final best = await tester.runAsync(voice.bestVoiceId);
    final voices = await tester.runAsync(voice.voices) ?? const [];
    final headphones = await tester.runAsync(voice.headphonesConnected);
    final report = StringBuffer('best=$best\nheadphones=$headphones\n');
    for (final v in voices) {
      report.writeln('${v.id}\t${v.name}\t${v.language}\tq${v.quality}');
    }
    debugPrint('VOICES\n$report');
    if (experienceDir.isNotEmpty) await tester.runAsync(() async => File('$experienceDir/voices.txt').writeAsStringSync(report.toString()));

    // ---- Home: the greeting ----
    await h.scrollToTop();
    await h.wait(2500);
    await h.snap('01-home-greeting');

    // ---- The lab: each character, every state, and the transitions ----
    h.router.push(Routes.mascotLab);
    await h.waitFor(find.byKey(const ValueKey('mascot-lab')), scroll: false);
    for (final concept in MascotConcept.values) {
      await h.press(find.byKey(ValueKey('concept-${concept.name}')), after: 600);
      await h.startRecording('transitions-${concept.name}');
      for (final s in MascotState.values) {
        await h.press(find.byKey(ValueKey('state-${s.name}')), hold: 60, after: 1500);
      }
      await h.press(find.byKey(const ValueKey('lab-talk')), after: 2200);
      await h.press(find.byKey(const ValueKey('lab-talk')), after: 300);
      await h.press(find.byKey(const ValueKey('state-idle')), hold: 60, after: 900);
      await h.stopRecording();
      await h.press(find.byKey(const ValueKey('state-hyped')), after: 900);
      await h.snap('10-${concept.name}-stage');
      await h.swipe(-430, ms: 400);
      await h.wait(700);
      await h.snap('11-${concept.name}-states');
      await h.swipe(-500, ms: 400);
      await h.wait(700);
      await h.snap('12-${concept.name}-small');
      await h.swipe(1400, ms: 400);
      await h.wait(500);
    }
    // Reduce Motion: static poses with fades.
    h.router.pop();
    await h.wait(600);

    // ---- Settings → Spotter ----
    h.router.push(Routes.settings);
    await h.wait(700);
    await h.waitFor(find.byKey(const ValueKey('spotter-enabled')));
    await tester.ensureVisible(find.byKey(const ValueKey('spotter-enabled')));
    await h.wait(300);
    await h.swipe(-120);
    await h.wait(900);
    await h.snap('20-settings-spotter');
    await h.press(find.byKey(const ValueKey('spotter-character-robot')), after: 800);
    await h.snap('21-settings-robot');
    await h.press(find.byKey(const ValueKey('spotter-voice-choice')), after: 1200);
    await h.snap('22-voice-sheet');
    Navigator.of(tester.element(find.byKey(const ValueKey('voice-auto')))).pop();
    await h.wait(600);
    await h.press(find.byKey(const ValueKey('spotter-character-coach')), after: 600);
    await h.press(find.byKey(const ValueKey('spotter-frequency-chatty')), after: 400);
    h.router.go(Routes.home);
    await h.wait(1500);
    await h.snap('23-home-coach');

    // ---- The logger: greeting, first set, set ticks, rest lines ----
    await h.goTrain();
    await h.startRecording('logger');
    await h.wait(400);
    await h.press(find.text('Start').at(0), after: 300);
    await h.waitFor(find.byKey(const ValueKey('workout-clock')), scroll: false);
    await h.wait(900);
    await h.snap('30-logger-greeting');
    final sets = await activeSets(h);
    final first = sets.values.first;
    Finder check(int id) => find.descendant(of: find.byKey(ValueKey('set-$id')), matching: find.byTooltip('Complete set'));
    // Set 1: two more reps than planned (beats last time).
    await h.press(find.byKey(ValueKey('cell-reps-${first[0].id}')), after: 600);
    await h.snap('31-logger-keypad');
    for (final d in ['1', '2']) {
      await h.press(find.byKey(ValueKey('key-$d')), hold: 70, after: 220);
    }
    await h.press(find.byKey(const ValueKey('key-hide')), after: 500);
    await h.press(check(first[0].id), after: 1500);
    await h.snap('32-logger-set-line');
    await h.wait(3500);
    await h.snap('33-logger-resting');
    // Set 2: short of the range (missed minimum → suggested drop).
    if (first.length > 1) {
      await h.press(find.byKey(ValueKey('cell-reps-${first[1].id}')), after: 500);
      await h.press(find.byKey(const ValueKey('key-3')), hold: 70, after: 300);
      await h.press(find.byKey(const ValueKey('key-hide')), after: 500);
      await h.press(check(first[1].id), after: 1500);
      await h.snap('34-logger-missed');
      await h.wait(3000);
    }
    await h.stopRecording();

    // ---- Finish: the summary in Spotter's voice, rank and streak screens ----
    await h.press(find.text('Finish'), after: 300);
    await h.waitFor(find.byKey(const ValueKey('finish-confirm')), scroll: false);
    await h.press(find.byKey(const ValueKey('finish-confirm')), after: 600);
    if (find.byKey(const ValueKey('keep-routine')).evaluate().isNotEmpty) await h.press(find.byKey(const ValueKey('keep-routine')));
    await h.waitForSummary();
    await h.wait(2600);
    await h.snap('40-summary');
    await h.press(find.byKey(const ValueKey('after-continue')), after: 800);
    final end = DateTime.now().add(const Duration(seconds: 50));
    var rankShot = false, upShot = false, streakShot = false;
    while (DateTime.now().isBefore(end)) {
      await h.wait(300);
      if (find.byKey(const ValueKey('floating-tab-bar')).evaluate().isNotEmpty) break;
      if (find.text('RANK UP').evaluate().isNotEmpty && !upShot) {
        await h.wait(1500);
        await h.snap('41-rank-up');
        upShot = true;
        continue;
      }
      final cont = find.byKey(const ValueKey('after-continue'));
      if (cont.evaluate().isEmpty) continue;
      if (find.byKey(const ValueKey('streak-celebration')).evaluate().isNotEmpty) {
        await h.wait(800);
        if (!streakShot) await h.snap('43-streak');
        streakShot = true;
      } else {
        await h.wait(600);
        if (!rankShot) await h.snap('42-rank-sequence');
        rankShot = true;
      }
      await h.press(cont, after: 800);
    }
    await h.wait(1500);
    await h.snap('44-home-after');

    await h.quitCapture();
    await h.dispose();
  });
}
