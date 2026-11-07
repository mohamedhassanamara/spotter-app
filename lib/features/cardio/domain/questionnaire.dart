import 'dart:convert';

import 'cardio_goal.dart';
import 'modality.dart';
import 'starting_level.dart';
import 'vo2_norms.dart';

/// PAR-Q style screening answers. Any "yes" shows a recommendation to get medical clearance; it
/// never blocks the plan.
class Screening {
  const Screening({this.chestPain = false, this.heartCondition = false, this.dizziness = false, this.joints = const {}});
  final bool chestPain;
  final bool heartCondition;
  final bool dizziness;
  final Set<JointProblem> joints;

  /// Any cardiovascular "yes".
  bool get needsClearance => chestPain || heartCondition || dizziness;
  bool get hasJointProblems => joints.isNotEmpty;

  Map<String, Object?> toJson() => {
        'chestPain': chestPain,
        'heartCondition': heartCondition,
        'dizziness': dizziness,
        'joints': [for (final j in joints) j.name],
      };

  factory Screening.fromJson(Map<String, Object?> j) => Screening(
        chestPain: j['chestPain'] == true,
        heartCondition: j['heartCondition'] == true,
        dizziness: j['dizziness'] == true,
        joints: {
          for (final n in (j['joints'] as List<Object?>? ?? const []))
            ...JointProblem.values.where((e) => e.name == n),
        },
      );
}

/// What equipment the user has. `levels` is the number of levels the machine offers (null: unknown).
class Equipment {
  const Equipment({this.outdoor = true, this.treadmill = false, this.bike = false, this.stairMachine = false, this.elliptical = false});
  final bool outdoor;
  final bool treadmill;
  final bool bike;
  final bool stairMachine;
  final bool elliptical;

  bool has(CardioModality m) => switch (m) {
        CardioModality.outdoorRun => outdoor,
        CardioModality.treadmill => treadmill,
        CardioModality.bike => bike,
        CardioModality.stairMachine => stairMachine,
        CardioModality.elliptical => elliptical,
      };

  List<CardioModality> get available => [for (final m in CardioModality.values) if (has(m)) m];
  bool get canRun => outdoor || treadmill;

  Map<String, Object?> toJson() => {for (final m in CardioModality.values) m.name: has(m)};

  factory Equipment.fromJson(Map<String, Object?> j) => Equipment(
        outdoor: j['outdoorRun'] != false,
        treadmill: j['treadmill'] == true,
        bike: j['bike'] == true,
        stairMachine: j['stairMachine'] == true,
        elliptical: j['elliptical'] == true,
      );
}

/// The user's answers. Distance goal XOR health goals.
class Questionnaire {
  const Questionnaire({
    this.raceGoal,
    this.targetTime,
    this.targetDate,
    this.healthGoals = const {},
    this.runAbility = RunAbility.none,
    this.recency = CardioRecency.overSix,
    this.smoking = Smoking.never,
    this.screening = const Screening(),
    this.sessionsPerWeek = 3,
    this.preferredWeekdays = const {},
    this.equipment = const Equipment(),
    this.age,
    this.sex,
  });

  final RaceGoal? raceGoal;
  final Duration? targetTime;
  final DateTime? targetDate;
  final Set<HealthGoal> healthGoals;
  final RunAbility runAbility;
  final CardioRecency recency;
  final Smoking smoking;
  final Screening screening;
  final int sessionsPerWeek;

  /// DateTime.monday … DateTime.sunday.
  final Set<int> preferredWeekdays;
  final Equipment equipment;

  /// Only when Health has no date of birth / biological sex.
  final int? age;
  final BiologicalSex? sex;

  bool get isDistance => raceGoal != null;

  List<String> validate() => [
        if (raceGoal == null && healthGoals.isEmpty) 'Pick a goal.',
        if (isDistance && !equipment.canRun) 'A distance goal needs outdoor running or a treadmill.',
        if (equipment.available.isEmpty) 'Pick at least one place you can do cardio.',
        if (sessionsPerWeek < 2 || sessionsPerWeek > 6) 'Sessions per week must be 2–6.',
      ];

  Questionnaire copyWith({
    RaceGoal? raceGoal,
    bool clearRaceGoal = false,
    Duration? targetTime,
    bool clearTargetTime = false,
    DateTime? targetDate,
    bool clearTargetDate = false,
    Set<HealthGoal>? healthGoals,
    RunAbility? runAbility,
    CardioRecency? recency,
    Smoking? smoking,
    Screening? screening,
    int? sessionsPerWeek,
    Set<int>? preferredWeekdays,
    Equipment? equipment,
    int? age,
    BiologicalSex? sex,
  }) =>
      Questionnaire(
        raceGoal: clearRaceGoal ? null : raceGoal ?? this.raceGoal,
        targetTime: clearTargetTime ? null : targetTime ?? this.targetTime,
        targetDate: clearTargetDate ? null : targetDate ?? this.targetDate,
        healthGoals: healthGoals ?? this.healthGoals,
        runAbility: runAbility ?? this.runAbility,
        recency: recency ?? this.recency,
        smoking: smoking ?? this.smoking,
        screening: screening ?? this.screening,
        sessionsPerWeek: sessionsPerWeek ?? this.sessionsPerWeek,
        preferredWeekdays: preferredWeekdays ?? this.preferredWeekdays,
        equipment: equipment ?? this.equipment,
        age: age ?? this.age,
        sex: sex ?? this.sex,
      );

  Map<String, Object?> toJson() => {
        'raceGoal': raceGoal?.name,
        'targetTimeSec': targetTime?.inSeconds,
        'targetDate': targetDate?.toIso8601String(),
        'healthGoals': [for (final g in healthGoals) g.name],
        'runAbility': runAbility.name,
        'recency': recency.name,
        'smoking': smoking.name,
        'screening': screening.toJson(),
        'sessionsPerWeek': sessionsPerWeek,
        'preferredWeekdays': preferredWeekdays.toList()..sort(),
        'equipment': equipment.toJson(),
        'age': age,
        'sex': sex?.name,
      };

  String encode() => jsonEncode(toJson());

  factory Questionnaire.fromJson(Map<String, Object?> j) => Questionnaire(
        raceGoal: RaceGoal.values.where((e) => e.name == j['raceGoal']).firstOrNull,
        targetTime: j['targetTimeSec'] == null ? null : Duration(seconds: (j['targetTimeSec']! as num).toInt()),
        targetDate: j['targetDate'] == null ? null : DateTime.tryParse(j['targetDate']! as String),
        healthGoals: {
          for (final n in (j['healthGoals'] as List<Object?>? ?? const [])) ...HealthGoal.values.where((e) => e.name == n),
        },
        runAbility: RunAbility.values.where((e) => e.name == j['runAbility']).firstOrNull ?? RunAbility.none,
        recency: CardioRecency.values.where((e) => e.name == j['recency']).firstOrNull ?? CardioRecency.overSix,
        smoking: Smoking.values.where((e) => e.name == j['smoking']).firstOrNull ?? Smoking.never,
        screening: Screening.fromJson((j['screening'] as Map<String, Object?>?) ?? const {}),
        sessionsPerWeek: ((j['sessionsPerWeek'] as num?) ?? 3).toInt().clamp(2, 6),
        preferredWeekdays: {for (final d in (j['preferredWeekdays'] as List<Object?>? ?? const [])) (d! as num).toInt()},
        equipment: Equipment.fromJson((j['equipment'] as Map<String, Object?>?) ?? const {}),
        age: (j['age'] as num?)?.toInt(),
        sex: BiologicalSex.values.where((e) => e.name == j['sex']).firstOrNull,
      );

  factory Questionnaire.decode(String s) => Questionnaire.fromJson(jsonDecode(s) as Map<String, Object?>);
}
