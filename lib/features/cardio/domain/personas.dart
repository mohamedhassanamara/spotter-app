import 'cardio_goal.dart';
import 'feasibility.dart';
import 'plan_generator.dart';
import 'questionnaire.dart';
import 'starting_level.dart';
import 'vo2_norms.dart';

/// A named test user: questionnaire + body data → starting level → plan input. Used by the
/// Phase 2 checkpoint report, the tests and debug screenshots.
class CardioPersona {
  CardioPersona({
    required this.name,
    required this.description,
    required this.questionnaire,
    required double vo2Pct,
    required double rhr,
    required double weeklyMin,
    required this.start,
    this.bodyKg,
    this.blockedWeekdays = const {},
  }) : level = startingLevel(
          run: questionnaire.runAbility,
          recency: questionnaire.recency,
          smoking: questionnaire.smoking,
          vo2Percentile: vo2Pct,
          restingHr: rhr,
          weeklyMinutes: weeklyMin,
        );

  final String name;
  final String description;
  final Questionnaire questionnaire;
  final StartingLevel level;
  final DateTime start;
  final double? bodyKg;
  final Set<int> blockedWeekdays;

  PlanInput get input => PlanInput(questionnaire: questionnaire, level: level.level, start: start, bodyKg: bodyKg, blockedWeekdays: blockedWeekdays);

  Feasibility? get feasibility => questionnaire.raceGoal == null
      ? null
      : checkFeasibility(goal: questionnaire.raceGoal!, level: level.level, runAbility: questionnaire.runAbility, sessionsPerWeek: questionnaire.sessionsPerWeek, start: start, targetDate: questionnaire.targetDate);
}

final _monday = DateTime(2026, 11, 9);

const _allEquipment = Equipment(outdoor: true, treadmill: true, bike: true, stairMachine: true, elliptical: true);

final List<CardioPersona> cardioPersonas = [
  CardioPersona(
    name: '1. Detrained restart',
    description: '25-year-old man, ~106 kg, 6+ months without cardio, quit smoking recently, low VO2 max, elevated resting HR, '
        'cannot run 5 minutes. Goal: aerobic base + weight-loss support. 3 sessions/week. All equipment + outdoor.',
    questionnaire: const Questionnaire(
      healthGoals: {HealthGoal.aerobicBase, HealthGoal.weightLoss},
      runAbility: RunAbility.none,
      recency: CardioRecency.overSix,
      smoking: Smoking.quitRecently,
      sessionsPerWeek: 3,
      equipment: _allEquipment,
      age: 25,
      sex: BiologicalSex.male,
    ),
    vo2Pct: 8,
    rhr: 78,
    weeklyMin: 0,
    start: _monday,
    bodyKg: 106,
  ),
  CardioPersona(
    name: '2. Same person, 5K goal, no date',
    description: 'As persona 1, but the goal is the 5K with no target date.',
    questionnaire: const Questionnaire(
      raceGoal: RaceGoal.r5k,
      runAbility: RunAbility.none,
      recency: CardioRecency.overSix,
      smoking: Smoking.quitRecently,
      sessionsPerWeek: 3,
      equipment: _allEquipment,
      age: 25,
      sex: BiologicalSex.male,
    ),
    vo2Pct: 8,
    rhr: 78,
    weeklyMin: 0,
    start: _monday,
    bodyKg: 106,
  ),
  CardioPersona(
    name: '3. Intermediate runner, 10K in 10 weeks',
    description: '35-year-old man, runs 30+ min continuously, currently active, never smoked, VO2 max ~65th percentile, RHR 58, ~150 min/week. 3 sessions/week.',
    questionnaire: CardioPersonaDates.tenK(_monday),
    vo2Pct: 65,
    rhr: 58,
    weeklyMin: 150,
    start: _monday,
    bodyKg: 78,
  ),
  CardioPersona(
    name: '4. Knee problems, improve VO2 max',
    description: '45-year-old woman with knee problems, can run under 5 minutes, cardio 3–6 months ago, never smoked, VO2 max ~35th percentile, RHR 70, '
        '~60 min/week. Goal: improve VO2 max. 3 sessions/week. Treadmill, bike, stairs, elliptical.',
    questionnaire: const Questionnaire(
      healthGoals: {HealthGoal.vo2Max},
      runAbility: RunAbility.under5,
      recency: CardioRecency.threeToSix,
      smoking: Smoking.never,
      screening: Screening(joints: {JointProblem.knees}),
      sessionsPerWeek: 3,
      equipment: Equipment(outdoor: false, treadmill: true, bike: true, stairMachine: true, elliptical: true),
      age: 45,
      sex: BiologicalSex.female,
    ),
    vo2Pct: 35,
    rhr: 70,
    weeklyMin: 60,
    start: _monday,
    bodyKg: 70,
  ),
];

final List<CardioPersona> cardioGoalPersonas = [
  for (final (name, goal, desc) in [
    ('5. Persona 1 · increase stamina', HealthGoal.stamina, 'As persona 1 with the goal "Increase stamina".'),
    ('6. Persona 1 · explosiveness', HealthGoal.explosiveness, 'As persona 1 with the goal "Explosiveness": base first, sprints unlock after 4 weeks of easy cardio.'),
  ])
    CardioPersona(
      name: name,
      description: desc,
      questionnaire: const Questionnaire(
        runAbility: RunAbility.none,
        recency: CardioRecency.overSix,
        smoking: Smoking.quitRecently,
        sessionsPerWeek: 3,
        equipment: _allEquipment,
        age: 25,
        sex: BiologicalSex.male,
      ).copyWith(healthGoals: {goal}),
      vo2Pct: 8,
      rhr: 78,
      weeklyMin: 0,
      start: _monday,
      bodyKg: 106,
    ),
];

abstract final class CardioPersonaDates {
  static Questionnaire tenK(DateTime start) => Questionnaire(
        raceGoal: RaceGoal.r10k,
        targetDate: DateTime(start.year, start.month, start.day + 70),
        runAbility: RunAbility.thirtyPlus,
        recency: CardioRecency.current,
        smoking: Smoking.never,
        sessionsPerWeek: 3,
        equipment: const Equipment(outdoor: true, treadmill: true),
        age: 35,
        sex: BiologicalSex.male,
      );
}
