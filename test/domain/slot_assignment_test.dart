// Which logged sets feed which slot of an exercise (e.g. Chest Press 2×4–6 and 1×20).
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/domain/history.dart';
import 'package:spotter/core/domain/muscles.dart';
import 'package:spotter/core/domain/training.dart';

HistExercise ex(int id, RepRange range, List<(int reps, RepRange? own)> sets) => HistExercise(
      id: id,
      exerciseId: 'chest_press',
      name: 'Chest Press',
      targets: MuscleTargets.empty,
      equipment: EquipmentKind.machineCable,
      range: range,
      targetSets: sets.length,
      suggestionKind: SuggestionKind.none,
      suggestedWeight: null,
      suggestedReps: null,
      notes: '',
      sets: [
        for (var i = 0; i < sets.length; i++)
          HistSet(id: id * 10 + i, set: LoggedSet(weight: 50, reps: sets[i].$1, rpe: 10), completedAt: null, targetRange: sets[i].$2),
      ],
    );

HistSession session(int id, DateTime at, HistExercise e, {required bool imported}) => HistSession(
      id: id,
      name: 'Upper',
      routineId: null,
      startedAt: at,
      endedAt: at,
      notes: '',
      readinessScore: null,
      readinessBand: null,
      xpEarned: 0,
      exercises: [e],
      imported: imported,
    );

void main() {
  const heavy = RepRange(4, 6), high = RepRange(20, 20);

  test('sets with their own stored range go to that slot, whatever their reps', () {
    final h = TrainingHistory([
      session(1, DateTime(2026, 5, 1), ex(1, heavy, [(5, heavy), (4, heavy), (13, high)]), imported: true),
    ]);
    final heavyLogs = h.logsForRange('chest_press', heavy);
    expect(heavyLogs.single.workingSets.map((s) => s.reps), [5, 4]);
    // A 20-rep slot that was failed at 13 is still that slot's set (a miss, not a wrong slot).
    expect(h.logsForRange('chest_press', high).single.workingSets.map((s) => s.reps), [13]);
  });

  test('an import without a note scheme is assigned by reps: 20 reps never feeds the 4–6 slot', () {
    final h = TrainingHistory([
      session(1, DateTime(2026, 5, 1), ex(1, const RepRange(5, 20), [(5, null), (5, null), (20, null)]), imported: true),
    ]);
    expect(h.logsForRange('chest_press', heavy).single.workingSets.map((s) => s.reps), [5, 5]);
    expect(h.logsForRange('chest_press', high).single.workingSets.map((s) => s.reps), [20]);
    expect(h.hasLogsAtRange('chest_press', heavy), isTrue);
    expect(h.hasLogsAtRange('chest_press', const RepRange(10, 12)), isFalse, reason: '5 reps is 50 % below 10–12 and 20 is 67 % above it');
  });

  test('reps far from every slot belong to none of them (history falls back, so the engine re-anchors)', () {
    final h = TrainingHistory([
      session(1, DateTime(2026, 5, 1), ex(1, const RepRange(10, 10), [(10, null), (10, null)]), imported: true),
    ]);
    expect(h.hasLogsAtRange('chest_press', heavy), isFalse);
    expect(h.hasLogsAtRange('chest_press', high), isFalse);
  });

  test('another slot that fits the reps better takes the set', () {
    final h = TrainingHistory([
      session(1, DateTime(2026, 5, 1), ex(1, const RepRange(7, 7), [(7, null)]), imported: true),
    ]);
    expect(h.hasLogsAtRange('chest_press', heavy), isTrue);
    expect(h.hasLogsAtRange('chest_press', heavy, slots: [const RepRange(6, 8)]), isFalse);
  });

  test('a session logged in the app keeps its row range for sets without their own (ad-hoc exercises)', () {
    final h = TrainingHistory([
      session(1, DateTime(2026, 5, 1), ex(1, const RepRange(6, 10), [(15, null)]), imported: false),
    ]);
    expect(h.hasLogsAtRange('chest_press', const RepRange(6, 10)), isTrue);
  });
}
