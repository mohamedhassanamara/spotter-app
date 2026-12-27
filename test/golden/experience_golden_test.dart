import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/core/widgets/common.dart';
import 'package:spotter/features/gamification/domain/stats.dart';
import 'package:spotter/features/ranks/domain/ranks.dart';
import 'package:spotter/features/ranks/presentation/rank_sequence_screen.dart';
import 'package:spotter/features/ranks/presentation/rank_up_screen.dart';
import 'package:spotter/features/workout/data/finish_service.dart';
import 'package:spotter/features/workout/presentation/summary_screen.dart';

import 'golden_helpers.dart';

/// The screens the experience work redesigned (docs/experience), at the frames that matter: the after-workout summary once its
/// entrance is over, the rank-up while the old badge charges and once the new one has landed, the rank sequence at its end, and an
/// empty state. (The logger has its own goldens.)
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    // The rank-up titles are set in the bundled Oxanium.
    final oxanium = FontLoader('Oxanium');
    for (final w in ['SemiBold', 'Bold', 'ExtraBold']) {
      oxanium.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Oxanium-$w.ttf').readAsBytesSync())));
    }
    await oxanium.load();
  });

  final gains = [
    RankChange(name: 'Overall', fromScore: RankScore.of(Tier.gold, division: 1, rr: 90), toScore: RankScore.of(Tier.gold, division: 2, rr: 10), scope: RankChangeScope.overall),
    RankChange(name: 'Bench press', fromScore: RankScore.of(Tier.silver, division: 3, rr: 80), toScore: RankScore.of(Tier.gold, division: 1, rr: 10), scope: RankChangeScope.exercise),
    RankChange(name: 'Squat', fromScore: RankScore.of(Tier.gold, division: 2, rr: 10), toScore: RankScore.of(Tier.gold, division: 2, rr: 35), scope: RankChangeScope.exercise),
  ];

  final summary = SessionSummary(
    sessionId: 1,
    name: 'Upper',
    duration: const Duration(minutes: 64),
    volume: 12640,
    workingSets: 14,
    prs: const [
      PrRecord(sessionId: 1, exerciseId: 'bench', name: 'Bench press', e1rm: 93.3, previous: 88.1),
      PrRecord(sessionId: 1, exerciseId: 'row', name: 'Chest supported row', e1rm: 71.0, previous: 68.5),
    ],
    xpSession: 210,
    xpBonus: 40,
    levelBefore: 3,
    levelAfter: 4,
    rankChanges: const [],
    rankGains: gains,
    overrideSets: 0,
    flags: const [],
    achievements: const [],
    questsCompleted: const ['Train 3 times this week'],
    healthSaved: true,
    avgEffort: 8.5,
    streakBefore: 4,
    streakAfter: 5,
  );

  testWidgets('summary: the full-screen moment first, then the struck numbers and the record cards, once everything has arrived', (tester) async {
    await tester.runAsync(Burst.preload);
    Burst.testSeed = 1; // the same sparks in every run
    addTearDown(() => Burst.testSeed = null);
    useIphone(tester);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(lastSummaryProvider.notifier).set(summary);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: goldenApp(const SummaryScreen())));
    await pass(tester, const Duration(milliseconds: 1500));
    expect(find.text('WORKOUT COMPLETE'), findsNothing);
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_summary_arriving.png'));
    await pass(tester, const Duration(seconds: 6));
    expect(find.textContaining('0 lifts'), findsNothing, reason: 'nothing is counted that did not happen');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_summary.png'));
    expect(find.text('12.6 t'), findsOneWidget, reason: 'the count-up ends on the exact value');
  });

  testWidgets('rank-up: the old badge charges, then the new one has landed', (tester) async {
    useIphone(tester);
    await tester.pumpWidget(goldenApp(RankUpScreen(changes: demoRankUps(), onDone: () {})));
    await tester.pump(const Duration(milliseconds: 450));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_rank_up_charge.png'));
    await tester.pump(const Duration(milliseconds: 2500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_rank_up_landed.png'));
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('rank-up under Reduce Motion: the result at once, no show', (tester) async {
    useIphone(tester);
    var done = 0;
    await tester.pumpWidget(MediaQuery(
      data: const MediaQueryData(disableAnimations: true),
      child: goldenApp(RankUpScreen(changes: demoRankUps(), onDone: () => done++)),
    ));
    await tester.pump();
    expect(find.text('PLATINUM 1'), findsOneWidget);
    expect(find.byKey(const ValueKey('rank-up-continue')), findsOneWidget);
    await tester.tap(find.byType(RankUpScreen));
    expect(done, 1);
  });

  testWidgets('rank sequence at its end: rows from the top, Continue in its reserved place', (tester) async {
    useIphone(tester);
    await tester.pumpWidget(goldenApp(RankSequenceScreen(gains: gains, onDone: () {})));
    await pass(tester, const Duration(milliseconds: 400)); // The first row's own entrance.
    final firstRowTop = tester.getTopLeft(find.byKey(const ValueKey('gain-overall-Overall'))).dy;
    expect(firstRowTop, lessThan(260), reason: 'the first row is under the title, not at the bottom of the screen');
    await tester.pump(const Duration(seconds: 10));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getTopLeft(find.byKey(const ValueKey('gain-overall-Overall'))).dy, firstRowTop, reason: 'Continue appearing moves nothing');
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_rank_sequence.png'));
  });

  testWidgets('empty state: the icon on its chip, title and message', (tester) async {
    useIphone(tester, height: 1500);
    await tester.pumpWidget(ProviderScope(
      child: goldenApp(const Scaffold(
        body: EmptyState(icon: Icons.show_chart_rounded, title: 'No lifts yet', message: 'Finish a workout and each exercise gets its own e1RM chart here.'),
      )),
    ));
    await tester.pump(const Duration(seconds: 1));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/experience_empty_state.png'));
  });
}
