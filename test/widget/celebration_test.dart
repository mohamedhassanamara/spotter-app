// The celebrations of docs/polish: the haptic on the frame of the hit, three strengths, always skippable, and the end state at once under
// Reduce Motion. And the pieces of the second half of the pass: lists held in their dropped order, kept pages, the theme that dissolves.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/ui/theme_fade.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/cardio/domain/engine_rank.dart';
import 'package:spotter/features/cardio/presentation/engine_rank_up_screen.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/features/store/presentation/coin_flight.dart';
import 'package:spotter/features/store/presentation/purchase_flow.dart';
import 'package:spotter/features/store/presentation/reward_widgets.dart';
import 'package:spotter/features/gamification/presentation/fire_streak.dart';

final _theme = buildAppTheme();

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
      theme: _theme,
      home: Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: reduce), child: Scaffold(body: Center(child: child)))),
    );

class _Pending extends PendingRankUp {
  @override
  (EngineRank, EngineRank)? build() => (
        const EngineRank(tier: EngineTier.flame, level: 3, heat: 95, position: 0),
        const EngineRank(tier: EngineTier.blaze, level: 1, heat: 12, position: 0),
      );
}

void main() {
  test('three strengths, each longer than the last, none over three seconds', () {
    expect(BurstPower.subtle.duration, lessThan(BurstPower.medium.duration));
    expect(BurstPower.medium.duration, lessThan(BurstPower.big.duration));
    for (final d in [BurstPower.big.duration, FireStreak.duration, EngineRankUpScreen.duration]) {
      expect(d, lessThan(const Duration(seconds: 3)));
    }
  });

  testWidgets('Strike: falls, and hits exactly when it lands; under Reduce Motion the hit still counts once', (tester) async {
    for (final reduce in [false, true]) {
      var hits = 0;
      await tester.pumpWidget(_app(Strike(key: ValueKey(reduce), onImpact: () => hits++, child: const SizedBox.square(dimension: 40)), reduce: reduce));
      if (!reduce) {
        await tester.pump(Strike.fall ~/ 2);
        expect(hits, 0, reason: 'still in the air');
      }
      await tester.pump(Strike.fall);
      await tester.pump(const Duration(milliseconds: 32));
      expect(hits, 1);
      await tester.pumpAndSettle();
      expect(hits, 1);
    }
  });

  test('the fire grows at 7, 30, 100, 200 and 365 days, and never shrinks in between', () {
    final heights = [for (final d in [1, 7, 30, 100, 200, 365]) FireGrowth.height(d)];
    for (var i = 1; i < heights.length; i++) {
      expect(heights[i], greaterThan(heights[i - 1]));
    }
    for (var d = 1; d < 400; d++) {
      expect(FireGrowth.height(d + 1), greaterThanOrEqualTo(FireGrowth.height(d)));
    }
  });

  testWidgets('FireStreak: skipping goes to the new number at once', (tester) async {
    var done = 0;
    Widget fire(bool skip) => _app(FireStreak(from: 6, to: 7, skip: skip, onDone: () => done++));
    await tester.pumpWidget(fire(false));
    await tester.pump(const Duration(milliseconds: 200));
    expect(done, 0);
    await tester.pumpWidget(fire(true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(done, 1);
    expect(find.text('7'), findsOneWidget);
    expect(find.text('day streak'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  group('A purchase', () {
    final subject = PurchaseSubject.item(StoreCatalog.cosmetics.first);
    bool ready(WidgetTester t) => !t.widget<IgnorePointer>(find.ancestor(of: find.byKey(const ValueKey('unlock-later')), matching: find.byType(IgnorePointer)).first).ignoring;

    testWidgets('a tap skips the coins: the buttons work at once', (tester) async {
      await tester.pumpWidget(ProviderScope(child: _app(UnlockMoment(subject: subject, balance: 900))));
      await tester.pump(const Duration(milliseconds: 200));
      expect(ready(tester), isFalse);
      await tester.tapAt(const Offset(200, 300));
      await tester.pump();
      expect(ready(tester), isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Reduce Motion: bought, no flight', (tester) async {
      await tester.pumpWidget(ProviderScope(child: _app(UnlockMoment(subject: subject, balance: 900), reduce: true)));
      expect(ready(tester), isTrue);
      await tester.pumpWidget(const SizedBox());
    });
  });

  test('coins: none before the first arrives, all of them at the end, never backwards', () {
    expect(CoinFlightPainter.landed(0), 0);
    expect(CoinFlightPainter.landed(1), 1);
    for (var i = 0; i < 100; i++) {
      expect(CoinFlightPainter.landed((i + 1) / 100), greaterThanOrEqualTo(CoinFlightPainter.landed(i / 100)));
    }
  });

  testWidgets('two credit chips at once (a theme preview has a Home of its own): the one in front takes the coins', (tester) async {
    Widget chips({required bool preview}) => _app(Column(children: [
          TickerMode(enabled: !preview, child: const CoinTarget(child: Text('home'))),
          if (preview) const CoinTarget(child: Text('preview')),
        ]));
    String? front() => ((CoinsToBalance.chip as Element?)?.widget as CoinTarget?)?.child.toString();
    await tester.pumpWidget(chips(preview: false));
    expect(front(), contains('home'));
    await tester.pumpWidget(chips(preview: true));
    expect(tester.takeException(), isNull);
    expect(front(), contains('preview'));
    await tester.pumpWidget(chips(preview: false));
    expect(front(), contains('home'));
    await tester.pumpWidget(const SizedBox());
    expect(CoinsToBalance.chip, isNull);
  });

  testWidgets('Engine rank-up: one tap jumps to the burst, the next to the end', (tester) async {
    await tester.pumpWidget(ProviderScope(overrides: [pendingEngineRankUpProvider.overrideWith(_Pending.new)], child: _app(const EngineRankUpScreen())));
    await tester.pump(const Duration(milliseconds: 100));
    final screen = find.byKey(const ValueKey('engine-rankup'));
    double shown() => tester.widgetList<Opacity>(find.ancestor(of: find.text('Continue'), matching: find.byType(Opacity))).fold(1, (a, o) => a * o.opacity);
    await tester.tap(screen);
    await tester.pump(const Duration(milliseconds: 50));
    expect(shown(), 0);
    await tester.tap(screen);
    await tester.pump();
    await tester.pump(EngineRankUpScreen.duration * 0.2);
    expect(shown(), greaterThan(0.9));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('HeldOrder: the dropped order stays until the data has it, and news from the data wins', (tester) async {
    late void Function(List<String>) reorder;
    var saved = <String>[];
    Widget list(List<String> items) => _app(HeldOrder<String>(
          items: items,
          idOf: (s) => s,
          onReorder: (next) => saved = next,
          builder: (_, shown, r) {
            reorder = r;
            return Text(shown.join());
          },
        ));
    await tester.pumpWidget(list(['a', 'b', 'c']));
    reorder(['b', 'c', 'a']);
    await tester.pump();
    expect(saved, ['b', 'c', 'a']);
    expect(find.text('bca'), findsOneWidget);
    await tester.pumpWidget(list(['a', 'b', 'c']));
    expect(find.text('bca'), findsOneWidget, reason: 'the old data again: no flick back');
    await tester.pumpWidget(list(['b', 'c', 'a']));
    expect(find.text('bca'), findsOneWidget);
    await tester.pumpWidget(list(['b', 'a']));
    expect(find.text('ba'), findsOneWidget);
  });

  testWidgets('PresenceBuilder: a row that leaves closes in place and takes no taps', (tester) async {
    var taps = 0;
    Widget list(List<String> items) => _app(PresenceBuilder<String>(
          items: items,
          idOf: (s) => s,
          builder: (_, shown) => Column(mainAxisSize: MainAxisSize.min, children: [
            for (final p in shown)
              PresenceItem(key: ValueKey(p.item), presence: p, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => taps++, child: SizedBox(width: 200, height: 40, child: Text(p.item)))),
          ]),
        ));
    await tester.pumpWidget(list(['a', 'b']));
    await tester.pumpWidget(list(['a']));
    await tester.pump(const Duration(milliseconds: 60));
    expect(tester.getSize(find.byKey(const ValueKey('b'))).height, inExclusiveRange(0, 40));
    await tester.tap(find.text('b'), warnIfMissed: false);
    expect(taps, 0);
    await tester.pumpAndSettle();
    expect(find.text('b'), findsNothing);
  });

  testWidgets('Swap over a whole page: what leaves stays where it was scrolled', (tester) async {
    Widget page(int id) => _app(Swap(id: id, fill: true, child: ListView(key: ValueKey('list-$id'), children: [for (var i = 0; i < 60; i++) SizedBox(height: 50, child: Text('$id-$i'))])));
    await tester.pumpWidget(page(0));
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    final top = tester.getTopLeft(find.text('0-25')).dy;
    await tester.pumpWidget(page(1));
    await tester.pump(const Duration(milliseconds: 30));
    expect(tester.getTopLeft(find.text('0-25')).dy, top);
    await tester.pumpAndSettle();
    expect(find.text('0-25'), findsNothing);
  });

  testWidgets('OnceShown: nothing until its tab is in front, then it stays', (tester) async {
    Widget tab(bool on) => _app(TickerMode(enabled: on, child: OnceShown(builder: (_) => const Text('page'))));
    await tester.pumpWidget(tab(false));
    expect(find.text('page'), findsNothing);
    await tester.pumpWidget(tab(true));
    expect(find.text('page'), findsOneWidget);
    await tester.pumpWidget(tab(false));
    expect(find.text('page'), findsOneWidget);
  });

  testWidgets('ThemeFade: the old picture dissolves over a live app; none under Reduce Motion', (tester) async {
    var taps = 0;
    Widget app(String id, {bool reduce = false}) => MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ThemeFade(themeId: id, child: GestureDetector(onTap: () => taps++, child: const ColoredBox(color: Color(0xFF102030)))),
          ),
        );
    await tester.pumpWidget(app('a'));
    await tester.pumpWidget(app('b'));
    expect(find.byType(RawImage), findsOneWidget);
    // Rebuilding everything can take a long frame; the fade still starts from the old picture.
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.widget<RawImage>(find.byType(RawImage)).opacity!.value, 1);
    await tester.tapAt(const Offset(100, 100));
    expect(taps, 1);
    await tester.pumpAndSettle();
    expect(find.byType(RawImage), findsNothing);
    await tester.pumpWidget(app('c', reduce: true));
    expect(find.byType(RawImage), findsNothing);
  });

  testWidgets('claiming: the button turns into its mark without changing size at any moment', (tester) async {
    Widget button(bool claimed) => _app(ClaimButton(claimable: !claimed, claimed: claimed, onClaim: () async {}));
    await tester.pumpWidget(button(false));
    expect(tester.getSize(find.text('Claimed')).width, lessThan(tester.getSize(find.byType(ClaimButton)).width));
    final size = tester.getSize(find.byType(ClaimButton)), label = tester.getSize(find.text('Claim'));
    await tester.pumpWidget(button(true));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getSize(find.byType(ClaimButton)).width, size.width);
      final leaving = find.text('Claim');
      if (leaving.evaluate().isNotEmpty) expect(tester.getSize(leaving), label);
    }
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(ClaimButton)).width, size.width);
  });
}
