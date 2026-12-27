import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/ui/skeleton.dart';

void main() {
  testWidgets('a skeleton whose place on the screen cannot be computed (a turn in perspective) still paints', (tester) async {
    // The left edge of the box lies exactly where the perspective divides by zero.
    final turned = Matrix4.identity()..setEntry(3, 0, -1 / 50);
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: Transform(
          transform: turned,
          child: const Align(alignment: Alignment.topLeft, child: Padding(padding: EdgeInsets.only(left: 50), child: SkeletonBox(height: 40, width: 200))),
        ),
      ),
    ));
    final at = tester.renderObject<RenderBox>(find.byType(SkeletonBox)).localToGlobal(Offset.zero);
    expect(at.isFinite, isFalse, reason: 'the case this test is about');
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });
}
