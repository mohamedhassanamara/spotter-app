import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/data/cardio_live.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/router.dart';

import '../shots/app_driver.dart';

/// The running session, upright and on its side.
void main() {
  final start = DateTime(2026, 12, 9, 17, 41);
  final intervals = PlannedSession(week: 0, dayOffset: 0, weekday: 1, type: SessionType.intervals, modality: CardioModality.treadmill, why: '', title: 'Strong intervals', blocks: const [
    StepBlock([SessionStep(StepKind.warmup, 600, 1, 'warm up')]),
    StepBlock([SessionStep(StepKind.work, 240, 4, 'hard'), SessionStep(StepKind.recovery, 180, 1, 'easy')], reps: 4),
    StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'cool down')]),
  ]);

  Finder key(String k) => find.byKey(ValueKey(k));

  Future<(AppDriver, ProviderContainer, List<Object?>)> open(WidgetTester tester, String phone, double text) async {
    var now = start;
    final turns = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') turns.add((call.arguments as List).first);
      return null;
    });
    final d = await AppDriver.open(tester, 'live-$phone-$text', phone: phone, text: text, at: start, clock: () => now);
    final c = ProviderScope.containerOf(rootNavigatorKey.currentContext!);
    await tester.runAsync(() => c.read(cardioRunnerProvider).start(intervals));
    now = start.add(const Duration(minutes: 11, seconds: 20));
    await d.go(Routes.cardio);
    await d.push(Routes.cardioLive);
    return (d, c, turns);
  }

  void side(WidgetTester tester, bool landscape) {
    final v = tester.view, s = v.physicalSize;
    if ((s.width > s.height) == landscape) return;
    v.physicalSize = Size(s.height, s.width);
    final notch = landscape ? v.padding.top : v.padding.left, home = v.padding.bottom;
    v
      ..padding = landscape ? FakeViewPadding(left: notch, right: notch, bottom: home) : FakeViewPadding(top: notch, bottom: home)
      ..viewPadding = landscape ? FakeViewPadding(left: notch, right: notch, bottom: home) : FakeViewPadding(top: notch, bottom: home);
  }

  for (final (phone, text) in const [('17pro', 1.0), ('mini', 1.3), ('se', 1.0), ('se', 2.0), ('max', 1.0)]) {
    testWidgets('one tap turns the session on its side and back ($phone, text $text)', (tester) async {
      final (d, c, turns) = await open(tester, phone, text);
      final id = c.read(cardioLiveProvider).value!.run.id;
      await d.shot('portrait-no-watch');
      turns.clear();

      await d.tap(key('live-turn'));
      expect(turns, ['DeviceOrientation.landscapeRight']);
      side(tester, true);
      await d.settle();
      await d.shot('landscape-no-watch');
      c.read(cardioBeatProvider.notifier).set(CardioBeat(runId: id, at: start, bpm: 171, kcal: 90, zone: 4));
      await d.settle();
      await d.shot('landscape');
      final screen = Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
      for (final k in ['live-back', 'live-turn', 'live-countdown', 'live-heart', 'live-end', 'live-pause', 'live-skip']) {
        final r = tester.getRect(key(k));
        expect(screen.contains(r.topLeft) && screen.contains(r.bottomRight), isTrue, reason: '$k is outside: $r in $screen');
      }

      // Everything works on its side, the question at the end too.
      await d.tap(key('live-pause'));
      expect(find.text('Paused'), findsOneWidget);
      await d.tap(key('live-pause'));
      await d.tap(key('live-end'));
      await d.shot('landscape-end');
      await d.tap(key('live-continue'));

      // The rest of the app is upright; coming back is as it was.
      turns.clear();
      await d.tap(key('live-back'));
      expect(turns.last, 'DeviceOrientation.portraitUp');
      side(tester, false);
      await d.push(Routes.cardioLive);
      expect(turns.last, 'DeviceOrientation.landscapeRight');
      side(tester, true);
      await d.settle();

      await d.tap(key('live-turn'));
      expect(turns.last, 'DeviceOrientation.portraitUp');
      side(tester, false);
      await d.settle();
      await d.shot('portrait');
      await d.close();
    });
  }
}
