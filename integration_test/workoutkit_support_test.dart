import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:spotter/features/cardio/data/workoutkit_service.dart';
import 'package:spotter/features/cardio/domain/modality.dart';
import 'package:spotter/features/cardio/domain/plan_generator.dart';
import 'package:spotter/features/cardio/domain/questionnaire.dart';
import 'package:spotter/features/cardio/domain/cardio_goal.dart';
import 'package:spotter/features/cardio/domain/starting_level.dart';
import 'package:spotter/features/cardio/domain/zones.dart';

/// Asks the system itself which activity types WorkoutKit custom workouts (and their heart-rate alerts) support, and tries the
/// whole path (authorize, build, schedule) once. On a simulator there is no paired Watch: scheduling is expected to fail there.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('WorkoutKit support table, as reported by this OS', (tester) async {
    final kit = WorkoutKitService();
    final rows = (await tester.runAsync(kit.support))!;
    expect(rows, isNotEmpty, reason: 'the native bridge answers');
    final out = [
      for (final r in rows) {'name': r.name, 'location': r.location, 'customWorkout': r.customWorkout, 'heartRateZoneAlert': r.heartRateZoneAlert, 'heartRateRangeAlert': r.heartRateRangeAlert},
    ];
    for (final r in out) {
      debugPrint('WKSUPPORT ${jsonEncode(r)}');
    }
    const hostDir = String.fromEnvironment('SHOTS_DIR');
    if (hostDir.isNotEmpty) {
      Directory(hostDir).createSync(recursive: true);
      File('$hostDir/workoutkit_support.json').writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
    }

    // The machines the app uses: each must map to a supported custom-workout activity.
    final byName = {for (final r in rows) r.name: r};
    for (final n in ['Outdoor run', 'Treadmill (indoor run)', 'Indoor bike', 'Elliptical']) {
      expect(byName[n]!.customWorkout, isTrue, reason: n);
    }

    // The payload for a real session builds, and the authorize / schedule calls answer (not crash).
    final plan = generatePlan(PlanInput(
      questionnaire: const Questionnaire(raceGoal: RaceGoal.r5k, runAbility: RunAbility.none, equipment: Equipment(outdoor: true)),
      level: 3,
      start: DateTime(2026, 11, 9),
    ));
    final session = plan.weeks.first.sessions.first;
    final zones = HrZones.compute(restingHr: 60, maxHr: 185);
    final payload = WorkoutKitService.payload(session, zones, DateTime(2026, 11, 9, 8));
    expect(payload['activity'], 'running');
    expect((payload['blocks']! as List).isNotEmpty, isTrue);
    final auth = await tester.runAsync(kit.authorize);
    debugPrint('WKAUTH $auth');
    final scheduled = await tester.runAsync(() => kit.schedule(session, zones, DateTime(2026, 11, 9, 8)));
    debugPrint('WKSCHEDULE $scheduled');
    expect(WorkoutKitService.activityFor(CardioModality.stairMachine), 'stairs');
  });
}
