import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/domain/dates.dart';
import '../../../core/providers.dart';
import '../../recovery/domain/recovery.dart';
import '../domain/adaptation.dart';
import '../domain/level_learning.dart';
import '../domain/plan_models.dart';
import 'cardio_session_repository.dart';

final cardioSessionRepositoryProvider = Provider((ref) => CardioSessionRepository(ref.watch(databaseProvider)));

final finishedCardioRecordsProvider = StreamProvider<List<CardioRecord>>((ref) => ref.watch(cardioSessionRepositoryProvider).watchFinished());

final activeCardioProvider = StreamProvider<CardioRecord?>((ref) => ref.watch(cardioSessionRepositoryProvider).watchActive());

/// Finished sessions in the shape the adaptation rules read (oldest first).
final finishedCardioProvider = Provider.autoDispose<List<FinishedCardio>>((ref) {
  final rows = ref.watch(finishedCardioRecordsProvider).value ?? const [];
  return [
    for (final r in rows)
      FinishedCardio(
        planKey: r.row.planKey ?? 'adhoc-${r.row.id}',
        week: r.row.week ?? 0,
        date: r.row.endedAt ?? r.row.startedAt,
        type: r.planned.type,
        modality: r.modality,
        completionPct: r.row.completionPct ?? 100,
        ladderStep: r.row.ladderStep,
        rating: r.rating,
        timeInZonePct: r.row.timeInZonePct,
        aboveZonePct: r.row.aboveZonePct,
        load: r.row.load ?? r.row.plannedLoad,
        isGoalEvent: r.row.isGoalEvent,
        intensity: r.intensity,
      ),
  ];
});

/// plan key → the day it was done.
final completedKeysProvider = Provider.autoDispose<Map<String, DateTime>>((ref) {
  final rows = ref.watch(finishedCardioRecordsProvider).value ?? const [];
  return {
    for (final r in rows)
      if (r.row.planKey != null && (r.row.completionPct ?? 0) >= 50) r.row.planKey!: dateOnly(r.row.startedAt),
  };
});

/// Machine levels held, for level learning and the efficiency trend.
final levelObservationsProvider = Provider.autoDispose<List<LevelObservation>>((ref) {
  final rows = ref.watch(finishedCardioRecordsProvider).value ?? const [];
  return [
    for (final r in rows)
      for (final l in r.levels)
        LevelObservation(modality: r.modality, level: l.level, avgHr: l.avgHr, date: r.row.startedAt, minutes: l.minutes, speed: l.speed, incline: l.incline),
  ];
});

final levelTableProvider = Provider.autoDispose<LevelTable>((ref) => LevelTable(ref.watch(levelObservationsProvider)));

/// Cardio's fatigue on the legs, for the recovery model.
final cardioFatigueProvider = Provider.autoDispose<List<CardioFatigueInput>>((ref) {
  final rows = ref.watch(finishedCardioRecordsProvider).value ?? const [];
  return [
    for (final r in rows)
      CardioFatigueInput(
        at: r.row.endedAt ?? r.row.startedAt,
        modality: r.modality,
        zoneMinutes: _zoneMinutes(r),
        sprints: r.planned.isSprint ? (r.planned.steps.where((s) => s.kind == StepKind.work && s.byEffort).length * (r.row.completionPct ?? 100) / 100).round() : 0,
        name: 'Cardio',
      ),
  ];
});

Map<int, double> _zoneMinutes(CardioRecord r) {
  final actual = r.zoneSeconds;
  if (actual.isNotEmpty) return {for (final e in actual.entries) e.key: e.value / 60};
  final c = (r.row.completionPct ?? 100) / 100;
  return {for (final e in r.planned.zoneMinutes.entries) e.key: e.value * c};
}
