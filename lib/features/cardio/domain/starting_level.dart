import 'cardio_config.dart';

enum RunAbility {
  none('Can’t run yet'),
  under5('Under 5 min'),
  fiveTo15('5–15 min'),
  fifteenTo30('15–30 min'),
  thirtyPlus('30+ min');

  const RunAbility(this.label);
  final String label;
}

enum CardioRecency {
  current('Within the last month'),
  oneToThree('1–3 months ago'),
  threeToSix('3–6 months ago'),
  overSix('6+ months ago, or never');

  const CardioRecency(this.label);
  final String label;
}

enum Smoking {
  never('Never smoked', 'never'),
  quitRecently('Quit recently', 'quitRecently'),
  current('Currently smoke', 'current');

  const Smoking(this.label, this.key);
  final String label;
  final String key;
}

class LevelPart {
  const LevelPart(this.name, this.points, this.max, this.detail);
  final String name;
  final int points;
  final int max;
  final String detail;
}

class StartingLevel {
  const StartingLevel({required this.level, required this.points, required this.maxPoints, required this.cap, required this.parts});
  final int level;
  final int points;
  final int maxPoints;
  final int cap;
  final List<LevelPart> parts;
}

int _band(double v, List<double> edges) {
  var i = 0;
  while (i < edges.length && v > edges[i]) {
    i++;
  }
  return i;
}

/// Starting level 1–10 from a points model (table in docs/DECISIONS.md).
///
/// level = 1 + floor(9 × points / maxPoints), where maxPoints counts only the signals that are
/// known (missing Health data neither helps nor hurts), then capped by what the user can run today.
StartingLevel startingLevel({
  required RunAbility run,
  required CardioRecency recency,
  required Smoking smoking,
  double? vo2Percentile,
  double? restingHr,
  double? weeklyMinutes,
}) {
  final parts = <LevelPart>[];
  parts.add(LevelPart('Continuous running', CardioConfig.runAbilityPoints[run.index], CardioConfig.runAbilityPoints.last, run.label));
  parts.add(LevelPart('Time since regular cardio', CardioConfig.recencyPoints[recency.index], CardioConfig.recencyPoints.first, recency.label));
  parts.add(LevelPart('Smoking', CardioConfig.smokingPoints[smoking.key]!, CardioConfig.smokingPoints['never']!, smoking.label));
  if (vo2Percentile != null) {
    final b = _band(vo2Percentile, CardioConfig.vo2PercentileEdges);
    parts.add(LevelPart('VO2 max', CardioConfig.vo2Points[b], CardioConfig.vo2Points.last, '${vo2Percentile.round()}th percentile'));
  }
  if (restingHr != null) {
    final b = _band(restingHr, CardioConfig.rhrEdges);
    parts.add(LevelPart('Resting heart rate', CardioConfig.rhrPoints[b], CardioConfig.rhrPoints.first, '${restingHr.round()} bpm'));
  }
  if (weeklyMinutes != null) {
    // 0 minutes is its own band; anything above 0 up to the first edge falls into band 1.
    final b = weeklyMinutes <= 0 ? 0 : 1 + _band(weeklyMinutes, CardioConfig.volumeEdges.sublist(1));
    parts.add(LevelPart('Last ${CardioConfig.volumeWeeks} weeks of cardio', CardioConfig.volumePoints[b], CardioConfig.volumePoints.last, '${weeklyMinutes.round()} min/week'));
  }
  final points = parts.fold<int>(0, (s, p) => s + p.points);
  final maxPoints = parts.fold<int>(0, (s, p) => s + p.max);
  final raw = 1 + (9 * points / maxPoints).floor();
  final cap = CardioConfig.runAbilityLevelCap[run.index];
  return StartingLevel(level: raw.clamp(1, cap), points: points, maxPoints: maxPoints, cap: cap, parts: parts);
}
