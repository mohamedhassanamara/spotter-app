import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/watch_link.dart';
import 'package:spotter/features/cardio/domain/watch_messages.dart';
import 'package:spotter/features/cardio/domain/watch_resync.dart';
import 'package:spotter/features/cardio/domain/workoutkit_ledger.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

final _t0 = DateTime(2026, 11, 20, 7);
DateTime _at(int s) => _t0.add(Duration(seconds: s));

PlannedSession _session() => PlannedSession(
      week: 1, dayOffset: 0, weekday: 1, type: SessionType.runWalk, modality: CardioModality.outdoorRun, ladderStep: 2, why: 'x',
      blocks: [
        const StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
        const StepBlock([SessionStep(StepKind.work, 60, 2, 'run'), SessionStep(StepKind.recovery, 120, 1, 'walk')], reps: 2),
        const StepBlock([SessionStep(StepKind.cooldown, 300, 1, 'easy cool-down')]),
      ],
    );

WatchState _state(double elapsed, {WatchPhase phase = WatchPhase.running, int sentAt = 0, double? hr, double? hrAt}) => WatchState(
      sid: 's1', phase: phase, elapsed: elapsed, stepIndex: 0, hr: hr, hrAtMs: hrAt, sentAtMs: _at(sentAt).millisecondsSinceEpoch.toDouble());

void main() {
  group('connection state machine', () {
    test('starts connecting, goes live on the first message', () {
      final m = WatchLinkMachine()..start(_at(0));
      expect(m.state, WatchLinkState.connecting);
      m.onData(_at(3));
      expect(m.state, WatchLinkState.live);
      expect(m.everLive, isTrue);
    });

    test('while connecting it asks again every 10 s, and gives up after 40 s (lost, never live)', () {
      final m = WatchLinkMachine()..start(_at(0));
      expect(m.tick(_at(5)), isEmpty);
      expect(m.tick(_at(10)), [WatchLinkAction.retry]);
      expect(m.tick(_at(15)), isEmpty);
      expect(m.tick(_at(20)), [WatchLinkAction.retry]);
      m.tick(_at(40));
      expect(m.state, WatchLinkState.lost);
      expect(m.everLive, isFalse);
    });

    test('silence of more than 8 s while live is reconnecting; data brings it back', () {
      final m = WatchLinkMachine()..start(_at(0));
      m.onData(_at(1));
      m.tick(_at(9));
      expect(m.state, WatchLinkState.live, reason: '8 s of silence is still fine');
      m.tick(_at(10));
      expect(m.state, WatchLinkState.reconnecting);
      m.onData(_at(12));
      expect(m.state, WatchLinkState.live);
      expect(m.attempts, 0);
    });

    test('reconnecting retries with backoff 1, 2, 4, 8, 15, 30, 30 s and then is lost', () {
      final m = WatchLinkMachine()..start(_at(0));
      m.onData(_at(0));
      m.tick(_at(10)); // → reconnecting, first retry due at +1 s
      var t = 10;
      final gaps = <int>[];
      var last = 10;
      for (var guard = 0; guard < 400 && m.state == WatchLinkState.reconnecting; guard++) {
        t++;
        if (m.tick(_at(t)).isNotEmpty) {
          gaps.add(t - last);
          last = t;
        }
      }
      expect(gaps, [1, 2, 4, 8, 15, 30, 30, 30], reason: 'eight attempts, the delay doubling up to 30 s');
      expect(m.state, WatchLinkState.lost);
    });

    test('lost still comes back when data arrives', () {
      final m = WatchLinkMachine(maxAttempts: 1)..start(_at(0));
      m.onData(_at(0));
      for (var t = 10; t < 60; t++) {
        m.tick(_at(t));
      }
      expect(m.state, WatchLinkState.lost);
      m.onData(_at(70));
      expect(m.state, WatchLinkState.live);
    });

    test('manual reconnect asks at once and restarts the backoff', () {
      final m = WatchLinkMachine()..start(_at(0));
      m.onData(_at(0));
      for (var t = 10; t < 100; t++) {
        m.tick(_at(t));
      }
      final before = m.attempts;
      expect(before, greaterThan(2));
      expect(m.manualReconnect(_at(100)), [WatchLinkAction.retry]);
      expect(m.state, WatchLinkState.reconnecting);
      expect(m.attempts, 0);
      expect(m.tick(_at(101)), [WatchLinkAction.retry], reason: 'the first backoff step is 1 s again');
    });

    test('the Watch becoming reachable retries at once; it says nothing when live or idle', () {
      final m = WatchLinkMachine();
      expect(m.onReachability(true, _at(0)), isEmpty, reason: 'idle');
      m.start(_at(0));
      m.onData(_at(0));
      expect(m.onReachability(true, _at(1)), isEmpty, reason: 'live');
      m.tick(_at(10));
      expect(m.state, WatchLinkState.reconnecting);
      expect(m.onReachability(true, _at(11)), [WatchLinkAction.retry]);
      expect(m.onReachability(false, _at(12)), isEmpty);
    });

    test('end returns to idle and ignores late data', () {
      final m = WatchLinkMachine()..start(_at(0));
      m.onData(_at(1));
      m.end();
      expect(m.state, WatchLinkState.idle);
      m.onData(_at(2));
      expect(m.state, WatchLinkState.idle);
      expect(m.tick(_at(100)), isEmpty);
    });
  });

  group('resync with the Watch', () {
    test('the Watch kept recording while the phone was away: the phone takes its elapsed time, brought up to now', () {
      final r = resyncWithWatch(plan: _session(), phoneElapsed: 100, phonePaused: false, snapshot: _state(400, sentAt: 0), now: _at(3));
      expect(r.elapsed, 403, reason: '400 s when sent + 3 s of travel');
      expect(r.adopted, isTrue);
      expect(r.stepIndex, 2, reason: 'warm-up 0–300, run 300–360, walk 360–480: 403 s is the first walk');
      expect(r.ended, isFalse);
    });

    test('within 2 s the phone keeps its own clock (no jitter)', () {
      final r = resyncWithWatch(plan: _session(), phoneElapsed: 100, phonePaused: false, snapshot: _state(100, sentAt: 0), now: _at(1));
      expect(r.elapsed, 100);
      expect(r.adopted, isFalse);
    });

    test('a paused Watch does not run on: its elapsed time is exact, and the phone pauses too', () {
      final r = resyncWithWatch(plan: _session(), phoneElapsed: 100, phonePaused: false, snapshot: _state(250, phase: WatchPhase.paused, sentAt: 0), now: _at(60));
      expect(r.elapsed, 250);
      expect(r.paused, isTrue);
    });

    test('ended, saved or discarded on the Watch: the phone runs its after-workout flow', () {
      for (final p in [WatchPhase.ended, WatchPhase.saved, WatchPhase.discarded]) {
        final r = resyncWithWatch(plan: _session(), phoneElapsed: 100, phonePaused: false, snapshot: _state(1200, phase: p, sentAt: 0), now: _at(5));
        expect(r.ended, isTrue, reason: p.name);
        expect(r.elapsed, 1200);
      }
    });

    test('a message from the future (clock skew) is not extrapolated backwards', () {
      final r = resyncWithWatch(plan: _session(), phoneElapsed: 10, phonePaused: false, snapshot: _state(200, sentAt: 5), now: _at(0));
      expect(r.elapsed, 200);
    });
  });

  group('wire messages', () {
    test('a Watch state parses, ages its heart-rate reading honestly, and rejects junk', () {
      final s = WatchState.fromMap({'sid': 'a', 'phase': 'running', 'elapsed': 12.5, 'stepIndex': 1, 'hr': 143, 'hrAtMs': _at(8).millisecondsSinceEpoch, 'sentAtMs': _at(9).millisecondsSinceEpoch, 'seq': 4})!;
      expect(s.phase, WatchPhase.running);
      expect(s.hrAge(_at(10)), const Duration(seconds: 2));
      expect(s.latency(_at(10)), const Duration(seconds: 1));
      expect(WatchState.fromMap({'phase': 'bogus'}), isNull);
      expect(WatchState.fromMap({'sid': 'a', 'phase': 'running'}), isNull);
    });

    test('the plan payload carries the zones as bpm ranges, none for effort steps', () {
      final zones = HrZones.compute(restingHr: 60, maxHr: 190);
      final p = watchPlanPayload(sid: 's1', session: _session(), zones: zones);
      expect(p['activity'], 'running');
      expect(p['indoor'], isFalse);
      final steps = p['steps']! as List;
      expect(steps.length, 6);
      expect((steps.first as Map)['hrLow'], zones.zone(1).low.toDouble());
      const sprint = SessionStep(StepKind.work, 20, 5, 'sprint', byEffort: true);
      final withSprint = PlannedSession(
          week: 1, dayOffset: 0, weekday: 1, type: SessionType.runWalk, modality: CardioModality.bike, ladderStep: 1, why: 'x', blocks: const [StepBlock([sprint])]);
      final q = watchPlanPayload(sid: 's2', session: withSprint, zones: zones);
      expect((q['steps']! as List).single as Map, isNot(contains('hrLow')));
      expect(q['activity'], 'cycling');
    });
  });

  group('WorkoutKit cleanup rules', () {
    test('never schedules the same session for the same day twice', () {
      final l = WorkoutKitLedger();
      expect(l.shouldSchedule('w1-d1', '2026-11-20'), isTrue);
      l.add(const ScheduledWorkout(planId: 'p1', sessionKey: 'w1-d1', day: '2026-11-20'));
      expect(l.shouldSchedule('w1-d1', '2026-11-20'), isFalse);
      expect(l.shouldSchedule('w1-d1', '2026-11-21'), isTrue, reason: 'another day is another schedule');
      expect(l.shouldSchedule('w1-d2', '2026-11-20'), isTrue);
    });

    test('finishing or cancelling a session removes exactly its scheduled workout', () {
      final l = WorkoutKitLedger([
        const ScheduledWorkout(planId: 'p1', sessionKey: 'w1-d1', day: '2026-11-20'),
        const ScheduledWorkout(planId: 'p2', sessionKey: 'w1-d2', day: '2026-11-20'),
      ]);
      expect(l.takeForSession('w1-d1'), ['p1']);
      expect(l.entries.map((e) => e.planId), ['p2']);
      expect(l.takeForSession('w1-d1'), isEmpty);
    });

    test('at launch: other days and already-done sessions are stale; today\'s open one stays', () {
      final l = WorkoutKitLedger([
        const ScheduledWorkout(planId: 'old', sessionKey: 'w1-d1', day: '2026-11-18'),
        const ScheduledWorkout(planId: 'done', sessionKey: 'w1-d2', day: '2026-11-20'),
        const ScheduledWorkout(planId: 'open', sessionKey: 'w1-d3', day: '2026-11-20'),
        const ScheduledWorkout(planId: 'future', sessionKey: 'w1-d4', day: '2026-11-22'),
      ]);
      expect(l.takeStale('2026-11-20', doneKeys: {'w1-d2'}), unorderedEquals(['old', 'done', 'future']));
      expect(l.entries.map((e) => e.planId), ['open']);
    });

    test('adding the same session and day again replaces the entry (no duplicate rows)', () {
      final l = WorkoutKitLedger();
      l.add(const ScheduledWorkout(planId: 'a', sessionKey: 'k', day: 'd'));
      l.add(const ScheduledWorkout(planId: 'b', sessionKey: 'k', day: 'd'));
      expect(l.entries.single.planId, 'b');
    });

    test('the ledger survives storage, and junk in storage is an empty ledger', () {
      final l = WorkoutKitLedger([const ScheduledWorkout(planId: 'a', sessionKey: 'k', day: '2026-11-20')]);
      expect(WorkoutKitLedger.decode(l.encode()).entries.single.planId, 'a');
      expect(WorkoutKitLedger.decode('not json').entries, isEmpty);
      expect(WorkoutKitLedger.decode(null).entries, isEmpty);
      expect(WorkoutKitLedger.decode('[1, {"planId": 3}]').entries, isEmpty);
      expect(WorkoutKitLedger.dayKey(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });
}
