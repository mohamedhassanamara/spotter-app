import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/core/providers.dart';
import 'package:spotter/features/watch/data/watch_link.dart';
import 'package:spotter/features/watch/data/watch_providers.dart';

import 'harness.dart';

Map<Object?, Object?> _live(int seq, {String phase = 'running', int sets = 0, int rest = 0}) {
  final t0 = DateTime.now().millisecondsSinceEpoch;
  return {
    'schema': 1,
    'kind': 'strength',
    'uuid': 'watch-flow-1',
    'seq': seq,
    'phase': phase,
    'title': 'Push A',
    'startedAt': t0,
    'elapsed': 60 * seq,
    'hr': 128,
    'exercise': {'index': 0, 'count': 3, 'name': 'Bench press', 'set': sets + 1, 'of': 3},
    if (rest > 0) 'rest': {'endsAt': t0 + rest * 1000, 'total': rest},
    'sets': [
      for (var i = 0; i < sets; i++) {'ex': 0, 'warmup': false, 'w': 60 + i * 2.5, 'r': 8, 'effort': 2},
    ],
  };
}

Map<Object?, Object?> _liveEvent(int seq, {String phase = 'running', int sets = 0, int rest = 0}) => {'type': 'live', 'state': _live(seq, phase: phase, sets: sets, rest: rest)};

String _result() {
  final t0 = DateTime.now().subtract(const Duration(minutes: 40)).millisecondsSinceEpoch;
  return jsonEncode({
    'schema': 1,
    'kind': 'strength',
    'uuid': 'watch-flow-1',
    'routineName': 'Push A',
    'startedAt': t0,
    'endedAt': t0 + 38 * 60000,
    'hkWorkoutUuid': 'HK-1',
    'avgHr': 120,
    'exercises': [
      {
        'exerciseId': 'Barbell_Bench_Press_-_Medium_Grip',
        'name': 'Bench press',
        'repMin': 6,
        'repMax': 10,
        'rest': 120,
        'rir': 2,
        'sets': [
          for (var i = 0; i < 3; i++) {'warmup': false, 'w': 60 + i * 2.5, 'r': 8, 'effort': 2, 'drop': false, 'at': t0 + (5 + i * 3) * 60000},
        ],
      },
    ],
  });
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Watch workout: mirrored live (read only), the phone refuses a second workout, results arrive and run the after-workout flow', (tester) async {
    final h = AppHarness(tester);
    final link = FakeWatchLink();
    await h.launchFresh(overrides: [watchLinkProvider.overrideWithValue(link)]);
    await h.onboard();

    // Nothing on the Watch: no live bar.
    expect(find.byKey(const ValueKey('mini-watch-bar')), findsNothing);

    // The Watch starts a workout: the mirror link comes up, states arrive.
    link.emit({'type': 'mirror', 'connected': true});
    link.emit(_liveEvent(1));
    await h.waitFor(find.byKey(const ValueKey('mini-watch-bar')), reason: 'live bar for the Watch workout', scroll: false);
    await h.shot('watch-live-bar');

    // The phone's own Start explains instead of starting a second workout.
    await h.tap(find.byKey(const ValueKey('tab-train')));
    await h.tap(find.text('Start empty workout'));
    await h.waitFor(find.text('A workout is running on your Watch'), reason: 'explanation', scroll: false);
    await h.shot('watch-phone-start-blocked');
    await h.tap(find.byKey(const ValueKey('watch-running-ok')));
    expect(find.byKey(const ValueKey('workout-screen')), findsNothing);

    // The mirrored view follows the Watch, read only.
    await h.tap(find.byKey(const ValueKey('mini-watch-bar')));
    await h.waitFor(find.byKey(const ValueKey('watch-live-title')), reason: 'mirrored view', scroll: false);
    link.emit(_liveEvent(2, sets: 2, rest: 90));
    await h.waitFor(find.byKey(const ValueKey('watch-live-sets')), reason: 'sets as logged', scroll: false);
    expect(find.byKey(const ValueKey('watch-live-rest')), findsOneWidget);
    expect((tester.widget(find.byKey(const ValueKey('watch-live-exercise'))) as Text).data, 'Bench press');
    expect(find.text('60 × 8 · 2'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing, reason: 'read only: nothing here controls the Watch');
    await h.shot('watch-live-view');

    // The phone is away from the Watch: it says so and keeps what it has; an older state arriving late changes nothing.
    link.emit({'type': 'mirror', 'connected': false});
    link.emit(_liveEvent(1));
    await h.settle(4);
    expect(find.byKey(const ValueKey('watch-live-title')), findsOneWidget);

    // The Watch finishes: the workout is over on the mirror, the results arrive (queued by the system) and are merged once.
    link.emit(_liveEvent(3, phase: 'saved', sets: 3));
    await h.waitFor(find.byKey(const ValueKey('watch-live-over')), reason: 'workout over', scroll: false);
    link.inbox.add((id: 'watch-flow-1', json: _result()));
    link.emit({'type': 'inbox'});
    // The after-workout flow opens by itself.
    await h.waitFor(find.byKey(const ValueKey('after-continue')), reason: 'after-workout flow for the Watch workout', scroll: false, timeout: const Duration(seconds: 20));
    await h.shot('watch-after-workout');
    final sessions = (await tester.runAsync(() => h.db!.select(h.db!.sessions).get()))!;
    expect(sessions.length, 1);
    expect(sessions.single.source, 'watch');
    expect(sessions.single.healthSynced, isFalse, reason: 'exactly one Health workout: the Watch wrote it, the phone did not');
    expect(link.acked, contains('watch-flow-1'));
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
