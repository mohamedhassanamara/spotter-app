import 'dart:math' as math;

/// How hard a cardio session was, 1–10, on the scale of Apple Health (1–3 easy, 4–6 moderate, 7–8 hard, 9–10 all out).
///
/// It comes from the time in each heart-rate zone. Zones 1–5 are worth 2, 4, 6, 8 and 10, and hard minutes weigh more than easy ones (a mean of
/// fourth powers, the way cyclists average their power): the walks between hard intervals don't make them an easy session. Under 15 minutes is one
/// less, over an hour one more. When less than half of the session has a heart rate, the zones of the planned [steps] that were done stand in.
/// The Watch works it out the same way (Core/CardioRun.swift). Null when nothing is known.
int? cardioEffort({required Map<int, double> zoneSeconds, required List<({int seconds, int zone})> steps, required int seconds}) {
  if (seconds <= 0) return null;
  var time = zoneSeconds;
  if (!effortFromHeart(zoneSeconds, seconds)) {
    time = {};
    var left = seconds;
    for (final s in steps) {
      final part = math.min(left, s.seconds);
      if (part <= 0) break;
      time[s.zone] = (time[s.zone] ?? 0) + part;
      left -= part;
    }
  }
  final total = time.values.fold<double>(0, (a, b) => a + b);
  if (total <= 0) return null;
  final mean = math.pow(time.entries.fold<double>(0, (a, e) => a + e.value * math.pow(2 * e.key.clamp(1, 5), 4)) / total, 0.25);
  return (mean.round() + (seconds < 15 * 60 ? -1 : seconds > 60 * 60 ? 1 : 0)).clamp(1, 10);
}

/// Whether enough of the session was measured to speak for all of it.
bool effortFromHeart(Map<int, double> zoneSeconds, int seconds) => zoneSeconds.values.fold<double>(0, (a, b) => a + b) * 2 >= seconds;

/// The words Apple Health uses.
String effortWord(int effort) => effort <= 3 ? 'Easy' : effort <= 6 ? 'Moderate' : effort <= 8 ? 'Hard' : 'All out';
