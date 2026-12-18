import 'vo2_norms.dart';

/// A plain-language rating of one fitness number. Sources and caveats: docs/DECISIONS.md ("Fitness snapshot ratings").
class FitnessRating {
  const FitnessRating(this.label, {this.forAge = true, this.good = true});

  /// "Above average", "Typical", …
  final String label;

  /// The rating is against people of the same age (and sex); otherwise it is a general reference.
  final bool forAge;

  /// False for the low end, so the screen can colour it down.
  final bool good;

  String get sentence => forAge ? '$label for your age' : label;
}

/// VO2 max: the percentile for age and sex (Cooper Institute norms, see [vo2Percentile]).
FitnessRating vo2Rating(double percentile) => percentile >= 95
    ? const FitnessRating('Superior')
    : percentile >= 80
        ? const FitnessRating('Excellent')
        : percentile >= 60
            ? const FitnessRating('Above average')
            : percentile >= 40
                ? const FitnessRating('Average')
                : percentile >= 20
                    ? const FitnessRating('Below average', good: false)
                    : const FitnessRating('Low', good: false);

// Upper limits (bpm) of Athlete, Excellent, Good, Above average, Average, Below average; above the last is Poor.
// YMCA resting heart-rate ratings (Golding, Myers & Sinning, The Y's Way to Physical Fitness, 1989), age bands 18–25, 26–35, 36–45, 46–55, 56–65, 65+.
const _rhrMale = [
  [55, 61, 65, 69, 73, 81],
  [54, 61, 65, 70, 74, 81],
  [56, 62, 66, 70, 75, 82],
  [57, 63, 67, 71, 76, 83],
  [56, 61, 67, 71, 75, 81],
  [55, 61, 65, 69, 73, 79],
];
const _rhrFemale = [
  [60, 65, 69, 73, 78, 84],
  [59, 64, 68, 72, 76, 82],
  [59, 64, 69, 73, 78, 84],
  [60, 65, 69, 73, 77, 83],
  [59, 64, 68, 73, 77, 83],
  [59, 64, 68, 72, 76, 84],
];
const _rhrLabels = ['Athlete level', 'Excellent', 'Good', 'Above average', 'Average', 'Below average', 'Poor'];

int _rhrBand(int age) => age <= 25 ? 0 : age <= 35 ? 1 : age <= 45 ? 2 : age <= 55 ? 3 : age <= 65 ? 4 : 5;

/// Resting heart rate (lower is better). Without age and sex there is no age rating: a general one (adult range 60–100, trained below 60).
FitnessRating restingHrRating(double bpm, {int? age, BiologicalSex? sex}) {
  if (age == null || sex == null) {
    return bpm < 60 ? const FitnessRating('Low, typical of trained people', forAge: false) : bpm <= 100 ? const FitnessRating('In the normal adult range', forAge: false) : const FitnessRating('Above the normal adult range', forAge: false, good: false);
  }
  final limits = (sex == BiologicalSex.male ? _rhrMale : _rhrFemale)[_rhrBand(age)];
  var i = 0;
  while (i < limits.length && bpm > limits[i]) {
    i++;
  }
  return FitnessRating(_rhrLabels[i], good: i <= 4);
}

/// HRV in ms. HRV falls with age and differs between people, so this is a general reference, not an age rating: the trend against
/// your own numbers matters more. Apple Health records SDNN; Health Connect records RMSSD, which runs lower for the same person, so it
/// has its own bands ([rmssd]).
FitnessRating hrvRating(double ms, {bool rmssd = false}) {
  final (low, below, typical, above) = rmssd ? (15.0, 25.0, 50.0, 80.0) : (20.0, 35.0, 65.0, 100.0);
  return ms < low
      ? const FitnessRating('Low', forAge: false, good: false)
      : ms < below
          ? const FitnessRating('Below typical', forAge: false, good: false)
          : ms < typical
              ? const FitnessRating('Typical', forAge: false)
              : ms < above
                  ? const FitnessRating('Above typical', forAge: false)
                  : const FitnessRating('High', forAge: false);
}

/// One-minute heart-rate recovery (beats). 12 or fewer is abnormal (Cole et al., NEJM 1999); the bands above that are Spotter's own.
FitnessRating hrRecoveryRating(double bpm) => bpm <= 12
    ? const FitnessRating('Below the healthy range', forAge: false, good: false)
    : bpm < 25
        ? const FitnessRating('Typical', forAge: false)
        : bpm < 40
            ? const FitnessRating('Good', forAge: false)
            : const FitnessRating('Excellent', forAge: false);
