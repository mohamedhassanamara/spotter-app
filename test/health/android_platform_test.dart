import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/live_activity/live_activity_service.dart';
import 'package:spotter/core/platform/platform_words.dart';
import 'package:spotter/features/cardio/domain/fitness_ratings.dart';

void main() {
  tearDown(() => PlatformWords.debugAndroid = null);

  group('platform words', () {
    test('iPhone keeps the Apple wording', () {
      PlatformWords.debugAndroid = false;
      expect(PlatformWords.health, 'Apple Health');
      expect(PlatformWords.healthApp, 'the Health app');
      expect(PlatformWords.yourWatch, 'your Apple Watch');
      expect(PlatformWords.device, 'iPhone');
    });

    test('Android names Health Connect and no Apple device', () {
      PlatformWords.debugAndroid = true;
      expect(PlatformWords.health, 'Health Connect');
      expect(PlatformWords.healthApp, 'Health Connect');
      expect(PlatformWords.device, 'phone');
      for (final w in [PlatformWords.health, PlatformWords.healthApp, PlatformWords.yourWatch, PlatformWords.device, PlatformWords.reenableAccess]) {
        expect(w, isNot(contains('Apple')));
        expect(w, isNot(contains('iPhone')));
      }
    });
  });

  group('HRV rating', () {
    test('SDNN (Apple Health) keeps its bands', () {
      expect(hrvRating(30).label, 'Below typical');
      expect(hrvRating(50).label, 'Typical');
      expect(hrvRating(120).label, 'High');
    });

    test('RMSSD (Health Connect) runs lower, so the same number rates higher', () {
      expect(hrvRating(30, rmssd: true).label, 'Typical');
      expect(hrvRating(60, rmssd: true).label, 'Above typical');
      expect(hrvRating(10, rmssd: true).label, 'Low');
      expect(hrvRating(10, rmssd: true).good, isFalse);
    });
  });

  group('Android workout notification', () {
    final start = DateTime(2026, 12, 18, 17, 0);
    final now = DateTime(2026, 12, 18, 17, 20);

    WorkoutActivity activity({String phase = 'working', DateTime? restEnd, String setLabel = 'Set 2 of 3', String next = 'Next: working set 80 kg × 8'}) =>
        WorkoutActivity(
          phase: phase,
          workoutName: 'Upper',
          exerciseName: 'Bench Press',
          nextTarget: next,
          setLabel: setLabel,
          workoutStart: start,
          restStart: restEnd == null ? null : restEnd.subtract(const Duration(minutes: 2)),
          restEnd: restEnd,
        );

    test('working: the next set, the set count, and the workout clock counting up', () {
      final c = NotificationLiveActivityService.content(activity(), now);
      expect(c.title, 'Upper · Bench Press');
      expect(c.body, 'Next: working set 80 kg × 8');
      expect(c.subText, 'Set 2 of 3');
      expect(c.clockFrom, start);
      expect(c.countDown, isFalse);
    });

    test('resting: counts down to the end of the rest and says what comes next', () {
      final end = now.add(const Duration(seconds: 90));
      final c = NotificationLiveActivityService.content(activity(phase: 'rest', restEnd: end), now);
      expect(c.body, 'Resting · Next: working set 80 kg × 8');
      expect(c.clockFrom, end);
      expect(c.countDown, isTrue);
    });

    test('a rest that already ran out shows the workout clock again', () {
      final c = NotificationLiveActivityService.content(activity(phase: 'rest', restEnd: now.subtract(const Duration(seconds: 1))), now);
      expect(c.countDown, isFalse);
      expect(c.clockFrom, start);
    });

    test('no next target and no set label: a plain phase line and no small label', () {
      final c = NotificationLiveActivityService.content(activity(phase: 'warmup', next: '', setLabel: ''), now);
      expect(c.body, 'Warm-up');
      expect(c.subText, isNull);
    });
  });
}
