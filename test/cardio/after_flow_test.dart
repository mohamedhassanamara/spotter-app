import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/data/cardio_rewards.dart';
import 'package:spotter/features/cardio/domain/adaptation.dart';
import 'package:spotter/features/cardio/domain/max_hr.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/domain/session_results.dart';
import 'package:spotter/features/cardio/presentation/after/complete_widgets.dart';
import 'package:spotter/features/cardio/presentation/after/emoji_rating.dart';

FinishedCardio _f(SessionRating r, int i) => FinishedCardio(
      planKey: 'k$i', week: 1, date: DateTime(2026, 11, 9 + i), type: SessionType.steadyMachine, modality: CardioModality.bike,
      completionPct: 100, rating: r, timeInZonePct: 85, aboveZonePct: 3,
    );

Widget _host({SessionRating? selected, required ValueChanged<SessionRating> onSelect, bool reduce = false}) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: Scaffold(body: EmojiRating(selected: selected, onSelect: onSelect)),
      ),
    );

void main() {
  group('emoji rating', () {
    test('the four faces and words', () {
      expect({for (final r in SessionRating.values) r.name: (r.emoji, r.label)}, {
        'easy': ('😌', 'Easy'),
        'justRight': ('🙂', 'Just right'),
        'hard': ('😮‍💨', 'Hard'),
        'couldntFinish': ('😵', 'Couldn\'t finish'),
      });
    });

    test('the same mapping to the adaptation rules as before: only the UI changed', () {
      expect(decideAfterSession([_f(SessionRating.easy, 1), _f(SessionRating.easy, 2)]).action, AdaptAction.advance);
      expect(decideAfterSession([_f(SessionRating.justRight, 1)]).action, AdaptAction.keep);
      expect(decideAfterSession([_f(SessionRating.hard, 1)]).action, AdaptAction.repeat);
      expect(decideAfterSession([_f(SessionRating.couldntFinish, 1), _f(SessionRating.couldntFinish, 2)]).action, AdaptAction.stepDown);
      expect(SessionRating.fromName('hard'), SessionRating.hard, reason: 'stored names are unchanged');
    });

    testWidgets('four large buttons with their words underneath; tapping selects, the others fade', (tester) async {
      SessionRating? picked;
      late StateSetter set;
      await tester.pumpWidget(StatefulBuilder(builder: (context, setState) {
        set = setState;
        return _host(selected: picked, onSelect: (r) => set(() => picked = r));
      }));
      for (final r in SessionRating.values) {
        expect(find.byKey(ValueKey('rate-emoji-${r.name}')), findsOneWidget);
        expect(find.text(r.label), findsOneWidget);
        expect(tester.getSize(find.byKey(ValueKey('rate-${r.name}'))).height, greaterThanOrEqualTo(48), reason: 'a big target');
      }
      await tester.tap(find.byKey(const ValueKey('rate-hard')));
      await tester.pump(const Duration(milliseconds: 100));
      expect(picked, SessionRating.hard);
      await tester.pump(const Duration(milliseconds: 600));
      double opacityOf(String name) => tester.widget<AnimatedOpacity>(find.ancestor(of: find.byKey(ValueKey('rate-emoji-$name')), matching: find.byType(AnimatedOpacity)).first).opacity;
      expect(opacityOf('hard'), 1);
      expect(opacityOf('easy'), lessThan(1));
      expect(opacityOf('justRight'), lessThan(1));
      expect(opacityOf('couldntFinish'), lessThan(1));
    });

    testWidgets('the bounce: the chosen emoji scales up and settles back', (tester) async {
      SessionRating? picked;
      late StateSetter set;
      await tester.pumpWidget(StatefulBuilder(builder: (context, setState) {
        set = setState;
        return _host(selected: picked, onSelect: (r) => set(() => picked = r));
      }));
      double scale() => tester.widget<Transform>(find.ancestor(of: find.byKey(const ValueKey('rate-emoji-easy')), matching: find.byType(Transform)).first).transform.getMaxScaleOnAxis();
      await tester.tap(find.byKey(const ValueKey('rate-easy')));
      await tester.pump(); // the animation starts on this frame
      await tester.pump(const Duration(milliseconds: 150));
      expect(scale(), greaterThan(1.1));
      await tester.pump(const Duration(milliseconds: 600));
      expect(scale(), closeTo(1, 0.01));
    });

    testWidgets('Reduce Motion: no bounce, still selects', (tester) async {
      SessionRating? picked;
      late StateSetter set;
      await tester.pumpWidget(StatefulBuilder(builder: (context, setState) {
        set = setState;
        return _host(selected: picked, reduce: true, onSelect: (r) => set(() => picked = r));
      }));
      await tester.tap(find.byKey(const ValueKey('rate-easy')));
      await tester.pump(const Duration(milliseconds: 150));
      final t = tester.widget<Transform>(find.ancestor(of: find.byKey(const ValueKey('rate-emoji-easy')), matching: find.byType(Transform)).first);
      expect(t.transform.getMaxScaleOnAxis(), 1);
      expect(picked, SessionRating.easy);
    });

    testWidgets('accessibility labels use the words, not the emoji', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_host(selected: SessionRating.hard, onSelect: (_) {}));
      for (final r in SessionRating.values) {
        expect(find.bySemanticsLabel(r.label), findsOneWidget, reason: r.label);
      }
      expect(find.bySemanticsLabel('😮‍💨'), findsNothing);
      handle.dispose();
    });
  });

  group('streak change from one cardio session', () {
    final now = DateTime(2026, 11, 9, 20);
    test('a session on a new day grows the streak', () {
      final c = cardioStreakChange(otherStarts: [DateTime(2026, 11, 8, 18)], sessionStart: DateTime(2026, 11, 9, 7), now: now);
      expect(c.before, 1);
      expect(c.after, 2);
    });
    test('a session on a day that already counted changes nothing', () {
      final c = cardioStreakChange(otherStarts: [DateTime(2026, 11, 9, 18)], sessionStart: DateTime(2026, 11, 9, 7), now: now);
      expect(c.after, c.before);
    });
    test('after a long break it starts a new streak', () {
      final c = cardioStreakChange(otherStarts: [DateTime(2026, 10, 20)], sessionStart: DateTime(2026, 11, 9, 7), now: now);
      expect(c.before, 0);
      expect(c.after, 1);
    });
  });

  group('animation helpers', () {
    test('count-up runs from 0 to the value and never overshoots', () {
      expect(countUp(120, 0), '0');
      expect(countUp(120, 1), '120');
      expect(countUp(142.6, 1), '143');
      var last = -1.0;
      for (var t = 0.0; t <= 1; t += 0.1) {
        final v = double.parse(countUp(250, t));
        expect(v, greaterThanOrEqualTo(last));
        expect(v, lessThanOrEqualTo(250));
        last = v;
      }
      expect(countUp(5.55, 1, decimals: 1), '5.5');
    });

    testWidgets('the check ring, zone ring and heart-rate graph paint at every stage (and with no samples)', (tester) async {
      final start = DateTime(2026, 11, 9, 7);
      final samples = [for (var s = 0; s < 1800; s += 5) HrSample(start.add(Duration(seconds: s)), 140 + (s % 60) / 6)];
      for (final t in [0.0, 0.3, 0.7, 1.0]) {
        await tester.pumpWidget(MaterialApp(
          home: Column(children: [
            SizedBox(width: 100, height: 100, child: CustomPaint(painter: CheckRingPainter(t))),
            SizedBox(width: 100, height: 100, child: CustomPaint(painter: ZoneRingPainter(t, 78))),
            SizedBox(width: 300, height: 100, child: CustomPaint(painter: HrGraphPainter(samples: samples, start: start, end: start.add(const Duration(minutes: 30)), zoneLow: 138, zoneHigh: 151, t: t))),
            SizedBox(width: 300, height: 100, child: CustomPaint(painter: HrGraphPainter(samples: const [], start: start, end: start.add(const Duration(minutes: 30)), zoneLow: 138, zoneHigh: 151, t: t))),
          ]),
        ));
        expect(tester.takeException(), isNull);
      }
      expect(CheckRingPainter(0.5).shouldRepaint(CheckRingPainter(0.6)), isTrue);
      expect(ZoneRingPainter(1, 50).shouldRepaint(ZoneRingPainter(1, 50)), isFalse);
    });
  });
}
