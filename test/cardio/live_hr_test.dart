import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/domain/cue_text.dart';
import 'package:spotter/features/cardio/domain/live_hr.dart';
import 'package:spotter/features/cardio/domain/live_status.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/workout_match.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

final _t0 = DateTime(2026, 11, 9, 7);
DateTime _at(int s) => _t0.add(Duration(seconds: s));
HrReading _r(int sampleAt, int arrivedAt, double bpm) => HrReading(at: _at(sampleAt), arrivedAt: _at(arrivedAt), bpm: bpm);
final _zones = HrZones.compute(restingHr: 60, maxHr: 190);

CardioWorkout _w(String type, int startS, int endS, {String id = 'w'}) => CardioWorkout(id: id, type: type, start: _at(startS), end: _at(endS));

PlannedSession _session(List<StepBlock> blocks) => PlannedSession(week: 1, dayOffset: 0, weekday: 1, type: SessionType.runWalk, modality: CardioModality.outdoorRun, ladderStep: 2, why: 'x', blocks: blocks);

void main() {
  group('live heart rate: dedup and staleness', () {
    test('a sample delivered twice (same timestamp) is counted once', () {
      final t = LiveHrTracker();
      expect(t.add(_r(10, 13, 140)), isTrue);
      expect(t.add(_r(10, 16, 140)), isFalse, reason: 'the anchored query can deliver the same sample again');
      expect(t.add(_r(11, 14, 142)), isTrue);
      expect(t.count, 2);
      expect(t.readings.map((r) => r.bpm), [140, 142]);
    });

    test('out-of-order arrival: the latest is the newest by sample time, not by arrival', () {
      final t = LiveHrTracker()..add(_r(20, 21, 150))..add(_r(15, 30, 120));
      expect(t.latest!.bpm, 150);
      expect(t.readings.first.bpm, 120);
    });

    test('the reading is fresh up to 20 s and stale after; the age is the sample\'s, not its arrival\'s', () {
      final t = LiveHrTracker()..add(_r(0, 8, 140));
      expect(t.age(_at(4)), const Duration(seconds: 4));
      expect(t.isStale(_at(20)), isFalse);
      expect(t.currentBpm(_at(20)), 140);
      expect(t.isStale(_at(21)), isTrue);
      expect(t.currentBpm(_at(21)), isNull, reason: 'stale: the screen goes by feel and the timer');
    });

    test('no reading at all is stale, with no age', () {
      final t = LiveHrTracker();
      expect(t.isStale(_at(5)), isTrue);
      expect(t.age(_at(5)), isNull);
      expect(t.currentBpm(_at(5)), isNull);
    });

    test('a new reading un-stales it', () {
      final t = LiveHrTracker()..add(_r(0, 2, 140));
      expect(t.isStale(_at(60)), isTrue);
      t.add(_r(58, 60, 155));
      expect(t.isStale(_at(60)), isFalse);
      expect(t.currentBpm(_at(60)), 155);
    });

    test('the "start a workout on your Watch" hint: only with no sample at all, after the first minute', () {
      final t = LiveHrTracker();
      expect(t.showNoWorkoutHint(_t0, _at(59)), isFalse);
      expect(t.showNoWorkoutHint(_t0, _at(60)), isTrue);
      t.add(_r(61, 63, 100));
      expect(t.showNoWorkoutHint(_t0, _at(120)), isFalse);
    });

    test('delay stats: min / median / max of arrival − sample time; a clock skew never goes negative', () {
      final t = LiveHrTracker()..add(_r(0, 3, 1))..add(_r(10, 12, 1))..add(_r(20, 29, 1))..add(_r(30, 29, 1));
      final s = t.delayStats()!;
      expect(s.count, 4);
      expect(s.min, Duration.zero, reason: 'arrived before its own timestamp: 0, not negative');
      expect(s.median, const Duration(milliseconds: 2500), reason: 'delays 0, 2, 3, 9 s → (2 + 3) / 2');
      expect(s.max, const Duration(seconds: 9));
      expect(LiveHrTracker().delayStats(), isNull);
      expect(s.toJson()['medianMs'], 2500);
    });

    test('combining heart-rate sources: one per timestamp, the complete workout first, sorted', () {
      HrSample s(int t, double b) => HrSample(_at(t), b);
      final out = combineHeartRate([
        [s(0, 100), s(1, 101), s(2, 102)], // the matched Apple Workout
        [s(2, 999), s(3, 103)], // Health's samples of the window
        [s(3, 888), s(4, 104)], // live readings
      ]);
      expect(out.map((e) => e.bpm), [100, 101, 102, 103, 104]);
    });
  });

  group('matching the Apple Workout', () {
    test('picks the workout that covers the session, of the right type', () {
      final m = matchAppleWorkout(
        candidates: [_w('cycling', 0, 2400, id: 'bike'), _w('running', -60, 2500, id: 'run')],
        start: _at(0),
        end: _at(2400),
        modality: CardioModality.treadmill,
      );
      expect(m?.id, 'run');
    });

    test('needs at least half the session to overlap', () {
      expect(matchAppleWorkout(candidates: [_w('running', 1300, 3600)], start: _at(0), end: _at(2400), modality: CardioModality.outdoorRun), isNull, reason: '1100 of 2400 s = 46 %');
      expect(matchAppleWorkout(candidates: [_w('running', 1100, 3600)], start: _at(0), end: _at(2400), modality: CardioModality.outdoorRun)?.type, 'running');
    });

    test('a wrong type does not match; "other" (mixed cardio) does, below an exact type', () {
      final cands = [_w('walking', 0, 2400, id: 'walk'), _w('other', 0, 2400, id: 'other')];
      expect(matchAppleWorkout(candidates: [_w('cycling', 0, 2400)], start: _at(0), end: _at(2400), modality: CardioModality.elliptical), isNull);
      expect(matchAppleWorkout(candidates: cands, start: _at(0), end: _at(2400), modality: CardioModality.bike)?.id, 'other');
      expect(matchAppleWorkout(candidates: cands, start: _at(0), end: _at(2400), modality: CardioModality.treadmill)?.id, 'walk', reason: 'walking counts for a run/walk session and beats "other"');
    });

    test('a workout hugging the session beats a much longer one that contains it', () {
      final m = matchAppleWorkout(
        candidates: [_w('running', -3000, 6000, id: 'long'), _w('running', 5, 2410, id: 'tight')],
        start: _at(0),
        end: _at(2400),
        modality: CardioModality.outdoorRun,
      );
      expect(m?.id, 'tight');
    });

    test('empty list, or a session with no length: no match', () {
      expect(matchAppleWorkout(candidates: const [], start: _at(0), end: _at(100), modality: CardioModality.bike), isNull);
      expect(matchAppleWorkout(candidates: [_w('cycling', 0, 100)], start: _at(50), end: _at(50), modality: CardioModality.bike), isNull);
    });
  });

  group('status line', () {
    const run = SessionStep(StepKind.work, 60, 2, 'run');
    const easyBike = SessionStep(StepKind.steady, 600, 2, 'easy');
    final z2 = _zones.zone(2);

    test('in range → "In zone ✓"', () => expect(liveStatus(step: easyBike, zones: _zones, bpm: (z2.low + z2.high) / 2).text, 'In zone ✓'));

    test('too high: ease off (with the level hint on machines with levels), or walk on a run step', () {
      expect(liveStatus(step: easyBike, zones: _zones, bpm: z2.high + 12).text, 'Ease off: slow down');
      expect(liveStatus(step: easyBike, zones: _zones, bpm: z2.high + 12, hasLevels: true).text, 'Ease off: slow down or lower the level');
      final s = liveStatus(step: run, zones: _zones, bpm: z2.high + 15);
      expect(s.hint, LiveHint.walkUntil);
      expect(s.text, startsWith('Walk until HR drops below '));
    });

    test('too low: pick it up', () => expect(liveStatus(step: easyBike, zones: _zones, bpm: z2.low - 12).text, 'Pick it up: go a bit faster'));

    test('no usable heart rate (none, or stale → null): go by feel and the timer', () {
      expect(liveStatus(step: easyBike, zones: _zones, bpm: null).text, 'Go by feel and the timer');
      expect(liveStatus(step: easyBike, zones: _zones, bpm: null).hint, LiveHint.byFeel);
    });

    test('sprints are judged by effort; recovery gates on the heart rate when there is one', () {
      const sprint = SessionStep(StepKind.work, 20, 5, 'all-out sprint', byEffort: true);
      expect(liveStatus(step: sprint, zones: _zones, bpm: 120).hint, LiveHint.effort);
      const rec = SessionStep(StepKind.recovery, 90, 1, 'easy', byEffort: true, gateZone: 2);
      expect(liveStatus(step: rec, zones: _zones, bpm: _zones.zone(2).high + 10).hint, LiveHint.easeOff);
      expect(liveStatus(step: rec, zones: _zones, bpm: _zones.zone(2).high - 10).hint, LiveHint.inZone);
    });
  });

  group('cues', () {
    final s = _session([
      const StepBlock([SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')]),
      const StepBlock([SessionStep(StepKind.work, 60, 2, 'run'), SessionStep(StepKind.recovery, 120, 1, 'walk')], reps: 2),
      const StepBlock([SessionStep(StepKind.work, 5, 2, 'run')]),
    ]);

    test('spoken steps: name and duration', () {
      expect(spokenStep(const SessionStep(StepKind.work, 60, 2, 'run')), 'Run, 1 minute');
      expect(spokenStep(const SessionStep(StepKind.recovery, 120, 1, 'walk')), 'Walk, 2 minutes');
      expect(spokenStep(const SessionStep(StepKind.warmup, 300, 1, 'easy warm-up')), 'Warm up, 5 minutes');
      expect(spokenStep(const SessionStep(StepKind.work, 20, 5, 'all-out sprint', byEffort: true)), 'Sprint, 20 seconds');
      expect(spokenDuration(90), '1 minute 30');
    });

    test('countdown beeps at 3, 2, 1 s before each step of 10 s or more; none for a 5 s step', () {
      final c = countdownCues(s, 0, 2000);
      expect(c.take(3).map((e) => (e.atSecond, e.remaining)), [(297, 3), (298, 2), (299, 1)]);
      expect(c.length, 15, reason: 'five steps of 10 s or more (the 5 s step has none) × 3 beeps');
      expect(countdownCues(s, 297, 299).map((e) => e.remaining), [2, 1], reason: '(from, to]');
    });

    test('guidance is spoken only when it changes to something to act on, not too often, not right after a step change', () {
      bool say(LiveHint? prev, LiveHint now, {int since = 100, int into = 60}) => shouldSpeakGuidance(previous: prev, now: now, sinceLastSpokenSeconds: since, secondsIntoStep: into);
      expect(say(LiveHint.inZone, LiveHint.easeOff), isTrue);
      expect(say(LiveHint.easeOff, LiveHint.easeOff), isFalse, reason: 'no change');
      expect(say(LiveHint.easeOff, LiveHint.inZone), isFalse, reason: 'silence is good news');
      expect(say(LiveHint.inZone, LiveHint.pickUp, since: 10), isFalse, reason: 'spoken 10 s ago');
      expect(say(LiveHint.inZone, LiveHint.pickUp, into: 5), isFalse, reason: 'the heart rate is still catching up after the step change');
      expect(spokenGuidance(LiveHint.easeOff), 'Slow down');
      expect(spokenGuidance(LiveHint.pickUp), 'Speed up');
      expect(spokenGuidance(LiveHint.byFeel), isNull);
    });
  });
}
