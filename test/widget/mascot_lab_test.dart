import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/ui/ui.dart';
import 'package:spotter/features/companion/presentation/mascot_lab_screen.dart';
import 'package:spotter/features/companion/rig/mascot_painter.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/features/companion/rig/mascot_view.dart';

Widget _app(Widget child, {bool reduce = false, double width = 375}) => MaterialApp(
      theme: buildAppTheme(),
      home: Builder(
        builder: (c) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: reduce, size: Size(width, 812)),
          child: child,
        ),
      ),
    );

void main() {
  setUp(() => MascotView.debugForceAnimate = true);
  tearDown(() => MascotView.debugForceAnimate = false);

  testWidgets('the Mascot lab renders every state of every concept, and the stage switches state', (tester) async {
    tester.view.physicalSize = const Size(375 * 3, 812 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    for (final c in MascotConcept.values) {
      await tester.pumpWidget(_app(MascotLabScreen(key: ValueKey(c), initialConcept: c)));
      await tester.pump(const Duration(milliseconds: 100));
      for (final s in MascotState.values) {
        await tester.scrollUntilVisible(find.byKey(ValueKey('mascot-state-${s.name}')), 200, scrollable: find.byType(Scrollable).first);
        expect(find.byKey(ValueKey('mascot-state-${s.name}')), findsOneWidget, reason: '${c.name} ${s.name}');
      }
      expect(tester.takeException(), isNull);
    }
    await tester.pumpWidget(_app(const MascotLabScreen()));
    for (final s in MascotState.values) {
      await tester.tap(find.byKey(ValueKey('state-${s.name}')));
      await tester.pump(const Duration(milliseconds: 200)); // mid-blend
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull, reason: s.name);
    }
    await tester.pumpWidget(const SizedBox()); // stop the tickers
  });

  testWidgets('Reduce Motion: the mascot holds its key pose (no ticking)', (tester) async {
    await tester.pumpWidget(_app(const Center(child: MascotView(concept: MascotConcept.blob, state: MascotState.hyped)), reduce: true));
    final pose1 = (tester.widget<CustomPaint>(find.descendant(of: find.byType(MascotView), matching: find.byType(CustomPaint))).painter! as MascotPainter).pose;
    await tester.pump(const Duration(seconds: 1));
    final pose2 = (tester.widget<CustomPaint>(find.descendant(of: find.byType(MascotView), matching: find.byType(CustomPaint))).painter! as MascotPainter).pose;
    expect(identical(pose1, pose2) || pose1.lift == pose2.lift, isTrue);
    expect(pose2.lift, MascotPose.of(MascotState.hyped).lift);
  });

  test('poses blend: halfway between two states lies between them', () {
    final a = MascotPose.of(MascotState.idle), b = MascotPose.of(MascotState.pr);
    final m = MascotPose.lerp(a, b, 0.5);
    expect(m.smile, closeTo((a.smile + b.smile) / 2, 1e-9));
    expect(m.handL, Offset.lerp(a.handL, b.handL, 0.5));
    expect(MascotPose.lerp(a, b, 1).effect, b.effect);
  });
}
