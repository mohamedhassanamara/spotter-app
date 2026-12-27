import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import 'harness.dart';

import '../test/support/fake_cardio.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Tabs: Home · Train · Cardio · Progress · Profile; Library lives inside Train', (tester) async {
    final h = AppHarness(tester);
    final fake = FakeCardioHealthSource(
      profileValue: CardioProfile(dateOfBirth: DateTime(DateTime.now().year - 30, 1, 1), sex: BiologicalSex.male),
      vo2: 45,
      rhr: 60,
    );
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake)]);
    await h.onboard();
    for (final label in ['Home', 'Train', 'Cardio', 'Progress', 'Profile']) {
      expect(find.descendant(of: find.byKey(const ValueKey('floating-tab-bar')), matching: find.text(label)), findsOneWidget, reason: label);
    }
    expect(find.descendant(of: find.byKey(const ValueKey('floating-tab-bar')), matching: find.text('Library')), findsNothing);

    // Library inside Train, with search.
    await h.tap(find.byKey(const ValueKey('tab-train')));
    expect(find.byKey(const ValueKey('train-seg-routines')), findsOneWidget);
    await h.tap(find.byKey(const ValueKey('train-seg-library')));
    await h.waitFor(find.byType(TextField), reason: 'library search');
    await h.tap(find.byKey(const ValueKey('train-seg-routines')));
    await h.waitFor(find.text('Routines').last, reason: 'routines again');

    // The Cardio tab: the plan, the Engine, the Fitness snapshot, the sessions.
    await h.tap(find.byKey(const ValueKey('tab-cardio')));
    await h.waitFor(find.byKey(const ValueKey('cardio-no-plan')), reason: 'the way to a plan');
    await h.waitFor(find.byKey(const ValueKey('cardio-quick')), reason: 'an easy session');
    await h.waitFor(find.byKey(const ValueKey('cardio-engine')), reason: 'Engine');
    await h.waitFor(find.byKey(const ValueKey('cardio-numbers')), reason: 'the way to the fitness numbers');
    await h.waitFor(find.byKey(const ValueKey('cardio-empty')), reason: 'no sessions yet');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
