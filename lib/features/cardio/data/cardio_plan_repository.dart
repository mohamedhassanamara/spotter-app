import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_providers.dart';
import '../../../core/db/database.dart';
import '../domain/plan_generator.dart';
import '../domain/plan_models.dart';
import '../domain/questionnaire.dart';
import 'cardio_settings.dart';

/// What is stored of a plan: the answers, the starting level and the start date. The plan itself
/// is regenerated deterministically from these.
class CardioPlanSpec {
  const CardioPlanSpec({required this.questionnaire, required this.level, required this.start});
  final Questionnaire questionnaire;
  final int level;
  final DateTime start;

  static const kQuestionnaire = 'cardio_questionnaire';
  static const kLevel = 'cardio_level';
  static const kStart = 'cardio_plan_start';

  static CardioPlanSpec? fromMap(Map<String, String> m) {
    final q = m[kQuestionnaire], l = int.tryParse(m[kLevel] ?? ''), s = DateTime.tryParse(m[kStart] ?? '');
    if (q == null || l == null || s == null) return null;
    try {
      return CardioPlanSpec(questionnaire: Questionnaire.decode(q), level: l, start: s);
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
    final q = spec.questionnaire;
    final c = CardioSettingsController(_db);
    if (q.age != null) await c.setAge(q.age!);
    if (q.sex != null) await c.setSex(q.sex!);
  }

  Future<void> clear() async {
    for (final k in [CardioPlanSpec.kQuestionnaire, CardioPlanSpec.kLevel, CardioPlanSpec.kStart]) {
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

final cardioPlanProvider = Provider<CardioPlan?>((ref) {
  final spec = ref.watch(cardioPlanSpecProvider).value;
  if (spec == null) return null;
  return generatePlan(PlanInput(
    questionnaire: spec.questionnaire,
    level: spec.level,
    start: spec.start,
    bodyKg: ref.watch(latestBodyWeightProvider).value?.kg,
    blockedWeekdays: ref.watch(cardioBlockedWeekdaysProvider),
  ));
});
