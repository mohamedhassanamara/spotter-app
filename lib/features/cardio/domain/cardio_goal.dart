/// Distance goals are running only (outdoor or treadmill).
enum RaceGoal {
  r3k('3K', 3),
  r5k('5K', 5),
  r10k('10K', 10),
  half('Half marathon', 21.0975),
  marathon('Marathon', 42.195);

  const RaceGoal(this.label, this.km);
  final String label;
  final double km;
}

/// Health goals are mixed modality.
enum HealthGoal {
  weightLoss('Weight-loss support'),
  generalHealth('General health'),
  vo2Max('Improve VO2 max'),
  aerobicBase('Aerobic base'),
  stamina('Increase stamina'),
  explosiveness('Explosiveness');

  const HealthGoal(this.label);
  final String label;

  /// One plain sentence shown under the goal in the questionnaire.
  String get blurb => switch (this) {
        HealthGoal.weightLoss => 'More easy minutes that burn calories without wearing you out.',
        HealthGoal.generalHealth => 'About 150 minutes a week: the amount linked to a longer, healthier life.',
        HealthGoal.vo2Max => 'Easy cardio plus short hard intervals that raise your fitness ceiling.',
        HealthGoal.aerobicBase => 'Lots of easy minutes: the foundation everything else sits on.',
        HealthGoal.stamina => 'Longer and longer easy sessions, plus a weekly long one, then steady-effort work.',
        HealthGoal.explosiveness =>
          'Explosiveness mostly comes from lifting and jumping. This plan supports it with short all-out sprints, once you have an aerobic base.',
      };
}

enum JointProblem {
  knees('Knees'),
  shins('Shins'),
  ankles('Ankles'),
  back('Back');

  const JointProblem(this.label);
  final String label;
}
