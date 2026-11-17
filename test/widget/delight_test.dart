import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/ui/ui.dart';

Widget _app(Widget child, {bool reduce = false}) => MaterialApp(
      theme: buildAppTheme(),
      home: Builder(builder: (c) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: reduce), child: Scaffold(body: Center(child: child)))),
    );

double _scaleOf(WidgetTester tester, Finder of) => tester.widget<AnimatedScale>(find.ancestor(of: of, matching: find.byType(AnimatedScale)).first).scale;

void main() {
  testWidgets('a press always shows, even on the quickest tap, and the tap still fires once', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(Pressable(onTap: () => taps++, child: const SizedBox(width: 100, height: 50, child: Text('go')))));
    await tester.tap(find.text('go')); // down and up in the same frame
    await tester.pump();
    expect(taps, 1);
    expect(_scaleOf(tester, find.text('go')), lessThan(1), reason: 'still pressed: the press is held long enough to be seen');
    await tester.pump(Motion.press + const Duration(milliseconds: 20));
    expect(_scaleOf(tester, find.text('go')), 1, reason: 'then it lets go');
    await tester.pumpAndSettle();
  });

  testWidgets('Reduce Motion: a press does not scale', (tester) async {
    await tester.pumpWidget(_app(Pressable(onTap: () {}, child: const SizedBox(width: 100, height: 50, child: Text('go'))), reduce: true));
    final g = await tester.startGesture(tester.getCenter(find.text('go')));
    await tester.pump();
    expect(_scaleOf(tester, find.text('go')), 1);
    await g.up();
    await tester.pumpAndSettle();
  });

  testWidgets('SExpand: closed content is not in the tree; while closing it is the same child; Reduce Motion is instant', (tester) async {
    Widget box(bool open, {bool reduce = false}) => _app(Column(mainAxisSize: MainAxisSize.min, children: [SExpand(open: open, child: const SizedBox(height: 80, child: Text('details')))]), reduce: reduce);
    await tester.pumpWidget(box(false));
    expect(find.text('details'), findsNothing);

    await tester.pumpWidget(box(true));
    await tester.pump(const Duration(milliseconds: 100));
    final mid = tester.getSize(find.byType(SExpand)).height;
    expect(mid, inExclusiveRange(0, 80), reason: 'opening: the height is on its way');
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(SExpand)).height, 80);

    await tester.pumpWidget(box(false));
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('details'), findsOneWidget, reason: 'still there while it closes');
    await tester.pumpAndSettle();
    expect(find.text('details'), findsNothing);

    await tester.pumpWidget(box(true, reduce: true));
    await tester.pump();
    expect(tester.getSize(find.byType(SExpand)).height, 80, reason: 'no animation under Reduce Motion');
  });

  testWidgets('one-shot entrances end on the plain child and never loop', (tester) async {
    await tester.pumpWidget(_app(const Column(mainAxisSize: MainAxisSize.min, children: [
      PopIn(child: Text('pop')),
      FadeUp(delay: Duration(milliseconds: 100), child: Text('fade')),
      Burst(playOnBuild: true, child: Text('burst')),
      Shine(child: Text('shine')),
    ])));
    await tester.pump(const Duration(milliseconds: 50));
    final early = tester.widget<Opacity>(find.ancestor(of: find.text('fade'), matching: find.byType(Opacity)).first).opacity;
    expect(early, 0, reason: 'held back by its delay');
    await tester.pumpAndSettle(); // would time out if anything looped
    expect(tester.widget<Opacity>(find.ancestor(of: find.text('fade'), matching: find.byType(Opacity)).first).opacity, 1);
    expect(tester.widget<Opacity>(find.ancestor(of: find.text('pop'), matching: find.byType(Opacity)).first).opacity, 1);
  });

  testWidgets('Reduce Motion: entrances are simply their child', (tester) async {
    await tester.pumpWidget(_app(const Column(mainAxisSize: MainAxisSize.min, children: [PopIn(child: Text('pop')), FadeUp(child: Text('fade'))]), reduce: true));
    expect(find.ancestor(of: find.text('pop'), matching: find.byType(Opacity)), findsNothing);
    expect(find.ancestor(of: find.text('fade'), matching: find.byType(Opacity)), findsNothing);
  });

  testWidgets('Bump: nothing on first build, a bump when the trigger changes, back to rest', (tester) async {
    double scale() => tester.widget<Transform>(find.ancestor(of: find.text('n'), matching: find.byType(Transform)).first).transform.getMaxScaleOnAxis();
    await tester.pumpWidget(_app(const Bump(trigger: 1, child: Text('n'))));
    expect(scale(), 1);
    await tester.pumpWidget(_app(const Bump(trigger: 2, child: Text('n'))));
    await tester.pump(const Duration(milliseconds: 16));
    expect(scale(), greaterThan(1));
    await tester.pumpAndSettle();
    expect(scale(), closeTo(1, 0.001));
  });

  testWidgets('Tilt: a long press picks the child up and it leans; letting go brings it back flat; a tap underneath still works', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_app(GestureDetector(onTap: () => taps++, child: const Tilt(child: SizedBox(width: 120, height: 120, child: ColoredBox(color: AppColors.primary, child: Text('badge')))))));
    Matrix4 m() => tester.widget<Transform>(find.descendant(of: find.byType(Tilt), matching: find.byType(Transform)).first).transform;
    double lean() => m().entry(0, 2).abs() + m().entry(1, 2).abs();
    expect(lean(), 0, reason: 'flat at rest');

    await tester.tap(find.text('badge'));
    expect(taps, 1, reason: 'a tap goes through to what is underneath');

    final g = await tester.startGesture(tester.getTopLeft(find.text('badge')) + const Offset(10, 10));
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 200));
    expect(lean(), greaterThan(0.05), reason: 'leaning toward the finger');
    await g.up();
    await tester.pumpAndSettle();
    expect(m().getMaxScaleOnAxis(), closeTo(1, 0.01));
    expect(lean(), lessThan(0.01), reason: 'flat again');
  });

  testWidgets('Reduce Motion: Tilt is just its child', (tester) async {
    await tester.pumpWidget(_app(const Tilt(child: Text('badge')), reduce: true));
    expect(find.descendant(of: find.byType(Tilt), matching: find.byType(Transform)), findsNothing);
  });
}
