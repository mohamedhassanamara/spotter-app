import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/ranks/presentation/rank_sequence_screen.dart';
import 'package:spotter/features/workout/data/finish_service.dart';

RankChange gain(String name, RankChangeScope scope, RankScore? from, RankScore to) => RankChange(name: name, fromScore: from, toScore: to, scope: scope);

void main() {
  final gains = [
    gain('Bench', RankChangeScope.exercise, RankScore.of(Tier.silver, division: 3, rr: 80), RankScore.of(Tier.gold, division: 1, rr: 10)),
    gain('Squat', RankChangeScope.exercise, RankScore.of(Tier.gold, division: 2, rr: 10), RankScore.of(Tier.gold, division: 2, rr: 35)),
    gain('Chest', RankChangeScope.muscle, RankScore.of(Tier.gold, division: 1, rr: 10), RankScore.of(Tier.gold, division: 2, rr: 5)),
    gain('Arms', RankChangeScope.region, null, RankScore.of(Tier.bronze, division: 1, rr: 20)),
    gain('Overall', RankChangeScope.overall, RankScore.of(Tier.gold, division: 1, rr: 90), RankScore.of(Tier.gold, division: 2, rr: 10)),
  ];

  // Order as the Rank screen gives it: overall first, then the lifts.
  final ordered = [gains.last, gains[0], gains[1]];
  Widget app(VoidCallback onDone, {List<RankChange>? g}) => MaterialApp(theme: buildAppTheme(), home: RankSequenceScreen(gains: g ?? ordered, onDone: onDone));

  testWidgets('the ranks animate in the order given, one by one; nothing advances by itself, Continue appears at the end', (tester) async {
    var done = 0;
    await tester.pumpWidget(app(() => done++));
    await tester.pump();
    expect(find.byKey(const ValueKey('gain-overall-Overall')), findsOneWidget);
    expect(find.byKey(const ValueKey('gain-exercise-Bench')), findsNothing);
    expect(find.byKey(const ValueKey('after-continue')), findsNothing);

    await tester.pump(const Duration(milliseconds: 2500));
    expect(find.byKey(const ValueKey('gain-exercise-Bench')), findsOneWidget);
    expect(find.byKey(const ValueKey('gain-exercise-Squat')), findsOneWidget);
    expect(find.byKey(const ValueKey('after-continue')), findsNothing);

    await tester.pump(const Duration(seconds: 10));
    expect(done, 0, reason: 'nothing auto-advances');
    expect(find.byKey(const ValueKey('after-continue')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('after-continue')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('after-continue')), warnIfMissed: false);
    expect(done, 1, reason: 'Continue calls it once');
  });

  testWidgets('a rank-up reads "from to" when it lands; an RR-only gain shows +RR; a placement says NEW', (tester) async {
    await tester.pumpWidget(app(() {}, g: [gains[0], gains[1], gains[3]]));
    await tester.pump(const Duration(milliseconds: 1100));
    expect(find.textContaining('Silver 3 to Gold 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('gain-lp-Bench')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.byKey(const ValueKey('gain-lp-Squat')), findsOneWidget);
    expect(find.text('+25 points'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(find.text('New'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the bar stands at the old RR, the gain shows faintly ahead of it, then the bar fills it in', (tester) async {
    await tester.pumpWidget(app(() {}, g: [gains[1]])); // Gold 2, 10 → 35 RR
    SProgressBar bar() => tester.widget<SProgressBar>(find.byType(SProgressBar));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(bar().value, closeTo(0.10, 0.001));
    expect(bar().ghost, closeTo(0.10, 0.001));
    await tester.pump(const Duration(milliseconds: 300));
    expect(bar().ghost, greaterThan(0.33));
    expect(bar().value, lessThan(0.12));
    await tester.pump(const Duration(milliseconds: 500));
    expect(bar().value, closeTo(0.35, 0.001));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('into a new division: the gain reaches the end of the old one first, then the new one fills', (tester) async {
    await tester.pumpWidget(app(() {}, g: [gains[0]])); // Silver 3 80 → Gold 1 10
    SProgressBar bar() => tester.widget<SProgressBar>(find.byType(SProgressBar));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(bar().value, closeTo(0.80, 0.001));
    await tester.pump(const Duration(milliseconds: 300));
    expect(bar().ghost, 1);
    await tester.pump(const Duration(milliseconds: 500));
    expect(bar().value, closeTo(0.10, 0.001));
    expect(bar().ghost, closeTo(0.10, 0.001));
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('a loss runs backwards: the fill drops first, what was lost drains after it', (tester) async {
    double fill = -1, ghost = -1;
    await tester.pumpWidget(MaterialApp(
      home: GainReveal(from: 3, to: 1, builder: (_, f, g) {
        fill = f;
        ghost = g;
        return const SizedBox();
      }),
    ));
    expect((fill, ghost), (3, 3));
    await tester.pump(const Duration(milliseconds: 400));
    expect(fill, lessThan(1.1));
    expect(ghost, greaterThan(2.9));
    await tester.pump(const Duration(milliseconds: 600));
    expect((fill, ghost), (1, 1));
  });

  testWidgets('a tap fast-forwards the animation (Continue shows) but does not leave', (tester) async {
    var done = 0;
    await tester.pumpWidget(app(() => done++));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('after-continue')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('rank-sequence')));
    await tester.pump();
    expect(find.byKey(const ValueKey('after-continue')), findsOneWidget);
    expect(find.byKey(const ValueKey('gain-exercise-Squat')), findsOneWidget, reason: 'every row is shown');
    expect(done, 0);
  });

  testWidgets('nothing to show: says so and offers Continue at once', (tester) async {
    var done = 0;
    await tester.pumpWidget(app(() => done++, g: const []));
    await tester.pump();
    expect(find.text('No rank moved in this workout.'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('after-continue')));
    expect(done, 1);
  });
}
