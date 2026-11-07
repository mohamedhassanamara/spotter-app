import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';

import 'harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Settings → Cardio: zones from Health, editable max HR, bike offset', (tester) async {
    final h = AppHarness(tester);
    final now = DateTime.now();
    final fake = FakeCardioHealthSource(
      profileValue: CardioProfile(dateOfBirth: DateTime(now.year - 40, 1, 1), sex: BiologicalSex.male),
      vo2: 42,
      rhr: 60,
    );
    await h.launchFresh(overrides: [cardioHealthSourceProvider.overrideWithValue(fake)]);
    await h.onboard();
    await h.tap(find.byIcon(Icons.settings_outlined).first, reason: 'open settings');
    await h.waitFor(find.byKey(const ValueKey('cardio-max-hr')), reason: 'cardio card');

    // Age 40, no workouts: Tanaka 180. Zones for RHR ~60 (±0.4 jitter in the fake).
    expect(find.text('180 bpm'), findsOneWidget);
    expect(find.textContaining('Age estimate'), findsOneWidget);
    final z2 = (tester.widget(find.byKey(const ValueKey('zone-run-2'))) as Text).data!;
    final bikeZ2 = (tester.widget(find.byKey(const ValueKey('zone-bike-2'))) as Text).data!;
    int low(String s) => int.parse(s.split('–').first);
    expect(low(z2) - low(bikeZ2), 7, reason: 'bike zones sit 7 bpm lower by default');
    await h.shot('cardio-settings');

    // Edit the max HR.
    await h.tap(find.byKey(const ValueKey('cardio-max-hr')));
    await tester.enterText(find.byKey(const ValueKey('max-hr-field')), '190');
    await h.tap(find.byKey(const ValueKey('max-hr-save')));
    await h.waitFor(find.text('190 bpm'), reason: 'edited max HR');
    expect(find.textContaining('Set by you'), findsOneWidget);
    final z2After = (tester.widget(find.byKey(const ValueKey('zone-run-2'))) as Text).data!;
    expect(low(z2After), greaterThan(low(z2)), reason: 'a higher max HR raises the zone bounds');

    // Bike offset.
    await h.tap(find.byKey(const ValueKey('bike-offset-plus')));
    await h.tap(find.byKey(const ValueKey('bike-offset-plus')));
    expect(find.byKey(const ValueKey('bike-offset-value')), findsOneWidget);
    expect((tester.widget(find.byKey(const ValueKey('bike-offset-value'))) as Text).data, '9 bpm');

    // Back to automatic.
    await h.tap(find.byKey(const ValueKey('cardio-max-hr')));
    await h.tap(find.text('Use automatic'));
    await h.waitFor(find.text('180 bpm'), reason: 'automatic again');
    await h.expectNoLoggedErrors();
    await h.dispose();
  });
}
