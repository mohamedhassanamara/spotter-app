import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/debug/presentation/summary_preview.dart';
import 'package:spotter/features/ranks/presentation/rank_sequence_screen.dart';
import 'package:spotter/features/ranks/presentation/rank_up_screen.dart';
import 'package:spotter/features/store/presentation/credits_step_screen.dart';
import 'package:spotter/features/workout/presentation/summary_screen.dart';

/// The end of a workout: the full-screen moment can be skipped, Reduce Motion leaves it out, and every screen fits a small phone.
void main() {
  Future<void> show(WidgetTester tester, Widget child, {Size size = const Size(402, 874), double text = 1, bool still = false}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(lastSummaryProvider.notifier).set(demoSummary());
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(
        theme: buildAppTheme(),
        home: Builder(builder: (context) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text), disableAnimations: still), child: child)),
      ),
    ));
  }

  Future<void> run(WidgetTester tester, int ms) async {
    for (var t = 0; t < ms; t += 50) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 2));
  }

  final splash = find.byKey(const ValueKey('finish-splash'));

  testWidgets('the full-screen moment comes first; a tap goes on to the results', (tester) async {
    await show(tester, const SummaryScreen());
    await run(tester, 300);
    expect(splash, findsOneWidget);
    expect(find.text('WORKOUT COMPLETE'), findsNothing);
    await tester.tap(splash);
    await run(tester, 800);
    expect(splash, findsNothing);
    expect(find.text('WORKOUT COMPLETE'), findsOneWidget);
    await close(tester);
  });

  testWidgets('it ends by itself in under three seconds', (tester) async {
    await show(tester, const SummaryScreen());
    await run(tester, 2900);
    expect(splash, findsNothing);
    expect(find.text('WORKOUT COMPLETE'), findsOneWidget);
    await close(tester);
  });

  testWidgets('Reduce Motion: straight to the results', (tester) async {
    await show(tester, const SummaryScreen(), still: true);
    await tester.pump();
    expect(splash, findsNothing);
    expect(find.text('WORKOUT COMPLETE'), findsOneWidget);
    await close(tester);
  });

  testWidgets('the last screen: the XP it paid and the new level; a tap shows the end at once', (tester) async {
    await show(tester, const CreditsStepScreen());
    await run(tester, 100);
    expect(find.text('LEVEL UP!'), findsNothing);
    await tester.tapAt(const Offset(200, 60));
    await run(tester, 600);
    expect(find.text('LEVEL UP!'), findsOneWidget);
    expect(find.text('+${demoSummary().xpTotal} XP'), findsOneWidget);
    await close(tester);
  });

  for (final (name, screen) in <(String, Widget Function())>[
    ('summary', () => const SummaryScreen()),
    ('rank-up', () => RankUpScreen(changes: demoRankUps(), onDone: () {})),
    ('rank progress', () => RankSequenceScreen(gains: demoRankUps(), overall: demoRankUps().first, onDone: () {})),
    ('progress', () => const CreditsStepScreen()),
  ]) {
    testWidgets('$name fits a small phone with large text, all the way through', (tester) async {
      await show(tester, screen(), size: const Size(320, 568), text: 1.4);
      await run(tester, 7000);
      expect(tester.takeException(), isNull);
      await close(tester);
    });
  }
}
