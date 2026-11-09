import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Questionnaire with chosen days → full week view → skip a session → "Do it today" → done', (tester) async {
    final h = AppHarness(tester);
    var now = DateTime(2026, 11, 11, 10); // a Wednesday
    final fake = FakeCardioHealthSource(profileValue: CardioProfile(dateOfBirth: DateTime(1996, 1, 1), sex: BiologicalSex.male), vo2: 38, rhr: 62);
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake), clockProvider.overrideWithValue(() => now)]);
    await h.onboard();
    await h.tap(find.byKey(const ValueKey('home-cardio')));
    await h.tap(find.byKey(const ValueKey('cardio-setup')));

    // The questionnaire: health goal, ability, screening, then the days (Wednesday, Thursday, Sunday).
    await h.tap(find.byKey(const ValueKey('q-goal-distance')));
    await h.tap(find.byKey(const ValueKey('q-race-r5k')));
    await h.tap(find.byKey(const ValueKey('q-next')));
    await h.tap(find.byKey(const ValueKey('q-run-none')));
    await h.tap(find.byKey(const ValueKey('q-recency-overSix')));
    await h.tap(find.byKey(const ValueKey('q-smoking-never')));
    await h.tap(find.byKey(const ValueKey('q-next')));
    await h.tap(find.byKey(const ValueKey('q-next')));
    expect(find.byKey(const ValueKey('q-sessions-minus')), findsNothing, reason: 'no separate sessions-per-week question');
    for (final d in [3, 4, 7]) {
      await h.tap(find.byKey(ValueKey('q-day-$d')));
    }
    await h.tap(find.byKey(const ValueKey('q-next')));
    await h.tap(find.byKey(const ValueKey('q-next')));
    await h.waitFor(find.byKey(const ValueKey('q-create')), reason: 'review');
    await h.tap(find.byKey(const ValueKey('q-create')));
    await h.waitFor(find.byKey(const ValueKey('guide-pages')), reason: 'explainer');
    await h.tap(find.byKey(const ValueKey('guide-close')));

    // The week view: header, all seven days, a session card on each chosen day and "Rest" on the others.
    await h.waitFor(find.byKey(const ValueKey('week-header')), reason: 'plan header');
    expect((tester.widget(find.byKey(const ValueKey('week-title'))) as Text).data, contains('Week 1 of'));
    expect(find.byKey(const ValueKey('week-strip')), findsOneWidget);
    for (var d = 1; d <= 7; d++) {
      expect(find.byKey(ValueKey('strip-$d')), findsOneWidget, reason: 'day $d in the strip');
    }
    await h.waitFor(find.byKey(const ValueKey('week-day-3')), reason: 'Wednesday card');
    for (final d in [1, 2, 5, 6]) {
      await h.waitFor(find.byKey(ValueKey('week-rest-$d')), reason: 'rest day $d');
    }
    await h.shot('cardio-week');
    final sessionCards = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('week-session-'));
    expect(sessionCards, findsNWidgets(3), reason: 'one session on each chosen day (Wednesday is today, Thursday and Sunday later this week)');

    // Saturday: Wednesday's and Thursday's sessions are missed but still open.
    now = DateTime(2026, 11, 14, 10);
    await h.tap(find.byKey(const ValueKey('tab-home')));
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.scrollToTop();
    await h.waitFor(find.byKey(const ValueKey('still-to-do')), reason: 'Still to do this week', scroll: false);
    final doIt = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('today-do-it-'));
    final skip = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('today-skip-'));
    expect(doIt, findsNWidgets(2));
    await h.shot('cardio-week-still-to-do');

    // Skip the first one: it leaves the list.
    await h.tap(skip.first);
    await h.settle(10);
    expect(doIt, findsOneWidget);

    // "Do it today" on the other one: prep screen, phone-only follow-along, done.
    await h.tap(doIt.first);
    await h.waitFor(find.byKey(const ValueKey('prep-title')), reason: 'prep screen');
    await h.tap(find.byKey(const ValueKey('prep-phone')));
    await h.waitFor(find.byKey(const ValueKey('follow-done')), reason: 'follow-along', scroll: false);
    await h.tap(find.byKey(const ValueKey('follow-done')));
    await h.waitFor(find.byKey(const ValueKey('complete-title')), reason: 'results', scroll: false);
    await h.waitFor(find.byKey(const ValueKey('after-skip')), reason: 'results flow', scroll: false);
    await h.tap(find.byKey(const ValueKey('after-skip')));

    // The original session is done (on Saturday); the skipped one is skipped; nothing is open any more.
    final rows = (await tester.runAsync(() => h.db!.select(h.db!.cardioSessions).get()))!;
    expect(rows.length, 1);
    expect(rows.single.status, 'finished');
    expect(rows.single.planKey, startsWith('w1-'), reason: 'it completed the planned session of this week');
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.scrollToTop();
    await h.waitFor(find.byKey(const ValueKey('week-header')), reason: 'week view', scroll: false);
    expect(find.byKey(const ValueKey('still-to-do')), findsNothing, reason: 'nothing is open any more');
    final chip = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('week-status-'));
    await h.waitFor(chip.first, reason: 'status chips');
    final texts = [for (final e in chip.evaluate()) ((e.widget as Container).child! as Text).data];
    expect(texts, contains(startsWith('Moved to Sat')), reason: 'the planned day reads "Moved to Sat ✓"');
    expect(texts, contains('Skipped'));
    await h.shot('cardio-week-after');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
