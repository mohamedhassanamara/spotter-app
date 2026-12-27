import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/watch/data/watch_channel.dart';

import 'harness.dart';

import '../test/support/fake_cardio.dart';

/// A cardio plan the way a person meets it: built with one tap per question, today's session done, saved to Health with its type, rewarded.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('build a plan, do today\'s session, see it count', (tester) async {
    final h = AppHarness(tester);
    var ahead = Duration.zero;
    final health = FakeCardioHealthSource(
      vo2: 40,
      rhr: 60,
      hrSource: (a, b) => [for (var t = a; t.isBefore(b); t = t.add(const Duration(seconds: 5))) HrSample(t, 146)],
    );
    Finder key(String k) => find.byKey(ValueKey(k));
    Finder starts(String k) => find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith(k));

    await h.launchFresh(overrides: [watchChannelProvider.overrideWithValue(NoWatch()), cardioHealthSourceProvider.overrideWithValue(health), clockProvider.overrideWithValue(() => DateTime.now().add(ahead))]);
    await h.onboard();
    await h.tap(key('tab-cardio'));
    await h.tap(key('cardio-build'));

    // One tap answers a question and goes on.
    await h.tap(key('setup-distance'));
    await h.tap(key('setup-race-r5k'));
    await h.tap(find.text('No date, take the time I need'));
    await h.tap(key('setup-run-fiveTo15'));
    await h.tap(starts('setup-recency-'));
    // Health does not know the age: asked first, because the zones start from it.
    await h.waitFor(key('setup-age'));
    await tester.enterText(key('setup-age'), '30');
    await h.settle();
    FocusManager.instance.primaryFocus?.unfocus();
    await h.settle();
    await h.tap(key('setup-sex-male'));
    await h.tap(key('setup-next'));
    final today = key('setup-day-${DateTime.now().weekday}');
    await h.waitFor(today);
    if (!tester.widget<SChip>(today).selected) await h.tap(today);
    await h.tap(key('setup-next'));
    await h.tap(key('setup-machine-treadmill'));
    await h.tap(key('setup-next'));
    // The start is always asked; nothing is chosen beforehand.
    await h.waitFor(key('setup-start-today'));
    expect(key('setup-next'), findsNothing);
    await h.tap(key('setup-start-today'));
    await h.waitFor(key('setup-phases'));
    await h.tap(key('setup-next'));

    // Today's session, with its shape, from Cardio.
    await h.waitFor(key('cardio-today'), reason: "today's session", scroll: false);
    await h.tap(key('cardio-start'));
    await h.waitFor(key('prep-title'), scroll: false);
    await h.tap(key('prep-machine-treadmill'));
    await h.tap(key('prep-start'));
    await h.waitFor(key('live-countdown'), scroll: false);
    ahead = const Duration(minutes: 2);
    await h.settle(30);
    await h.tapNow(key('live-pause'));
    await h.waitFor(find.text('Paused'), scroll: false);
    await h.tapNow(key('live-pause'));
    expect(find.text('Paused'), findsNothing);

    // Leaving the screen does not end it: the bar over the tabs brings it back.
    await h.tapNow(key('live-back'));
    await h.waitFor(key('mini-cardio-bar'), scroll: false);
    await h.tapNow(key('mini-cardio-bar'));
    await h.waitFor(key('live-countdown'), scroll: false);

    // To the end of the plan, then done.
    ahead = const Duration(minutes: 75);
    await h.settle(30);
    await h.tapNow(key('live-done'));
    await h.waitFor(find.text('CARDIO COMPLETE'), timeout: const Duration(seconds: 40), scroll: false);
    await h.waitFor(key('result-week'));
    await h.waitFor(key('result-zones'));
    expect(health.saved.single['activity'], 'running');
    expect(health.saved.single['indoor'], true);
    await h.tap(key('result-continue'));
    await h.settle(40);
    final rows = await tester.runAsync(() => h.db!.select(h.db!.importedSessions).get());
    expect((rows!.single.completionPct, rows.single.healthSynced), (100, true));
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
