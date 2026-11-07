import 'dart:math' as math;

import 'modality.dart';
import 'zones.dart';

/// "At level 7 on the bike my average HR was 148": one steady stretch of a session.
class LevelObservation {
  const LevelObservation({required this.modality, required this.level, required this.avgHr, required this.date, this.minutes = 10, this.speed, this.incline});
  final CardioModality modality;

  /// Machine level; for treadmill and outdoor running the speed in km/h plays this role.
  final double level;
  final double avgHr;
  final DateTime date;
  final double minutes;
  final double? speed;
  final double? incline;
}

abstract final class LevelLearningConfig {
  /// Only observations at least this long count (HR needs time to settle).
  static const double minMinutes = 4;

  /// Recent observations weigh more: each week old halves nothing, but only the last N per level are kept.
  static const int keepPerLevel = 5;

  /// "Last 8 weeks" window for the efficiency trend.
  static const int efficiencyWeeks = 8;

  /// Efficiency improvement (fraction) that equals half a level on the Engine bonus.
  static const double improvementForMaxBonus = 0.20;
}

/// Typical HR per (machine, level), learned from past sessions.
class LevelTable {
  LevelTable(Iterable<LevelObservation> observations) {
    for (final o in observations) {
      if (o.minutes < LevelLearningConfig.minMinutes) continue;
      final byLevel = _data.putIfAbsent(o.modality, () => {});
      (byLevel[o.level] ??= []).add(o);
    }
    for (final byLevel in _data.values) {
      for (final list in byLevel.values) {
        list.sort((a, b) => b.date.compareTo(a.date));
        if (list.length > LevelLearningConfig.keepPerLevel) list.removeRange(LevelLearningConfig.keepPerLevel, list.length);
      }
    }
  }

  final Map<CardioModality, Map<double, List<LevelObservation>>> _data = {};

  bool hasData(CardioModality m) => (_data[m] ?? const {}).isNotEmpty;

  /// Typical HR at [level] on [m]: the minutes-weighted mean of the kept observations.
  double? typicalHr(CardioModality m, double level) {
    final list = _data[m]?[level];
    if (list == null || list.isEmpty) return null;
    final mins = list.fold(0.0, (a, o) => a + o.minutes);
    return list.fold(0.0, (a, o) => a + o.avgHr * o.minutes) / mins;
  }

  List<double> levels(CardioModality m) => ((_data[m] ?? const {}).keys.toList()..sort());

  /// The level to start with to land in [zone]: the observed level whose typical HR is closest to the zone's middle
  /// (within the zone, or within 5 bpm of it); with two neighbouring levels around the zone, the one in between is interpolated
  /// only to the nearest observed level (no guesses). Null with no data.
  ({double level, double hr, String text})? suggestLevel(CardioModality m, int zone, HrZones zones) {
    final z = zones.zone(zone);
    final mid = (z.low + z.high) / 2;
    double? bestLevel, bestHr;
    var bestDist = double.infinity;
    for (final l in levels(m)) {
      final hr = typicalHr(m, l)!;
      final dist = (hr - mid).abs();
      if (dist < bestDist) {
        bestDist = dist;
        bestLevel = l;
        bestHr = hr;
      }
    }
    if (bestLevel == null) return null;
    final inRange = bestHr! >= z.low - 5 && bestHr < z.high + 5;
    if (!inRange) return null;
    final name = _levelName(m, bestLevel);
    return (level: bestLevel, hr: bestHr, text: 'Last time $name kept you at about ${bestHr.round()} bpm.');
  }

  static String _levelName(CardioModality m, double l) {
    final v = l == l.roundToDouble() ? '${l.round()}' : l.toStringAsFixed(1);
    return m.isRunning ? '$v km/h' : 'Level $v';
  }
}

/// How much more machine output the user holds at the same easy heart rate, per machine over the last 8 weeks.
class EfficiencyTrend {
  const EfficiencyTrend({required this.modality, required this.first, required this.last, required this.sessions});
  final CardioModality modality;
  final double first;
  final double last;
  final int sessions;

  double get deltaPct => first == 0 ? 0 : (last - first) / first * 100;
  bool get up => last > first;
}

/// The level held at Zone 2 heart rate: for each observation in or near Zone 2, the level scaled to the
/// zone's middle (a harder level at a lower HR is more efficient): level × (zone-2 mid − resting) / (avgHr − resting).
double levelAtZone2(LevelObservation o, HrZones zones) {
  final mid = (zones.zone(2).low + zones.zone(2).high) / 2;
  final denom = o.avgHr - zones.restingHr;
  if (denom <= 1) return o.level;
  return o.level * (mid - zones.restingHr) / denom;
}

List<EfficiencyTrend> efficiencyTrends(List<LevelObservation> all, Map<CardioModality, HrZones> zonesByModality, DateTime today) {
  final from = today.subtract(const Duration(days: 7 * LevelLearningConfig.efficiencyWeeks));
  final out = <EfficiencyTrend>[];
  for (final m in CardioModality.values) {
    final zones = zonesByModality[m];
    if (zones == null) continue;
    final obs = [
      for (final o in all)
        if (o.modality == m && o.minutes >= LevelLearningConfig.minMinutes && !o.date.isBefore(from) && !o.date.isAfter(today) && zones.zoneOf(o.avgHr)?.number == 2) o,
    ]..sort((a, b) => a.date.compareTo(b.date));
    if (obs.length < 2) continue;
    final n = math.max(1, obs.length ~/ 3);
    double avg(Iterable<LevelObservation> l) => l.fold(0.0, (a, o) => a + levelAtZone2(o, zones)) / l.length;
    out.add(EfficiencyTrend(modality: m, first: avg(obs.take(n)), last: avg(obs.skip(obs.length - n)), sessions: obs.length));
  }
  return out;
}

/// The Engine bonus from the efficiency trend: up to half a level, nothing for a decline.
double engineBonusLevels(List<EfficiencyTrend> trends) {
  if (trends.isEmpty) return 0;
  final best = trends.map((t) => t.deltaPct / 100).reduce(math.max);
  if (best <= 0) return 0;
  return (best / LevelLearningConfig.improvementForMaxBonus * 0.5).clamp(0.0, 0.5);
}

/// The user set the machine to [level] at [atSecond] of the session.
class LevelMark {
  const LevelMark(this.atSecond, this.level, {this.speed, this.incline});
  final int atSecond;
  final double level;
  final double? speed;
  final double? incline;
}

class LevelStretchResult {
  const LevelStretchResult({required this.level, required this.avgHr, required this.minutes, this.speed, this.incline});
  final double level;
  final double avgHr;
  final double minutes;
  final double? speed;
  final double? incline;
}

/// Turns level marks and heart-rate samples into stretches for learning: each stretch between two marks (the
/// last runs to [endSecond]) of at least [LevelLearningConfig.minMinutes], with the first [settleSeconds] skipped
/// because heart rate needs time to settle after a change. Only stretches with HR readings count.
List<LevelStretchResult> levelStretches({
  required List<LevelMark> marks,
  required List<({int sec, double bpm})> hr,
  required int endSecond,
  int settleSeconds = 120,
}) {
  final m = [...marks]..sort((a, b) => a.atSecond.compareTo(b.atSecond));
  final out = <LevelStretchResult>[];
  for (var i = 0; i < m.length; i++) {
    final from = m[i].atSecond, to = i + 1 < m.length ? m[i + 1].atSecond : endSecond;
    if ((to - from) / 60 < LevelLearningConfig.minMinutes) continue;
    final v = [for (final s in hr) if (s.sec >= from + settleSeconds && s.sec < to) s.bpm];
    if (v.isEmpty) continue;
    out.add(LevelStretchResult(level: m[i].level, avgHr: v.reduce((a, b) => a + b) / v.length, minutes: (to - from) / 60, speed: m[i].speed, incline: m[i].incline));
  }
  return out;
}
