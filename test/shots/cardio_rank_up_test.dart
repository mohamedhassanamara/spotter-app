import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_live.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/cardio/domain/cardio_run.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/vo2_norms.dart';
import 'package:spotter/features/readiness/domain/metrics_aggregator.dart' show TimedValue;
import 'package:spotter/router.dart';

import '../shots/app_driver.dart';
import '../support/fake_cardio.dart';

/// A cardio rank-up is seen, whenever the VO2 max behind it reaches Health: in the whole app, from the end of the session on.
void main() {
  final start = DateTime(2026, 10, 14, 18);
  TimedValue vo2(DateTime at, double v) => TimedValue(at, at, v);
  final moment = find.byKey(const ValueKey('engine-rankup'));

  Future<(AppDriver, List<TimedValue>, Future<int> Function())> open(WidgetTester tester, String name) async {
    var now = start;
    final readings = [vo2(start.subtract(const Duration(days: 9)), 38)];
    final d = await AppDriver.open(
      tester,
      name,
      clock: () => now,
      seed: (db, _) => db.putSetting(SettingsModel.kHealthRequested, 'true'),
      overrides: [cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource(profileValue: CardioProfile(dateOfBirth: DateTime(1996), sex: BiologicalSex.male), vo2Samples: readings))],
    );
    expect(moment, findsNothing, reason: 'a first rank is not a rank-up');
    Future<int> run() async {
      final runner = ProviderScope.containerOf(rootNavigatorKey.currentContext!).read(cardioRunnerProvider);
      // Started here and finished by letting time pass: waiting for it would stop the clock it needs.
      int? id;
      runner.start(easySession(30, CardioModality.outdoorRun)).then((r) {
        now = now.add(const Duration(minutes: 30));
        return runner.finish(r.id);
      }).then((v) => id = v);
      await d.settle();
      return id!;
    }

    return (d, readings, run);
  }

  Future<void> toResult(AppDriver d, int id) async {
    await d.push(Routes.cardioResult(id), 50);
    expect(find.byKey(const ValueKey('result-effort-value')), findsOneWidget);
  }

  testWidgets('there at the end: it plays in the show, once', (tester) async {
    final (d, readings, run) = await open(tester, 'rankup');
    readings.add(vo2(start.add(const Duration(minutes: 29)), 50));
    await toResult(d, await run());
    await d.shot('result');
    await d.tap(const ValueKey('result-continue'), 40);
    expect(moment, findsOneWidget);
    await d.shot('moment');
    await d.tap(const ValueKey('rankup-continue'));
    expect(moment, findsNothing);
    await d.go(Routes.home);
    await d.go(Routes.cardio);
    expect(moment, findsNothing);
    await d.close();
  });

  testWidgets('it comes while the result is looked at', (tester) async {
    final (d, readings, run) = await open(tester, 'late');
    await toResult(d, await run());
    readings.add(vo2(start.add(const Duration(minutes: 31)), 50));
    await d.settle(300);
    await d.tap(const ValueKey('result-continue'), 40);
    expect(moment, findsOneWidget);
    await d.close();
  });

  testWidgets('it comes when all is over: the next visit to Home shows it, once', (tester) async {
    final (d, readings, run) = await open(tester, 'later');
    await run();
    await d.go(Routes.cardio);
    readings.add(vo2(start.add(const Duration(hours: 2)), 50));
    await d.go(Routes.home, 45);
    expect(moment, findsOneWidget);
    await d.tap(const ValueKey('rankup-continue'));
    expect(moment, findsNothing);
    await d.go(Routes.cardio);
    await d.go(Routes.home);
    expect(moment, findsNothing);
    await d.close();
  });
}
