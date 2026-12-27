import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/router.dart';

import 'harness.dart';

/// Renders every Engine form (the debug gallery) and checks each one paints.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('All seven Engine orbs render, with their orbit rings', (tester) async {
    final h = AppHarness(tester);
    await h.launchFresh();
    await h.onboard();
    GoRouter.of(tester.element(find.byType(Scaffold).first)).go(Routes.engineGallery);
    await h.waitFor(find.byKey(const ValueKey('engine-gallery')), reason: 'engine gallery', scroll: false);
    for (final t in ['spark', 'ember', 'flame', 'blaze', 'inferno', 'nova', 'supernova']) {
      expect(find.byKey(ValueKey('orb-$t')), findsOneWidget, reason: t);
    }
    await h.shot('engine-gallery-1');
    await tester.drag(find.byType(ListView).first, const Offset(0, -600));
    await h.shot('engine-gallery-2');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
