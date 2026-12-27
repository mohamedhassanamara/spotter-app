import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/features/companion/domain/companion.dart';
import 'package:spotter/features/companion/domain/director.dart';
import 'package:spotter/features/companion/domain/message_library.dart';
import 'package:spotter/features/companion/domain/set_events.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';

LoggedSet _set(double w, int r, {bool override = false, int? min = 6, int? max = 10, bool warmup = false, bool drop = false, double? rpe}) =>
    LoggedSet(weight: w, reps: r, isOverride: override, targetMin: min, targetMax: max, isWarmup: warmup, isDrop: drop, rpe: rpe, targetRir: 2);

final _library = MessageLibrary.parse(File('assets/companion/messages.json').readAsStringSync());

/// Every (event, tone) the engine can produce.
Set<(CompanionEvent, CompanionTone)> _reachable() => {
      for (final e in CompanionEvent.values)
        for (final r in [null, ...ReadinessBand.values])
          for (final fatigued in [false, true])
            for (final wins in [0, 2]) (e, toneFor(e, CompanionSituation(readiness: r, fatigued: fatigued, wins: wins))),
    };

void main() {
  group('event detection', () {
    test('beat last time: more reps at the same weight, or more weight for at least the same reps', () {
      expect(beatLastTime(_set(75, 5), _set(75, 4)), isTrue);
      expect(beatLastTime(_set(77.5, 4), _set(75, 4)), isTrue);
      expect(beatLastTime(_set(75, 4), _set(75, 4)), isFalse, reason: 'matching is not beating');
      expect(beatLastTime(_set(80, 3), _set(75, 4)), isFalse, reason: 'heavier but fewer reps: not clearly better');
      expect(beatLastTime(_set(75, 5), null), isFalse);
      expect(beatLastTime(_set(75, 5, warmup: true), _set(75, 4)), isFalse);
      expect(beatLastTime(_set(40, 12, drop: true), _set(40, 10, drop: true)), isFalse);
    });

    test('PR: a valid set over the previous best e1RM; never on a first log or an ego set', () {
      final s = _set(100, 6);
      final e = s.e1rm();
      expect(isPrSet(s, e - 1), isTrue);
      expect(isPrSet(s, e), isFalse);
      expect(isPrSet(s, 0), isFalse, reason: 'no history: nothing to beat');
      expect(isPrSet(_set(100, 4, override: true), 10), isFalse, reason: 'an ego set (override below range) is not valid for records');
    });

    test('good override, missed minimum and ego set are told apart', () {
      expect(setEvents(SetOutcome(set: _set(80, 7, override: true, rpe: 8))), contains(CompanionEvent.goodOverride));
      expect(setEvents(SetOutcome(set: _set(80, 4, override: true))), [CompanionEvent.egoSet], reason: 'too heavy: ego, not "missed"');
      expect(setEvents(SetOutcome(set: _set(70, 4))), [CompanionEvent.missedMinimum]);
      expect(setEvents(SetOutcome(set: _set(70, 4, warmup: true))), isEmpty);
    });

    test('events come most important first', () {
      final s = _set(80, 8, override: true, rpe: 8);
      final ev = setEvents(SetOutcome(set: s, previous: _set(75, 8), bestE1rm: s.e1rm() - 5));
      expect(ev.first, CompanionEvent.pr);
      expect(ev, containsAll([CompanionEvent.goodOverride, CompanionEvent.beatLastTime]));
    });

    test('rank within reach: reps short at the next set\'s weight, up to 3', () {
      // 100 kg × 6 at RIR 2 scores 100 × (1 + 8/30); two more reps reach 100 × (1 + 10/30).
      final next = 100 * (1 + 10 / 30);
      expect(repsFromNextRank(nextE1rm: next, weight: 100, plannedReps: 6, rir: 2), 2);
      expect(repsFromNextRank(nextE1rm: next, weight: 100, plannedReps: 8, rir: 2), isNull, reason: 'already reached by the plan');
      expect(repsFromNextRank(nextE1rm: 100 * (1 + 20 / 30), weight: 100, plannedReps: 6, rir: 2), isNull, reason: 'too far');
      expect(repsFromNextRank(nextE1rm: null, weight: 100, plannedReps: 6, rir: 2), isNull);
    });
  });

  group('tone', () {
    test('picked from the situation', () {
      const green = CompanionSituation(readiness: ReadinessBand.green);
      const red = CompanionSituation(readiness: ReadinessBand.red);
      expect(toneFor(CompanionEvent.firstSet, green), CompanionTone.focused);
      expect(toneFor(CompanionEvent.firstSet, red), CompanionTone.calm);
      expect(toneFor(CompanionEvent.firstSet, const CompanionSituation(fatigued: true)), CompanionTone.calm);
      expect(toneFor(CompanionEvent.pr, red), CompanionTone.hype);
      expect(toneFor(CompanionEvent.egoSet, green), CompanionTone.firm);
      expect(toneFor(CompanionEvent.missedMinimum, green), CompanionTone.encouraging);
      expect(toneFor(CompanionEvent.homeGreeting, green), CompanionTone.playful);
      expect(toneFor(CompanionEvent.homeGreeting, red), CompanionTone.calm);
      expect(toneFor(CompanionEvent.restDay, green), CompanionTone.playful);
      expect(toneFor(CompanionEvent.workoutFinished, const CompanionSituation(wins: 1)), CompanionTone.hype);
    });
  });

  group('messages', () {
    test('every reachable event × tone has at least 5 variants', () {
      for (final (e, t) in _reachable()) {
        expect(_library.variants(e, t).length, greaterThanOrEqualTo(5), reason: '${e.name}.${t.name}');
      }
    });

    test('never praises obedience to suggestions', () {
      final forbidden = RegExp(
        r'follow(ed|ing)? (the|my|your)? ?(plan|suggestion|program)|as (planned|suggested|prescribed|told)|stuck to the plan|on plan|did what|obey|listened to (me|the)|by the book|good (job|boy|girl) following',
        caseSensitive: false,
      );
      for (final (e, t) in _library.keys) {
        for (final line in _library.variants(e, t)) {
          expect(forbidden.hasMatch(line), isFalse, reason: '${e.name}.${t.name}: "$line"');
        }
      }
    });

    test('placeholders are filled; a variant whose data is missing is skipped', () {
      final line = _library.pick(CompanionEvent.firstSet, CompanionTone.focused,
          values: {'exercise': 'Bench Press', 'lastWeight': '75', 'lastReps': '4', 'unit': 'kg'}, random: math.Random(1));
      expect(line, isNotNull);
      expect(line!.text, isNot(contains('{')));
      for (var i = 0; i < 30; i++) {
        final l = _library.pick(CompanionEvent.firstSet, CompanionTone.focused, values: {'exercise': 'Bench Press'}, random: math.Random(i))!;
        expect(l.text, isNot(contains('{')), reason: 'only variants that need just {exercise}');
      }
    });

    test('no repeats within a workout: lines run out instead of repeating', () {
      final used = <String>{};
      final n = _library.variants(CompanionEvent.pr, CompanionTone.hype).length;
      final values = {'exercise': 'Squat', 'prLabel': 'e1RM 140 kg'};
      for (var i = 0; i < n; i++) {
        final l = _library.pick(CompanionEvent.pr, CompanionTone.hype, values: values, used: used)!;
        expect(used.add(l.id), isTrue);
      }
      expect(_library.pick(CompanionEvent.pr, CompanionTone.hype, values: values, used: used), isNull);
    });
  });

  group('frequency', () {
    final t0 = DateTime(2026, 12, 14, 18);

    test('Quiet: key moments only', () {
      final d = CompanionDirector(frequency: CompanionFrequency.quiet);
      expect(d.allows(CompanionEvent.beatLastTime, t0), isFalse);
      expect(d.allows(CompanionEvent.restStart, t0), isFalse);
      expect(d.allows(CompanionEvent.pr, t0), isTrue);
      expect(d.allows(CompanionEvent.egoSet, t0), isTrue);
    });

    test('Normal: one line per set plus key moments; rest chatter is Chatty only', () {
      final d = CompanionDirector();
      expect(d.allows(CompanionEvent.beatLastTime, t0, slot: 'set1'), isTrue);
      d.record(CompanionEvent.beatLastTime, 'a', t0, const Duration(seconds: 3), slot: 'set1');
      final later = t0.add(const Duration(seconds: 10));
      expect(d.allows(CompanionEvent.goodOverride, later, slot: 'set1'), isFalse, reason: 'second line for the same set');
      expect(d.allows(CompanionEvent.pr, later, slot: 'set1'), isTrue, reason: 'key moments always play');
      expect(d.allows(CompanionEvent.restStart, later), isFalse);
      expect(d.allows(CompanionEvent.beatLastTime, later, slot: 'set2'), isTrue);
    });

    test('never two at a time; a more important one replaces, a lesser one is dropped', () {
      final d = CompanionDirector(frequency: CompanionFrequency.chatty);
      d.record(CompanionEvent.goodOverride, 'a', t0, const Duration(seconds: 4));
      final soon = t0.add(const Duration(seconds: 1));
      expect(d.allows(CompanionEvent.restStart, soon), isFalse);
      expect(d.allows(CompanionEvent.pr, soon), isTrue);
      d.record(CompanionEvent.pr, 'b', soon, const Duration(seconds: 4));
      expect(d.allows(CompanionEvent.egoSet, soon), isFalse, reason: 'PR wins over everything');
    });

    test('Chatty keeps small lines apart; mute silences the workout but not Home', () {
      final d = CompanionDirector(frequency: CompanionFrequency.chatty);
      d.record(CompanionEvent.restStart, 'a', t0, const Duration(seconds: 2));
      expect(d.allows(CompanionEvent.rest30s, t0.add(const Duration(seconds: 3))), isFalse);
      expect(d.allows(CompanionEvent.rest30s, t0.add(const Duration(seconds: 7))), isTrue);
      d.muted = true;
      expect(d.allows(CompanionEvent.pr, t0.add(const Duration(seconds: 30))), isFalse);
      expect(d.allows(CompanionEvent.homeGreeting, t0.add(const Duration(seconds: 30))), isTrue);
      d.resetWorkout();
      expect(d.muted, isFalse);
    });
  });

  test('one is one: "1 rep", not "1 reps"', () {
    expect(MessageLibrary.fill('{reps} reps from {rank}', {'reps': '1', 'rank': 'Gold 2'}), '1 rep from Gold 2');
    expect(MessageLibrary.fill('{reps} reps, {sets} sets', {'reps': '3', 'sets': '1'}), '3 reps, 1 set');
  });
}
