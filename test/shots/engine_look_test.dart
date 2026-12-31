import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart' show BiologicalSex;

import '../support/demo_data.dart';
import '../support/fake_cardio.dart';
import 'app_driver.dart';

/// The Engine's chart on two phones: a climb, Supernova (one long step, no next level) and a single flat week. Pictures only with
/// LOOK=<folder>.
void main() {
  final now = DateTime(2026, 12, 9, 17, 41);
  // Weekly readings, oldest first.
  List<TimedValue> weekly(List<double> vo2) => [
        for (final (i, v) in vo2.indexed) TimedValue(now.subtract(Duration(days: 7 * (vo2.length - 1 - i))), now.subtract(Duration(days: 7 * (vo2.length - 1 - i))), v),
      ];
  final lines = {
    'climb': weekly([41, 41.4, 42, 41.8, 42.6, 43.1, 43.9, 44.2, 44, 45.1, 46, 46.4, 47.2, 47.9, 48.3, 49]),
    'supernova': weekly([57, 58, 59.5, 61, 62, 63.5, 65]),
    'flat': weekly([44, 44]),
  };
  for (final (phone, text) in const [('17pro', 1.0), ('se', 1.3)]) {
    for (final MapEntry(key: name, value: samples) in lines.entries) {
      testWidgets('Engine chart, $name, on $phone at text $text', (t) async {
        final d = await AppDriver.open(
          t,
          'e-$name-$phone',
          phone: phone,
          text: text,
          at: now,
          seed: (db, at) => fillDemo(db, at: at),
          overrides: [
            cardioHealthSourceProvider.overrideWithValue(
              FakeCardioHealthSource(vo2: samples.last.value, vo2Samples: samples, profileValue: CardioProfile(dateOfBirth: DateTime(1995, 5, 4), sex: BiologicalSex.male)),
            ),
          ],
        );
        await d.go('/cardio/engine', 40);
        await t.scrollUntilVisible(find.byKey(const ValueKey('engine-range')), 300, scrollable: find.byType(Scrollable).hitTestable().last);
        await t.ensureVisible(find.byKey(const ValueKey('engine-history')));
        await d.settle(20);
        expect(find.byKey(const ValueKey('engine-plot')), findsOneWidget);
        await d.shot('all');
        if (name == 'climb') {
          await d.tap(const ValueKey('engine-range'));
          await d.tap(const ValueKey('engine-range-month'), 30);
          expect(find.byKey(const ValueKey('engine-plot')), findsOneWidget);
          await d.shot('month');
          await t.tap(find.byKey(const ValueKey('engine-plot')));
          await d.settle(6);
          expect(find.byKey(const ValueKey('engine-tooltip')), findsOneWidget);
          await d.shot('reading');
        }
        await d.close();
      });
    }
  }
}
