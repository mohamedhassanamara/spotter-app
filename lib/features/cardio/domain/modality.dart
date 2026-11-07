/// Where the user does a cardio session.
enum CardioModality {
  outdoorRun('Outdoor run'),
  treadmill('Treadmill'),
  bike('Indoor bike'),
  stairMachine('Stair machine'),
  elliptical('Elliptical');

  const CardioModality(this.label);
  final String label;

  bool get isRunning => this == outdoorRun || this == treadmill;

  /// Low-impact machines, preferred when the user reports joint problems.
  bool get lowImpact => this == bike || this == elliptical;

  static CardioModality? fromName(String? n) {
    for (final m in values) {
      if (m.name == n) return m;
    }
    return null;
  }
}
