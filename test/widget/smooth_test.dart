// The shared motion pieces (lib/core/ui/smooth.dart, entrance.dart): nothing on first build, a real mid-animation state after a change,
// a change of mind continues from where it was, and Reduce Motion is the end state at once.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/core/ui/ui.dart';

const _half = Duration(milliseconds: 100); // half of Motion.quick

final _theme = buildAppTheme();

Widget _app(Widget child, {bool reduce = false, bool visible = true}) => MaterialApp(
      theme: _theme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduce),
        child: TickerMode(
          enabled: visible,
          child: Scaffold(body: Align(alignment: Alignment.topLeft, child: SizedBox(width: 300, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [child])))),
        ),
      ),
    );

Widget _box(String id, {double height = 40}) => SizedBox(key: ValueKey(id), height: height, child: Text(id));

void main() {
  double height(WidgetTester t, Type type) => t.getSize(find.byType(type)).height;

  group('Reveal', () {
    testWidgets('there from the start, opens and closes through every height in between', (tester) async {
      await tester.pumpWidget(_app(Reveal(child: _box('a'))));
      expect(height(tester, Reveal), 40, reason: 'the first build is not animated');
      await tester.pumpWidget(_app(const Reveal(child: null)));
      await tester.pump(_half);
      expect(height(tester, Reveal), inExclusiveRange(1, 39));
      expect(find.text('a'), findsOneWidget, reason: 'still there while it leaves');
      await tester.pumpAndSettle();
      expect(find.text('a'), findsNothing);
      expect(height(tester, Reveal), 0);
      await tester.pumpWidget(_app(Reveal(child: _box('a'))));
      expect(height(tester, Reveal), 0);
      await tester.pump(_half);
      expect(height(tester, Reveal), inExclusiveRange(1, 39));
      await tester.pumpAndSettle();
      expect(height(tester, Reveal), 40);
    });

    testWidgets('interrupted, it turns around from the height it had', (tester) async {
      await tester.pumpWidget(_app(Reveal(child: _box('a'))));
      await tester.pumpWidget(_app(const Reveal(child: null)));
      await tester.pump(_half);
      final mid = height(tester, Reveal);
      await tester.pumpWidget(_app(Reveal(child: _box('a'))));
      expect(height(tester, Reveal), closeTo(mid, 0.01));
      await tester.pump(const Duration(milliseconds: 16));
      expect(height(tester, Reveal), greaterThanOrEqualTo(mid));
      await tester.pumpAndSettle();
      expect(height(tester, Reveal), 40);
    });

    testWidgets('one closing while its twin opens: the heights add up at every moment', (tester) async {
      Widget pair(bool first) => _app(Column(mainAxisSize: MainAxisSize.min, children: [
            Reveal(child: first ? _box('a') : null),
            Reveal(child: first ? null : _box('b')),
            const Text('below'),
          ]));
      await tester.pumpWidget(pair(true));
      final y = tester.getTopLeft(find.text('below')).dy;
      await tester.pumpWidget(pair(false));
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(tester.getTopLeft(find.text('below')).dy, closeTo(y, 0.5));
      }
    });

    testWidgets('Reduce Motion: at once', (tester) async {
      await tester.pumpWidget(_app(Reveal(child: _box('a')), reduce: true));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(const Reveal(child: null), reduce: true));
      await tester.pump();
      expect(find.text('a'), findsNothing);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('Swap', () {
    testWidgets('both states during the cross-fade, the size in between, one at the end', (tester) async {
      await tester.pumpWidget(_app(Swap(id: 1, child: _box('a', height: 40))));
      await tester.pumpWidget(_app(Swap(id: 2, child: _box('b', height: 100))));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('a'), findsOneWidget);
      expect(find.text('b'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 60));
      expect(height(tester, Swap), inExclusiveRange(40, 100));
      await tester.pumpAndSettle();
      expect(find.text('a'), findsNothing);
      expect(height(tester, Swap), 100);
    });

    testWidgets('the same id updates in place; Reduce Motion swaps at once', (tester) async {
      await tester.pumpWidget(_app(const Swap(id: 1, child: Text('a'))));
      await tester.pumpWidget(_app(const Swap(id: 1, child: Text('b'))));
      expect(find.text('a'), findsNothing);
      await tester.pumpWidget(_app(const Swap(id: 1, child: Text('b')), reduce: true));
      await tester.pumpWidget(_app(const Swap(id: 2, child: Text('c')), reduce: true));
      await tester.pump();
      expect(find.text('b'), findsNothing);
      expect(find.text('c'), findsOneWidget);
    });
  });

  group('SmoothColumn', () {
    Widget column(List<String> ids, {bool reduce = false}) => _app(SmoothColumn(children: [for (final i in ids) _box(i)]), reduce: reduce);

    testWidgets('insert and remove: the rows below move through every place in between', (tester) async {
      await tester.pumpWidget(column(['a', 'c']));
      expect(tester.getTopLeft(find.text('c')).dy, 40);
      await tester.pumpWidget(column(['a', 'b', 'c']));
      await tester.pump(_half);
      expect(tester.getTopLeft(find.text('c')).dy, inExclusiveRange(41, 79));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('c')).dy, 80);
      await tester.pumpWidget(column(['b', 'c']));
      await tester.pump(_half);
      expect(find.text('a'), findsOneWidget);
      expect(tester.getTopLeft(find.text('b')).dy, inExclusiveRange(1, 39));
      await tester.pumpAndSettle();
      expect(find.text('a'), findsNothing);
      expect(tester.getTopLeft(find.text('b')).dy, 0);
    });

    testWidgets('undo while it is still closing: the same row, from the height it had', (tester) async {
      await tester.pumpWidget(column(['a', 'b']));
      final element = tester.element(find.text('a'));
      await tester.pumpWidget(column(['b']));
      await tester.pump(_half);
      final y = tester.getTopLeft(find.text('b')).dy;
      await tester.pumpWidget(column(['a', 'b']));
      expect(tester.getTopLeft(find.text('b')).dy, closeTo(y, 0.01));
      await tester.pumpAndSettle();
      expect(identical(tester.element(find.text('a')), element), isTrue, reason: 'it kept its state');
      expect(tester.getTopLeft(find.text('b')).dy, 40);
    });

    testWidgets('reorder: each row slides from its old place', (tester) async {
      await tester.pumpWidget(column(['a', 'b', 'c']));
      await tester.pumpWidget(column(['c', 'a', 'b']));
      expect(tester.getTopLeft(find.text('c')).dy, closeTo(80, 0.01));
      await tester.pump(const Duration(milliseconds: 125));
      expect(tester.getTopLeft(find.text('c')).dy, inExclusiveRange(5, 75));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('c')).dy, 0);
      expect(tester.getTopLeft(find.text('b')).dy, 80);
    });

    testWidgets('Reduce Motion: at once', (tester) async {
      await tester.pumpWidget(column(['a', 'b'], reduce: true));
      await tester.pumpAndSettle();
      await tester.pumpWidget(column(['b', 'c'], reduce: true));
      await tester.pump();
      expect(find.text('a'), findsNothing);
      expect(tester.getTopLeft(find.text('c')).dy, 40);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('RollingText', () {
    testWidgets('the text is the new one at once (for readers and tests), the digits roll', (tester) async {
      await tester.pumpWidget(_app(const RollingText('70 kg')));
      await tester.pumpAndSettle();
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(_app(const RollingText('72.5 kg')));
      expect(find.text('72.5 kg'), findsOneWidget);
      await tester.pump(_half);
      expect(tester.hasRunningAnimations, isTrue);
      expect(tester.takeException(), isNull);
      // Interrupted by a shorter text, then back.
      await tester.pumpWidget(_app(const RollingText('9 kg')));
      await tester.pump(_half);
      await tester.pumpWidget(_app(const RollingText('1,240 kg')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('1,240 kg'), findsOneWidget);
    });

    testWidgets('a change on a hidden screen plays when it comes back', (tester) async {
      await tester.pumpWidget(_app(const RollingText('5')));
      await tester.pumpWidget(_app(const RollingText('5'), visible: false));
      await tester.pumpWidget(_app(const RollingText('8'), visible: false));
      expect(find.text('5'), findsOneWidget);
      await tester.pumpWidget(_app(const RollingText('8')));
      expect(find.text('8'), findsOneWidget);
      expect(tester.hasRunningAnimations, isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('Reduce Motion: at once', (tester) async {
      await tester.pumpWidget(_app(const RollingText('5'), reduce: true));
      await tester.pumpAndSettle();
      await tester.pumpWidget(_app(const RollingText('8'), reduce: true));
      expect(find.text('8'), findsOneWidget);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  group('FollowValue', () {
    Widget bar(double v, {bool reduce = false, bool visible = true, double? from}) =>
        _app(FollowValue(value: v, from: from, builder: (_, x) => Text(x.toStringAsFixed(3))), reduce: reduce, visible: visible);
    double shown(WidgetTester t) => double.parse(t.widget<Text>(find.byType(Text)).data!);

    testWidgets('starts at its value, moves from the old one, is interrupted without a jump', (tester) async {
      await tester.pumpWidget(bar(0.6));
      expect(shown(tester), 0.6, reason: 'never from zero');
      await tester.pumpWidget(bar(1));
      expect(shown(tester), 0.6);
      await tester.pump(const Duration(milliseconds: 80));
      final mid = shown(tester);
      expect(mid, inExclusiveRange(0.6, 1));
      await tester.pumpWidget(bar(0.2));
      expect(shown(tester), closeTo(mid, 0.001));
      await tester.pumpAndSettle();
      expect(shown(tester), 0.2);
    });

    testWidgets('from: counts up when it appears; hidden: waits; Reduce Motion: the value', (tester) async {
      await tester.pumpWidget(bar(1, from: 0));
      expect(shown(tester), 0);
      await tester.pumpAndSettle();
      expect(shown(tester), 1);
      await tester.pumpWidget(bar(0.5, visible: false, from: 0));
      expect(shown(tester), 1);
      await tester.pumpWidget(bar(0.5, from: 0));
      await tester.pumpAndSettle();
      expect(shown(tester), 0.5);
      await tester.pumpWidget(bar(0.9, reduce: true, from: 0));
      expect(shown(tester), 0.9);
    });
  });

  testWidgets('SlidingMarks: the highlight slides from one row to the next and follows a change of mind', (tester) async {
    final keys = [GlobalKey(), GlobalKey(), GlobalKey()];
    Widget marks(int? i) => _app(SlidingMarks(
          marks: [SlidingMark(target: i == null ? null : keys[i], decoration: const BoxDecoration(color: Color(0xFFFF0000)))],
          child: Column(children: [for (final k in keys) SizedBox(key: k, height: 40, width: 300)]),
        ));
    final box = find.descendant(of: find.byType(SlidingMarks), matching: find.byType(Column));
    await tester.pumpWidget(marks(0));
    expect(find.byType(SlidingMarks), paints..rect(rect: const Rect.fromLTWH(0, 0, 300, 40)));
    await tester.pumpWidget(marks(1));
    await tester.pump(_half);
    expect(find.byType(SlidingMarks), isNot(paints..rect(rect: const Rect.fromLTWH(0, 40, 300, 40))));
    await tester.pumpWidget(marks(2));
    await tester.pumpAndSettle();
    expect(find.byType(SlidingMarks), paints..rect(rect: const Rect.fromLTWH(0, 80, 300, 40)));
    await tester.pumpWidget(marks(null));
    await tester.pumpAndSettle();
    expect(box, findsOneWidget);
    expect(find.byType(SlidingMarks), paintsNothing);
  });

  testWidgets('AnimatedDecoration: a border that grows never moves what is inside', (tester) async {
    Widget box(double border) => _app(AnimatedDecoration(duration: Motion.quick, decoration: BoxDecoration(border: Border.all(width: border)), child: _box('a')));
    await tester.pumpWidget(box(1));
    final at = tester.getRect(find.byKey(const ValueKey('a')));
    await tester.pumpWidget(box(4));
    await tester.pump(_half);
    expect(tester.getRect(find.byKey(const ValueKey('a'))), at);
    final mid = tester.widget<DecoratedBox>(find.descendant(of: find.byType(AnimatedDecoration), matching: find.byType(DecoratedBox))).decoration as BoxDecoration;
    expect(mid.border!.top.width, inExclusiveRange(1, 4));
    await tester.pumpAndSettle();
    expect(tester.getRect(find.byKey(const ValueKey('a'))), at);
  });

  testWidgets('sliding marks: the marked widget can be removed while the mark is on it', (tester) async {
    final key = GlobalKey();
    Widget page(bool there) => MaterialApp(
          home: SlidingMarks(
            marks: [SlidingMark(target: key, decoration: const BoxDecoration(color: Color(0xFF00FF00)))],
            child: Column(children: [
              if (there) SizedBox(key: key, width: 50, height: 20),
              const SizedBox(width: 50, height: 20),
            ]),
          ),
        );
    await tester.pumpWidget(page(true));
    await tester.pumpWidget(page(false));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(page(true));
    expect(tester.takeException(), isNull);
  });
}
