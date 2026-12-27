import '../data/cardio_health_source.dart';
import '../domain/cardio_config.dart';
import '../domain/max_hr.dart';
import '../domain/questionnaire.dart';
import '../domain/starting_level.dart';
import '../domain/vo2_norms.dart';
import '../domain/zones.dart';

/// What Spotter knows about the user's body for the zones and the Engine, derived from Health.
class CardioSnapshot {
  const CardioSnapshot({
    required this.age,
    required this.sex,
    required this.vo2Max,
    required this.vo2Percentile,
    required this.restingHr,
    required this.restingHrKnown,
    required this.maxHr,
    this.weeklyMinutes,
  });
  final int? age;
  final BiologicalSex? sex;
  final double? vo2Max;
  final double? vo2Percentile;
  final double restingHr;
  final bool restingHrKnown;
  final MaxHrEstimate maxHr;

  /// Cardio minutes a week over the last weeks; null when Health has no workouts at all (nothing known, not nothing done).
  final double? weeklyMinutes;

  /// The zone model (Karvonen), used for time in zone only.
  HrZones zones() => HrZones.compute(restingHr: restingHr, maxHr: maxHr.bpm);
}

/// Builds the snapshot from Health reads. [ageOverride]/[sexOverride] are used when Health has no date of birth or sex.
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
  final rhrs = await source.restingHr(now.subtract(const Duration(days: 30)), now);
  final workouts = await source.workouts(now.subtract(const Duration(days: CardioConfig.maxHrWindowDays)), now, withHr: true);

  // The newest VO2 max sample, however old: Health only writes one every few weeks, and none at all without outdoor workouts.
  final vo2 = (await source.latestVo2Max())?.value;
  final pct = (vo2 != null && age != null && sex != null) ? vo2Percentile(vo2: vo2, age: age, sex: sex) : null;
  final rhrKnown = rhrs.any((s) => !s.from.isBefore(now.subtract(const Duration(days: CardioConfig.rhrAverageDays))));

  final volumeFrom = now.subtract(const Duration(days: 7 * CardioConfig.volumeWeeks));
  final minutes = workouts.where((w) => !w.start.isBefore(volumeFrom)).fold<double>(0, (s, w) => s + w.minutes);

  return CardioSnapshot(
    age: age,
    sex: sex,
    vo2Max: vo2,
    vo2Percentile: pct,
    restingHr: restingHrForZones(rhrs, now),
    restingHrKnown: rhrKnown,
    maxHr: estimateMaxHr(age: age, workouts: [for (final w in workouts) w.workoutHr], now: now, manual: manualMaxHr),
    weeklyMinutes: workouts.isEmpty ? null : minutes / CardioConfig.volumeWeeks,
  );
}

/// The starting level for [q] given what Health knows. Age and sex come from Health, else from the answers.
StartingLevel levelFromSnapshot(Questionnaire q, CardioSnapshot? s) {
  final age = s?.age ?? q.age, sex = s?.sex ?? q.sex, vo2 = s?.vo2Max;
  return startingLevel(
    run: q.runAbility,
    recency: q.recency,
    smoking: q.smoking,
    vo2Percentile: vo2 != null && age != null && sex != null ? vo2Percentile(vo2: vo2, age: age, sex: sex) : s?.vo2Percentile,
    restingHr: s != null && s.restingHrKnown ? s.restingHr : null,
    weeklyMinutes: s?.weeklyMinutes,
  );
}
