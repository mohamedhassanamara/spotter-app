import '../data/cardio_health_source.dart';
import '../domain/cardio_config.dart';
import '../domain/max_hr.dart';
import '../domain/vo2_norms.dart';
import '../domain/questionnaire.dart';
import '../domain/starting_level.dart';
import '../domain/zones.dart';

/// Everything the cardio coach knows about the user's body right now, derived from Health.
class CardioSnapshot {
  const CardioSnapshot({
    required this.age,
    required this.sex,
    required this.vo2Max,
    required this.vo2Percentile,
    required this.restingHr,
    required this.restingHrKnown,
    required this.maxHr,
    required this.weeklyMinutes,
    required this.workoutCount,
  });
  final int? age;
  final BiologicalSex? sex;
  final double? vo2Max;
  final double? vo2Percentile;
  final double restingHr;
  final bool restingHrKnown;
  final MaxHrEstimate maxHr;

  /// Average cardio minutes per week over the last 8 weeks (null: no workouts at all were readable).
  final double? weeklyMinutes;
  final int workoutCount;

  HrZones zones({bool bike = false, double bikeOffset = CardioConfig.defaultBikeOffsetBpm}) =>
      HrZones.compute(restingHr: restingHr, maxHr: maxHr.bpm, offsetBpm: bike ? bikeOffset : 0);
}

/// Builds the snapshot from Health reads. [ageOverride]/[sexOverride] come from the questionnaire
/// when Health has no date of birth or sex.
Future<CardioSnapshot> readSnapshot(
  CardioHealthSource source,
  DateTime now, {
  int? ageOverride,
  BiologicalSex? sexOverride,
  int? manualMaxHr,
}) async {
  final profile = await source.profile();
  final age = profile.ageOn(now) ?? ageOverride;
  final sex = profile.sex ?? sexOverride;
  final vo2s = await source.vo2Max(now.subtract(const Duration(days: 365)), now);
  final rhrs = await source.restingHr(now.subtract(const Duration(days: 30)), now);
  final workouts = await source.workouts(now.subtract(const Duration(days: CardioConfig.maxHrWindowDays)), now, withHr: true);

  final vo2 = vo2s.isEmpty ? null : (([...vo2s]..sort((a, b) => a.from.compareTo(b.from))).last.value);
  final pct = (vo2 != null && age != null && sex != null) ? vo2Percentile(vo2: vo2, age: age, sex: sex) : null;
  final rhrKnown = rhrs.any((s) => !s.from.isBefore(now.subtract(const Duration(days: CardioConfig.rhrAverageDays))));
  final volumeFrom = now.subtract(const Duration(days: 7 * CardioConfig.volumeWeeks));
  final recent = workouts.where((w) => !w.start.isBefore(volumeFrom));
  final minutes = recent.fold<double>(0, (s, w) => s + w.minutes);

  return CardioSnapshot(
    age: age,
    sex: sex,
    vo2Max: vo2,
    vo2Percentile: pct,
    restingHr: restingHrForZones(rhrs, now),
    restingHrKnown: rhrKnown,
    maxHr: estimateMaxHr(age: age, workouts: [for (final w in workouts) w.workoutHr], now: now, manual: manualMaxHr),
    weeklyMinutes: workouts.isEmpty ? null : minutes / CardioConfig.volumeWeeks,
    workoutCount: workouts.length,
  );
}


/// The starting level for [q] given what Health knows. Age and sex come from Health, else from the answers.
StartingLevel levelFromSnapshot(Questionnaire q, CardioSnapshot s) {
  final age = s.age ?? q.age;
  final sex = s.sex ?? q.sex;
  final pct = (s.vo2Max != null && age != null && sex != null) ? vo2Percentile(vo2: s.vo2Max!, age: age, sex: sex) : s.vo2Percentile;
  return startingLevel(
    run: q.runAbility,
    recency: q.recency,
    smoking: q.smoking,
    vo2Percentile: pct,
    restingHr: s.restingHrKnown ? s.restingHr : null,
    weeklyMinutes: s.weeklyMinutes,
  );
}
