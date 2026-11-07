import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import 'cardio_history_providers.dart';
import 'cardio_providers.dart';
import '../../../core/db/database.dart';
import 'dart:convert';

import '../domain/plan_generator.dart';
import '../domain/replan.dart';
import '../domain/plan_models.dart';
import '../domain/questionnaire.dart';
import 'cardio_settings.dart';

/// What is stored of a plan: the answers, the starting level and the start date. The plan itself
/// is regenerated deterministically from these.
class CardioPlanSpec {
  const CardioPlanSpec({required this.questionnaire, required this.level, required this.start, this.events = const []});
  final Questionnaire questionnaire;
  final int level;
  final DateTime start;

  /// Weekly re-plans applied so far (oldest first).
  final List<ReplanEvent> events;

  @override
  bool operator ==(Object other) =>
      other is CardioPlanSpec &&
      other.level == level &&
      other.start == start &&
      other.questionnaire.encode() == questionnaire.encode() &&
      jsonEncode([for (final e in other.events) e.toJson()]) == jsonEncode([for (final e in events) e.toJson()]);

  @override
  int get hashCode => Object.hash(level, start, questionnaire.encode(), events.length);

  static const kQuestionnaire = 'cardio_questionnaire';
  static const kLevel = 'cardio_level';
  static const kStart = 'cardio_plan_start';
  static const kReplans = 'cardio_replans';

  static CardioPlanSpec? fromMap(Map<String, String> m) {
    final q = m[kQuestionnaire], l = int.tryParse(m[kLevel] ?? ''), s = DateTime.tryParse(m[kStart] ?? '');
    if (q == null || l == null || s == null) return null;
    try {
      var events = <ReplanEvent>[];
      final raw = m[kReplans];
      if (raw != null && raw.isNotEmpty) {
        events = [for (final e in (jsonDecode(raw) as List<Object?>).cast<Map<String, Object?>>()) ReplanEvent.fromJson(e)];
      }
      return CardioPlanSpec(questionnaire: Questionnaire.decode(q), level: l, start: s, events: events);
    } catch (_) {
      return null;
    }
  }
}

class CardioPlanController {
  CardioPlanController(this._db);
  final AppDatabase _db;

  Future<void> save(CardioPlanSpec spec) async {
    await _db.putSetting(CardioPlanSpec.kQuestionnaire, spec.questionnaire.encode());
    await _db.putSetting(CardioPlanSpec.kLevel, '${spec.level}');
    await _db.putSetting(CardioPlanSpec.kStart, spec.start.toIso8601String());
    // A regenerated plan starts clean: earlier weekly re-plans belonged to the old plan.
    await _db.deleteSetting(CardioPlanSpec.kReplans);
    final q = spec.questionnaire;
    final c = CardioSettingsController(_db);
    if (q.age != null) await c.setAge(q.age!);
    if (q.sex != null) await c.setSex(q.sex!);
  }

  Future<void> saveReplans(List<ReplanEvent> events) => _db.putSetting(CardioPlanSpec.kReplans, jsonEncode([for (final e in events) e.toJson()]));

  Future<void> clear() async {
    for (final k in [CardioPlanSpec.kQuestionnaire, CardioPlanSpec.kLevel, CardioPlanSpec.kStart, CardioPlanSpec.kReplans]) {
      await _db.deleteSetting(k);
    }
  }
}

final cardioPlanControllerProvider = Provider((ref) => CardioPlanController(ref.watch(databaseProvider)));

final cardioPlanSpecProvider = StreamProvider<CardioPlanSpec?>(
  (ref) => ref.watch(databaseProvider).watchSettings().map(CardioPlanSpec.fromMap),
);

/// Weekdays without cardio (leg days). Phase 3 fills this from the routine rotation.
final cardioBlockedWeekdaysProvider = Provider<Set<int>>((ref) => const {});

/// The plan input for the stored questionnaire (the base the weekly re-plans are applied to).
final cardioPlanInputProvider = Provider.autoDispose<PlanInput?>((ref) {
  final spec = ref.watch(cardioPlanSpecProvider).value;
  if (spec == null) return null;
  return PlanInput(
    questionnaire: spec.questionnaire,
    level: spec.level,
    start: spec.start,
    bodyKg: ref.watch(latestBodyWeightProvider).value?.kg,
    blockedWeekdays: ref.watch(cardioBlockedWeekdaysProvider),
    baseReady: ref.watch(cardioBaseReadyProvider),
  );
});

/// An aerobic base exists: Engine Flame or higher, or four weeks in a row with finished cardio.
final cardioBaseReadyProvider = Provider.autoDispose<bool>((ref) {
  final pct = ref.watch(cardioSnapshotProvider).value?.vo2Percentile;
  if (pct != null && pct >= 40) return true;
  final rows = ref.watch(finishedCardioRecordsProvider).value ?? const [];
  final weeks = {for (final r in rows) if ((r.row.completionPct ?? 0) >= 50 && r.row.week != null) r.row.week!};
  for (final w in weeks) {
    if ({w, w + 1, w + 2, w + 3}.every(weeks.contains)) return true;
  }
  return false;
});

final cardioPlanProvider = Provider.autoDispose<CardioPlan?>((ref) {
  final input = ref.watch(cardioPlanInputProvider);
  final spec = ref.watch(cardioPlanSpecProvider).value;
  if (input == null || spec == null) return null;
  return applyReplans(input, spec.events);
});
