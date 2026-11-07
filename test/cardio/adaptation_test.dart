import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/adaptation.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';

final _today = DateTime(2026, 11, 20);

FinishedCardio _f(int i, SessionRating? r, {double inZone = 80, double above = 5, DateTime? date, int step = 3}) => FinishedCardio(
      planKey: 'w1-d$i',
      week: 1,
      date: date ?? _today.subtract(Duration(days: 5 - i)),
      type: SessionType.runWalk,
      modality: CardioModality.outdoorRun,
      completionPct: 100,
      ladderStep: step,
      rating: r,
      timeInZonePct: inZone,
      aboveZonePct: above,
    );

void main() {
  group('after-session decisions (one test per row of the rules table)', () {
    test('"Easy" twice in a row with ≥ 70% in zone → up one step', () {
      final d = decideAfterSession([_f(1, SessionRating.easy), _f(2, SessionRating.easy)]);
      expect(d.action, AdaptAction.advance);
      expect(d.ladderDelta, 1);
      expect(d.messageKey, 'easy_twice');
    });
    test('"Easy" twice but under 70% in zone → keep', () {
      final d = decideAfterSession([_f(1, SessionRating.easy), _f(2, SessionRating.easy, inZone: 60)]);
      expect(d.action, AdaptAction.keep);
      expect(d.ladderDelta, 0);
    });
    test('"Easy" once → keep (one more and it moves up)', () {
      final d = decideAfterSession([_f(1, SessionRating.justRight), _f(2, SessionRating.easy)]);
      expect(d.action, AdaptAction.keep);
      expect(d.messageKey, 'easy_once');
    });
    test('"Just right" → keep the planned progression', () {
      final d = decideAfterSession([_f(1, SessionRating.justRight), _f(2, SessionRating.justRight)]);
      expect(d.action, AdaptAction.keep);
      expect(d.ladderDelta, 0);
    });
    test('"Hard" → repeat the session', () {
      final d = decideAfterSession([_f(1, SessionRating.easy), _f(2, SessionRating.hard)]);
      expect(d.action, AdaptAction.repeat);
      expect(d.ladderDelta, 0);
    });
    test('HR above the zone most of the time → repeat, even when rated just right', () {
      final d = decideAfterSession([_f(1, SessionRating.justRight, above: 70)]);
      expect(d.action, AdaptAction.repeat);
      expect(d.messageKey, 'above_zone');
    });
    test('"Couldn\'t finish" once → repeat; twice → down one step', () {
      expect(decideAfterSession([_f(1, SessionRating.justRight), _f(2, SessionRating.couldntFinish)]).action, AdaptAction.repeat);
      final d = decideAfterSession([_f(1, SessionRating.couldntFinish), _f(2, SessionRating.couldntFinish)]);
      expect(d.action, AdaptAction.stepDown);
      expect(d.ladderDelta, -1);
    });
    test('couldn\'t finish twice beats easy twice in the history before it', () {
      final d = decideAfterSession([_f(1, SessionRating.easy), _f(2, SessionRating.easy), _f(3, SessionRating.couldntFinish), _f(4, SessionRating.couldntFinish)]);
      expect(d.action, AdaptAction.stepDown);
    });
    test('no history: keep', () {
      expect(decideAfterSession(const []).action, AdaptAction.keep);
    });
    test('an unrated session is treated as just right', () {
      expect(decideAfterSession([_f(1, null)]).action, AdaptAction.keep);
    });
  });

  group('7+ days without cardio → re-entry week', () {
    test('threshold', () {
      expect(needsReEntry(_today.subtract(const Duration(days: 6)), _today), isFalse);
      expect(needsReEntry(_today.subtract(const Duration(days: 7)), _today), isTrue);
      expect(needsReEntry(null, _today), isFalse);
    });
    test('re-plan signals step one lower', () {
      final s = replanSignals(history: [_f(1, SessionRating.easy, date: _today.subtract(const Duration(days: 9)))], plannedLastWeek: 3, lastWeek: const [], trend: Trend.flat, today: _today);
      expect(s.reEntry, isTrue);
      expect(s.ladderDelta, -1);
      expect(s.notes.first, contains('eases back in'));
    });
  });

  group('trends', () {
    List<DatedValue> series(List<double> weeklyValues) => [
          for (var i = 0; i < weeklyValues.length; i++) DatedValue(_today.subtract(Duration(days: 21 - i * 7)), weeklyValues[i]),
        ];
    test('VO2 max rising and resting HR falling over 3 weeks → improving', () {
      expect(fitnessTrend(vo2: series([40, 40.4, 40.8, 41.2]), restingHr: series([62, 61, 60, 60]), today: _today), Trend.improving);
    });
    test('VO2 max falling → worsening; resting HR rising → worsening', () {
      expect(fitnessTrend(vo2: series([41, 40.5, 40, 40]), restingHr: series([60, 60, 60, 60]), today: _today), Trend.worsening);
      expect(fitnessTrend(vo2: series([40, 40, 40, 40]), restingHr: series([58, 59, 60, 61]), today: _today), Trend.worsening);
    });
    test('flat, or missing data → flat', () {
      expect(fitnessTrend(vo2: series([40, 40.1, 40, 40.1]), restingHr: series([60, 60, 60, 60]), today: _today), Trend.flat);
      expect(fitnessTrend(vo2: const [], restingHr: const [], today: _today), Trend.flat);
    });
    test('improving trend allows faster progression; worsening slows it and blocks a step up', () {
      final hist = [_f(1, SessionRating.easy), _f(2, SessionRating.easy)];
      final good = replanSignals(history: [_f(1, SessionRating.justRight)], plannedLastWeek: 1, lastWeek: [_f(1, SessionRating.justRight)], trend: Trend.improving, today: _today);
      expect(good.fast, isTrue);
      final bad = replanSignals(history: hist, plannedLastWeek: 2, lastWeek: hist, trend: Trend.worsening, today: _today);
      expect(bad.strict, isTrue);
      expect(bad.fast, isFalse);
      expect(bad.ladderDelta, 0, reason: 'no step up while trends worsen');
    });
  });

  group('weekly signals', () {
    test('a missed session or a hard one makes next week strict +10%', () {
      final one = [_f(1, SessionRating.justRight)];
      expect(replanSignals(history: one, plannedLastWeek: 3, lastWeek: one, trend: Trend.flat, today: _today).strict, isTrue);
      final all = [_f(1, SessionRating.justRight), _f(2, SessionRating.justRight), _f(3, SessionRating.justRight)];
      expect(replanSignals(history: all, plannedLastWeek: 3, lastWeek: all, trend: Trend.flat, today: _today).strict, isFalse);
      final hard = [_f(1, SessionRating.justRight), _f(2, SessionRating.hard), _f(3, SessionRating.justRight)];
      expect(replanSignals(history: hard, plannedLastWeek: 3, lastWeek: hard, trend: Trend.flat, today: _today).strict, isTrue);
    });
    test('easy twice → one step up and the "what changed" note says why', () {
      final hist = [_f(1, SessionRating.easy), _f(2, SessionRating.easy), _f(3, SessionRating.easy)];
      final s = replanSignals(history: hist, plannedLastWeek: 3, lastWeek: hist, trend: Trend.flat, today: _today);
      expect(s.ladderDelta, 1);
      expect(s.fast, isTrue);
      expect(s.notes.first, contains('Two easy sessions'));
    });
  });

  group('one lever at a time', () {
    test('run segments first, then session length, intensity much later', () {
      expect(nextLever(ladderStep: 4, longMin: 30, longCap: 60, hardUnlocked: false), Lever.runSegments);
      expect(nextLever(ladderStep: 10, longMin: 30, longCap: 60, hardUnlocked: false), Lever.sessionLength);
      expect(nextLever(ladderStep: null, longMin: 60, longCap: 60, hardUnlocked: true), Lever.intensity);
      expect(nextLever(ladderStep: null, longMin: 60, longCap: 60, hardUnlocked: false), Lever.sessionLength);
    });
  });
}
