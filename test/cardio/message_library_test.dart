import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/message_library.dart';

MessageLibrary _lib() => MessageLibrary.fromJson(File('assets/cardio_messages.json').readAsStringSync());

const _allVars = <String, Object>{
  'zone_pct': 82, 'next_change': 'Next session adds 30 seconds to each run.', 'level_old': 6, 'level_new': 7, 'machine': 'bike',
  'minutes': 31, 'vo2': '44.1', 'rank': 'Ember II', 'sessions': 3, 'goal': '5K', 'time': '31:20', 'avg_hr': 162,
};

void main() {
  final lib = _lib();

  test('every key has at least 3 variants', () {
    final groups = <String, int>{};
    for (final m in lib.messages) {
      groups[m.key] = (groups[m.key] ?? 0) + 1;
    }
    expect(groups, isNotEmpty);
    for (final e in groups.entries) {
      expect(e.value, greaterThanOrEqualTo(3), reason: e.key);
    }
  });

  test('covers the required result categories', () {
    final cats = {for (final m in lib.messages) m.category};
    for (final c in ['completed_in_zone', 'hard', 'couldnt_finish', 'efficiency_up', 'vo2_up', 'returning_after_break', 'rank_up', 'week_summary']) {
      expect(cats, contains(c));
    }
  });

  test('no immediate repetition, for every category', () {
    final cats = {for (final m in lib.messages) m.category};
    for (final c in cats) {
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

  test('placeholders are filled; nothing is left in braces', () {
    for (final c in {for (final m in lib.messages) m.category}) {
      for (final type in ['any', 'runWalk', 'steady', 'hardSession', 'sprints']) {
        final p = lib.pick(c, type: type, vars: _allVars, random: Random(1))!;
        expect(p.text, isNot(contains('{')), reason: '$c/$type');
        expect(p.text, isNot(contains('}')), reason: '$c/$type');
        expect(p.text, isNot(contains('  ')));
      }
    }
    final p = lib.pick('completed_in_zone', vars: _allVars, random: Random(2))!;
    expect(p.text, contains('82%'));
  });

  test('the brief\'s examples exist', () {
    final texts = lib.messages.map((m) => m.text);
    expect(texts, contains('Solid. {zone_pct}% of your time in your target range. {next_change}'));
    expect(texts, contains('That felt tough, and that\'s useful information. We\'ll repeat this session before moving on.'));
    expect(texts.any((t) => t.contains('Your engine is growing')), isTrue);
  });

  test('variants whose placeholders are missing are skipped; a message without any is chosen', () {
    final p = lib.pick('hard', random: Random(3))!;
    expect(p.text, isNot(contains('{')));
    // week_summary needs sessions and minutes; without them there is nothing to say.
    expect(lib.pick('week_summary', vars: const {'next_change': 'x'}), isNull);
  });

  test('session type specificity: a runWalk message is used for runWalk, the generic one otherwise', () {
    final rw = {for (var i = 0; i < 30; i++) lib.pick('completed_in_zone', type: 'runWalk', vars: _allVars, random: Random(i))!.groupKey};
    expect(rw, {'completed_in_zone|runWalk|any'});
    final other = lib.pick('completed_in_zone', type: 'tempo', vars: _allVars, random: Random(1))!;
    expect(other.groupKey, 'completed_in_zone|any|any');
  });

  test('tone: no guilt', () {
    for (final m in lib.messages) {
      expect(m.text.toLowerCase(), isNot(contains('lazy')));
      expect(m.text.toLowerCase(), isNot(contains('should have')));
      expect(m.text.toLowerCase(), isNot(contains('failed')));
    }
  });
}
