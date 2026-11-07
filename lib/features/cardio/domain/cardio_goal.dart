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
  aerobicBase('Aerobic base');

  const HealthGoal(this.label);
  final String label;
}

enum JointProblem {
  knees('Knees'),
  shins('Shins'),
  ankles('Ankles'),
  back('Back');

  const JointProblem(this.label);
  final String label;
}
