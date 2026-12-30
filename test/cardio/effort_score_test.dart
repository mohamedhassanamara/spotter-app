import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/features/cardio/domain/effort_score.dart';

/// The same numbers as testEffortComesFromTheHeartOrElseFromTheSteps on the Watch.
void main() {
  const steps = [(seconds: 60, zone: 1), (seconds: 180, zone: 2), (seconds: 60, zone: 1), (seconds: 60, zone: 1)];
  int? effort(List<double> zones, int minutes) =>
      cardioEffort(zoneSeconds: {for (final (i, m) in zones.indexed) if (m > 0) i + 1: m * 60}, steps: steps, seconds: minutes * 60);

  test('from the time in each zone, hard minutes weighing more', () {
    expect(effort([30, 0, 0, 0, 0], 30), 2);
    expect(effort([10, 20, 0, 0, 0], 30), 4);
    expect(effort([10, 0, 20, 0, 0], 30), 5);
    expect(effort([10, 12, 0, 16, 0], 38), 7, reason: 'four hard intervals with walks between');
    expect(effort([0, 17, 0, 0, 8], 25), 8);
    expect(effort([0, 0, 0, 0, 30], 30), 10);
    expect(effort([0, 80, 0, 0, 0], 80), 5, reason: 'long');
  });

  test('too little heart rate: from the steps that were done; nothing known, nothing said', () {
    expect(effort([0, 0, 0, 0, 0], 6), 2);
    expect(effort([0, 0, 0, 0, 2], 6), 2, reason: 'two minutes of six do not speak for the session');
    expect(effort([0, 0, 0, 0, 0], 0), isNull);
    expect(cardioEffort(zoneSeconds: const {}, steps: const [], seconds: 600), isNull);
  });
}
