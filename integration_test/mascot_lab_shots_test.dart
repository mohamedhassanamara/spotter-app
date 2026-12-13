import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/companion/rig/mascot_pose.dart';
import 'package:spotter/router.dart';

import 'harness.dart';

/// The Mascot lab (Settings → Debug): each concept's stage, every state and the 32 pt row. Shots: `concept-NAME-1/2`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Mascot lab renders every concept in every state', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(Routes.debug);
    await h.tap(find.byKey(const ValueKey('mascot-lab-tile')));
    await h.waitFor(find.byKey(const ValueKey('mascot-lab')), scroll: false);
    final list = find.byKey(const ValueKey('mascot-lab'));
    for (final c in MascotConcept.values) {
      await tester.drag(list, const Offset(0, 3000));
      await h.settle(4);
      await h.tap(find.byKey(ValueKey('concept-${c.name}')));
      await h.tap(find.byKey(const ValueKey('state-hyped')));
      await h.settle(6);
      await h.shot('concept-${c.name}-1');
      await tester.drag(list, const Offset(0, -440));
      await h.settle(4);
      for (final s in MascotState.values) {
        expect(find.byKey(ValueKey('mascot-state-${s.name}')), findsOneWidget, reason: '${c.name} ${s.name}');
      }
      await h.shot('concept-${c.name}-2');
    }
    await tester.drag(list, const Offset(0, -2000));
    await h.settle(4);
    await h.shot('concept-side-by-side');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
