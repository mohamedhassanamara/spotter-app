import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/theme/app_theme.dart';
import 'package:spotter/features/cardio/domain/cardio_run.dart';
import 'package:spotter/features/cardio/domain/plan_models.dart';
import 'package:spotter/features/cardio/presentation/run_widgets.dart';

void main() {
  RunStep step(int seconds, int zone) => RunStep(kind: zone == 1 ? StepKind.warmup : StepKind.work, seconds: seconds, zone: zone, name: 'Part', low: 100 + zone * 10, high: 110 + zone * 10);

  testWidgets('the shape of a session draws for one part, for many, at every position and in no room at all', (tester) async {
    final sessions = [
      [step(1200, 2)],
      [step(300, 1), step(1080, 2), step(300, 1)],
      [step(600, 1), for (var i = 0; i < 12; i++) ...[step(30, 5), step(30, 1)], step(300, 1)],
    ];
    for (final steps in sessions) {
      final total = steps.fold(0, (a, s) => a + s.seconds);
      for (final (position, width) in [(null, 340.0), (0, 340.0), (total ~/ 2, 340.0), (total, 340.0), (total + 500, 340.0), (10, 24.0)]) {
        await tester.pumpWidget(MaterialApp(theme: buildAppTheme(), home: Center(child: SizedBox(width: width, child: SessionShape(steps: steps, position: position)))));
        expect(tester.takeException(), isNull, reason: '${steps.length} parts at $position');
      }
    }
    expect(find.bySemanticsLabel(RegExp('shape of the session, 26 parts')), findsOneWidget);
  });
}
