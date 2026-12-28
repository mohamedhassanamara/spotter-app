import 'dart:convert';

import '../../../core/db/database.dart';
import '../../../core/domain/training.dart';
import '../../program/data/program_repository.dart' show decodeSlots;
import '../../program/domain/program.dart';

/// What one working set asks for: its reps and how many to leave in the tank (0 = to failure).
class PlannedSet {
  const PlannedSet(this.min, this.max, this.rir) : assert(min <= max);
  final int min, max, rir;

  RepRange get range => RepRange(min, max);

  PlannedSet copyWith({int? min, int? max, int? rir}) => PlannedSet(min ?? this.min, max ?? this.max, rir ?? this.rir);

  @override
  bool operator ==(Object other) => other is PlannedSet && other.min == min && other.max == max && other.rir == rir;

  @override
  int get hashCode => Object.hash(min, max, rir);

  @override
  String toString() => '$range @$rir';

  static String encodeAll(List<PlannedSet> sets) => jsonEncode([for (final s in sets) [s.min, s.max, s.rir]]);

  static List<PlannedSet>? decodeAll(String? raw) {
    if (raw == null) return null;
    final out = [for (final s in (jsonDecode(raw) as List<dynamic>).cast<List<dynamic>>()) PlannedSet((s[0] as num).toInt(), (s[1] as num).toInt(), (s[2] as num).toInt())];
    return out.isEmpty ? null : out;
  }
}

/// Library ids of the exercises that may stand in for a routine's exercise, in order of preference.
List<String> decodeAlternatives(String? raw) => raw == null ? const [] : (jsonDecode(raw) as List<dynamic>).cast<String>();

String? encodeAlternatives(List<String> ids) => ids.isEmpty ? null : jsonEncode(ids);

/// Consecutive sets with the same reps, as the coach plans them: two heavy ones, then the one of 20.
List<List<PlannedSet>> groupTargets(List<PlannedSet> sets) {
  final out = <List<PlannedSet>>[];
  for (final s in sets) {
    if (out.isEmpty || out.last.first.range != s.range) out.add([]);
    out.last.add(s);
  }
  return out;
}

/// [targets] as the prescriptions the session builder works with; every run of equal reps is its own slot.
List<SetPrescription> prescriptionsOf(List<PlannedSet> targets) => [
      for (final (i, g) in groupTargets(targets).indexed)
        for (final s in g) SetPrescription(slotId: 'sets_$i', repRange: s.range, targetRir: s.rir, restSeconds: null, rir0AttemptFailure: true),
    ];

/// What a routine row asks for, wherever it is written: its own sets, the program slots of an older routine, or one range for all.
({List<PlannedSet> sets, int warmups}) routineTargets(RoutineExercise row, Program? program, {bool compound = false}) {
  final own = PlannedSet.decodeAll(row.setTargets);
  if (own != null) return (sets: own, warmups: row.warmupSets ?? 0);
  final slots = decodeSlots(row.programSlots);
  final first = [for (final id in slots) ?program?.slot(id)].firstOrNull;
  if (first != null) {
    final override = rangeOfOverride(row);
    return (
      sets: [
        for (final p in prescribeSets(program: program!, slotIds: slots, sets: row.targetSets))
          PlannedSet((override ?? p.repRange).min, (override ?? p.repRange).max, p.targetRir ?? row.targetRir),
      ],
      warmups: row.warmupSets ?? warmupCountFor(first, firstOfDay: row.position == 0, compound: compound),
    );
  }
  return (sets: List.filled(row.targetSets, PlannedSet(row.repMin, row.repMax, row.targetRir)), warmups: row.warmupSets ?? 0);
}

RepRange? rangeOfOverride(RoutineExercise row) =>
    row.overrideRepMin == null || row.overrideRepMax == null ? null : RepRange(row.overrideRepMin!, row.overrideRepMax!);
