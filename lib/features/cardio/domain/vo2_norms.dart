/// VO2 max percentile for age and sex.
///
/// Source: Cooper Institute norms (as reprinted in ACSM's guidelines and by Garmin), mL/kg/min,
/// percentile anchors 40 / 60 / 80 / 95 for ages 20–29 … 60–69. Between anchors: linear
/// interpolation; outside the anchors: extrapolation along the nearest segment, clamped to 1–99.9.
/// Ages under 20 use the 20–29 row and over 69 the 60–69 row (stated in docs/DECISIONS.md).
enum BiologicalSex { male, female }

const _anchors = [40.0, 60.0, 80.0, 95.0];

/// age band → values at percentiles 40, 60, 80, 95.
const _male = [
  [41.7, 45.4, 51.1, 55.4], // 20–29
  [40.5, 44.0, 48.3, 54.0], // 30–39
  [38.5, 42.4, 46.4, 52.5], // 40–49
  [35.6, 39.2, 43.4, 48.9], // 50–59
  [32.3, 35.5, 39.5, 45.7], // 60–69
];
const _female = [
  [36.1, 39.5, 43.9, 49.6],
  [34.4, 37.8, 42.4, 47.4],
  [33.0, 36.3, 39.7, 45.3],
  [30.1, 33.0, 36.7, 41.1],
  [27.5, 30.0, 33.0, 37.8],
];

int _band(int age) => ((age - 20) ~/ 10).clamp(0, 4);

/// Percentile (1–99.9) of [vo2] for the person.
double vo2Percentile({required double vo2, required int age, required BiologicalSex sex}) {
  final v = (sex == BiologicalSex.male ? _male : _female)[_band(age)];
  var i = 0;
  if (vo2 >= v[1]) i = 1;
  if (vo2 >= v[2]) i = 2;
  final slope = (_anchors[i + 1] - _anchors[i]) / (v[i + 1] - v[i]);
  final p = _anchors[i] + (vo2 - v[i]) * slope;
  return p.clamp(1.0, 99.9);
}

/// Inverse: the VO2 max that sits at [percentile].
double vo2AtPercentile({required double percentile, required int age, required BiologicalSex sex}) {
  final v = (sex == BiologicalSex.male ? _male : _female)[_band(age)];
  var i = 0;
  if (percentile >= _anchors[1]) i = 1;
  if (percentile >= _anchors[2]) i = 2;
  final slope = (v[i + 1] - v[i]) / (_anchors[i + 1] - _anchors[i]);
  return v[i] + (percentile - _anchors[i]) * slope;
}
