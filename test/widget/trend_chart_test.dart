import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/ui/ui.dart';

Widget _app({bool reduce = false, List<TrendBand> bands = const []}) => MaterialApp(
      theme: buildAppTheme(),
      home: Builder(
        builder: (c) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: reduce),
          child: Scaffold(
            body: Column(children: [
              const SizedBox(height: 60, child: Center(child: Text('outside'))),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  height: 220,
                  child: TrendChart(
                    plotKey: const ValueKey('plot'),
                    tooltipKey: const ValueKey('tip'),
                    points: const [TrendPoint(0, 1), TrendPoint(5, 2), TrendPoint(10, 2.5), TrendPoint(20, 4)],
                    minY: 0,
                    maxY: 6,
                    spanX: 20,
                    bands: bands,
                    xTicks: const [TrendTick(0, 'start'), TrendTick(20, 'end')],
                    yTicks: const [TrendTick(2, '2'), TrendTick(4, '4')],
                    tooltipBuilder: (_, i) => Text('point $i'),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );

void main() {
  testWidgets('it draws itself once and stops; a tap selects the nearest point; outside dismisses', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle(); // the draw-in is finite
    final plot = tester.getRect(find.byKey(const ValueKey('plot')));
    expect(find.byKey(const ValueKey('tip')), findsNothing);

    await tester.tapAt(Offset(plot.right - 2, plot.center.dy));
    await tester.pumpAndSettle();
    expect(find.text('point 3'), findsOneWidget, reason: 'the far right selects the last point');
    final tip = tester.getRect(find.byKey(const ValueKey('tip')));
    expect(tip.right, lessThanOrEqualTo(plot.right + 0.5), reason: 'the tooltip stays inside the chart');

    await tester.tapAt(Offset(plot.left + 60, plot.center.dy));
    await tester.pumpAndSettle();
    expect(find.text('point 0'), findsOneWidget, reason: 'the far left selects the first point');
    expect(tester.getRect(find.byKey(const ValueKey('tip'))).left, greaterThanOrEqualTo(plot.left - 0.5));

    await tester.tap(find.byKey(const ValueKey('tip')), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tip')), findsOneWidget, reason: 'a tap on the tooltip keeps it');

    await tester.tap(find.text('outside'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('tip')), findsNothing);
  });

  testWidgets('a horizontal drag scrubs along the line, point by point', (tester) async {
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();
    final plot = tester.getRect(find.byKey(const ValueKey('plot')));
    final seen = <String>{};
    final g = await tester.startGesture(Offset(plot.left + 70, plot.center.dy));
    for (var x = plot.left + 70; x < plot.right; x += 12) {
      await g.moveTo(Offset(x, plot.center.dy));
      await tester.pump(const Duration(milliseconds: 16));
      for (var i = 0; i < 4; i++) {
        if (find.text('point $i').evaluate().isNotEmpty) seen.add('point $i');
      }
    }
    await g.up();
    await tester.pumpAndSettle();
    expect(seen, {'point 0', 'point 1', 'point 2', 'point 3'}, reason: 'every point was visited on the way');
    expect(find.text('point 3'), findsOneWidget, reason: 'the selection stays where the finger left');
  });

  testWidgets('labels stay inside the chart; band names replace the numeric ticks', (tester) async {
    await tester.pumpWidget(_app(bands: const [
      TrendBand(from: 0, to: 3, color: AppColors.warning, label: 'Silver'),
      TrendBand(from: 3, to: 6, color: AppColors.primary, label: 'Gold'),
    ]));
    await tester.pumpAndSettle();
    final plot = tester.getRect(find.byKey(const ValueKey('plot')));
    expect(find.text('Silver'), findsOneWidget);
    expect(find.text('Gold'), findsOneWidget);
    expect(find.text('2'), findsNothing);
    for (final label in ['Silver', 'Gold', 'start', 'end']) {
      final r = tester.getRect(find.text(label));
      expect(r.left, greaterThanOrEqualTo(plot.left - 0.5), reason: '$label is cut on the left');
      expect(r.right, lessThanOrEqualTo(plot.right + 0.5), reason: '$label is cut on the right');
    }
  });

  testWidgets('Reduce Motion: drawn at once', (tester) async {
    await tester.pumpWidget(_app(reduce: true));
    await tester.pump();
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'nothing is animating');
  });
}
