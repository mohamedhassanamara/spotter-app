import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/message_library.dart';
import 'package:spotter/features/cardio/domain/session_analysis.dart';
import 'package:spotter/features/cardio/domain/session_feedback.dart';
import 'package:spotter/features/cardio/domain/session_score.dart';

MessageLibrary _lib() => MessageLibrary.fromJson(File('assets/cardio_messages.json').readAsStringSync());

const _allVars = <String, Object>{
  'minutes': 31, 'score': 62, 'label': 'Hard', 'load': 88, 'avg_hr': 162, 'max_hr': 181, 'zone': 3, 'zone_pct': 82, 'easy_pct': 75, 'drift': '6.2', 'hrr': 31, 'days': 14, 'pb': 'longest',
};

SessionAnalysis _a({
  int durationSec = 1800,
  Map<int, double> zones = const {2: 1500, 3: 300},
  int? main = 2,
  double? drift,
  double? hrr,
  double? load = 66,
}) =>
    SessionAnalysis(durationSec: durationSec, zoneSeconds: zones, mainZone: main, mainZonePct: zones.isEmpty ? null : 83, avgHr: zones.isEmpty ? null : 146, maxHr: zones.isEmpty ? null : 158, hrDriftPct: drift, hrRecovery1m: hrr, load: load);

SessionScore _score(int n) => SessionScore(score: n, label: ScoreLabel.of(n), intensity: 0, volume: 0, baseline: 60, estimated: false);

void main() {
  final lib = _lib();

  test('every group has at least 3 variants', () {
    final groups = <String, int>{};
    for (final m in lib.messages) {
      groups[m.key] = (groups[m.key] ?? 0) + 1;
    }
    expect(groups, isNotEmpty);
    for (final e in groups.entries) {
      expect(e.value, greaterThanOrEqualTo(3), reason: e.key);
    }
  });

  test('covers the result categories', () {
    final cats = {for (final m in lib.messages) m.category};
    for (final c in ['mostly_easy', 'hard_session', 'high_drift', 'good_recovery', 'long_session', 'comeback', 'personal_best', 'solid', 'no_hr']) {
      expect(cats, contains(c));
    }
  });

  test('no plan, week or intensity-option wording is left in the library', () {
    for (final m in lib.messages) {
      final t = m.text.toLowerCase();
      for (final w in ['plan', 'week', 'next session', 'push harder', 'optimized', 'watch']) {
        expect(t, isNot(contains(w)), reason: m.text);
      }
    }
  });

  test('no immediate repetition, for every category', () {
    for (final c in {for (final m in lib.messages) m.category}) {
      final rng = Random(7);
      final last = <String, int>{};
      PickedMessage? prev;
      for (var i = 0; i < 60; i++) {
        final p = lib.pick(c, vars: _allVars, lastIndex: last, random: rng)!;
        if (prev != null && prev.groupKey == p.groupKey) expect(p.index, isNot(prev.index), reason: '$c pick $i');
        last[p.groupKey] = p.index;
        prev = p;
      }
    }
  });

  test('placeholders are filled with the numbers; nothing is left in braces', () {
    for (final c in {for (final m in lib.messages) m.category}) {
      for (var seed = 0; seed < 10; seed++) {
        final p = lib.pick(c, vars: _allVars, random: Random(seed))!;
        expect(p.text, isNot(contains('{')), reason: c);
        expect(p.text, isNot(contains('}')), reason: c);
        expect(p.text, isNot(contains('  ')));
      }
    }
  });

  test('tone: no guilt', () {
    for (final m in lib.messages) {
      expect(m.text.toLowerCase(), isNot(contains('lazy')));
      expect(m.text.toLowerCase(), isNot(contains('should have')));
      expect(m.text.toLowerCase(), isNot(contains('failed')));
    }
  });

  group('which message fits the result', () {
    String cat(SessionAnalysis a, int score, {int? gap, Set<PersonalBest> bests = const {}}) => feedbackCategory(analysis: a, score: _score(score), daysSincePrevious: gap, bests: bests);

    test('mostly easy, hard, drift, recovery, long, comeback, personal best, default, no heart rate', () {
      expect(cat(_a(zones: const {1: 600, 2: 1200}, main: 2), 35), 'mostly_easy');
      expect(cat(_a(zones: const {3: 1200, 4: 600}, main: 3), 75), 'hard_session');
      expect(cat(_a(drift: 7), 40), 'high_drift');
      expect(cat(_a(zones: const {3: 1000, 2: 800}, main: 3, hrr: 32), 45), 'good_recovery');
      expect(cat(_a(durationSec: 90 * 60, zones: const {3: 3000, 2: 2400}, main: 3), 50), 'long_session');
      expect(cat(_a(), 40, gap: 21), 'comeback');
      expect(cat(_a(), 40, bests: {PersonalBest.longest}), 'personal_best');
      expect(cat(_a(zones: const {3: 1000, 2: 800}, main: 3), 45), 'solid');
      expect(cat(_a(zones: const {}, main: null, load: null), 40), 'no_hr');
    });

    test('the picked text carries the real numbers', () {
      final a = _a(drift: 6.2);
      final p = pickFeedback(lib, analysis: a, score: _score(40), random: Random(1))!;
      expect(p.groupKey, startsWith('high_drift'));
      expect(p.text, contains('6.2'));
      final c = pickFeedback(lib, analysis: _a(), score: _score(40), daysSincePrevious: 19, random: Random(2))!;
      expect(c.text, contains('19'));
      expect(c.text, contains('30'), reason: 'the minutes');
    });

    test('without heart rate the message says so and uses no heart-rate numbers', () {
      final p = pickFeedback(lib, analysis: _a(zones: const {}, main: null, load: null), score: _score(40), random: Random(3))!;
      expect(p.groupKey, startsWith('no_hr'));
      expect(p.text, isNot(contains('bpm')));
    });
  });
}
