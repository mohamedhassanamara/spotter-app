import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/domain/live_hr.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/workout_match.dart';

final _t0 = DateTime(2026, 11, 9, 7);
DateTime _at(int s) => _t0.add(Duration(seconds: s));
HrReading _r(int sampleAt, int arrivedAt, double bpm) => HrReading(at: _at(sampleAt), arrivedAt: _at(arrivedAt), bpm: bpm);

CardioWorkout _w(String type, int startS, int endS, {String id = 'w'}) => CardioWorkout(id: id, type: type, start: _at(startS), end: _at(endS));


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
}
