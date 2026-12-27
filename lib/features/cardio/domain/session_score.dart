import 'dart:math' as math;

/// The few numbers of an imported session that its score and personal bests are worked out from.
class SessionFacts {
  const SessionFacts({required this.id, required this.type, required this.start, required this.durationSec, this.load, this.mainZone, this.mainZoneSec});
  final int id;

  /// running, walking, cycling, …
  final String type;
  final DateTime start;
  final int durationSec;

  /// Simplified TRIMP; null without heart rate.
  final double? load;
  final int? mainZone;

  /// Seconds spent in [mainZone].
  final double? mainZoneSec;

  double get minutes => durationSec / 60;
}

/// Recovery < 20 ≤ Easy < 40 ≤ Solid < 60 ≤ Hard < 80 ≤ Peak.
enum ScoreLabel {
  recovery('Recovery'),
  easy('Easy'),
  solid('Solid'),
  hard('Hard'),
  peak('Peak');

  const ScoreLabel(this.label);
  final String label;

  /// Index of the Engine tier whose colour the small orb shows: Spark, Ember, Flame, Blaze, Inferno.
  int get engineTierIndex => index;

  static ScoreLabel of(int score) => score < 20
      ? recovery
      : score < 40
          ? easy
          : score < 60
              ? solid
              : score < 80
                  ? hard
                  : peak;
}

class SessionScore {
  const SessionScore({required this.score, required this.label, required this.intensity, required this.volume, required this.baseline, required this.estimated});

  /// 0–100.
  final int score;
  final ScoreLabel label;

  /// 0–100 from the average zone (Zone 1 → 0, Zone 5 → 100).
  final double intensity;

  /// 0–100 from the session's load against the baseline (the usual load = 50, twice the usual = 100).
  final double volume;

  /// The load a "usual" session has for this person (median of the recent sessions, or [ScoreConfig.defaultBaseline]).
  final double baseline;

  /// No heart rate: the session is scored as if it had been spent in Zone 2.
  final bool estimated;
}

abstract final class ScoreConfig {
  /// Weights of the two parts: how hard it was per minute, and how much of it there was against what is usual for the person.
  static const double intensityWeight = 0.4;
  static const double volumeWeight = 0.6;

  /// Sessions of the last this many days before the one being scored make up "recent history".
  static const int historyDays = 42;

  /// At least this many recent sessions are needed for a personal baseline.
  static const int minHistory = 3;

  /// 30 minutes in Zone 2 (30 × 2): the baseline before there is a history.
  static const double defaultBaseline = 60;

  /// Zone number assumed when there is no heart rate.
  static const int assumedZone = 2;
}

/// Score and label of [s] against [history] (the person's other sessions; only those before [s] within [ScoreConfig.historyDays] count).
///
///   intensity = (load per minute − 1) / 4 × 100           (average zone: Zone 1 → 0 … Zone 5 → 100)
///   volume    = clamp(50 × load / baseline, 0, 100)        (the usual session → 50, twice as much → 100)
///   score     = round(0.4 × intensity + 0.6 × volume)
///
/// Baseline = median load of recent sessions (≥ 3 of them), else 60 (30 min in Zone 2).
SessionScore scoreSession(SessionFacts s, Iterable<SessionFacts> history) {
  final from = s.start.subtract(const Duration(days: ScoreConfig.historyDays));
  final recent = [
    for (final h in history)
      if (h.id != s.id && h.load != null && h.start.isBefore(s.start) && !h.start.isBefore(from)) h.load!,
  ]..sort();
  final baseline = recent.length >= ScoreConfig.minHistory ? _median(recent) : ScoreConfig.defaultBaseline;

  final estimated = s.load == null;
  final minutes = math.max(s.minutes, 0.0);
  final load = s.load ?? minutes * ScoreConfig.assumedZone;
  final perMinute = minutes <= 0 ? 1.0 : load / minutes;
  final intensity = ((perMinute - 1) / 4 * 100).clamp(0.0, 100.0);
  final volume = baseline <= 0 ? 0.0 : (50 * load / baseline).clamp(0.0, 100.0);
  final score = (ScoreConfig.intensityWeight * intensity + ScoreConfig.volumeWeight * volume).round().clamp(0, 100);
  return SessionScore(score: score, label: ScoreLabel.of(score), intensity: intensity, volume: volume, baseline: baseline, estimated: estimated);
}

double _median(List<double> sorted) {
  final n = sorted.length;
  return n.isOdd ? sorted[n ~/ 2] : (sorted[n ~/ 2 - 1] + sorted[n ~/ 2]) / 2;
}

enum PersonalBest {
  longest('Longest'),
  highestLoad('Highest load'),
  mostTimeInZone('Most time in zone');

  const PersonalBest(this.label);
  final String label;
}

/// Personal bests of [s] among the earlier sessions of the same type (time in zone: among those with the same main zone). A first session of
/// its type has nothing to beat, so it gets none.
Set<PersonalBest> personalBests(SessionFacts s, Iterable<SessionFacts> all) {
  final before = [for (final h in all) if (h.id != s.id && h.type == s.type && h.start.isBefore(s.start)) h];
  if (before.isEmpty) return const {};
  final out = <PersonalBest>{};
  if (before.every((h) => s.durationSec > h.durationSec)) out.add(PersonalBest.longest);
  if (s.load != null && before.every((h) => s.load! > (h.load ?? 0))) out.add(PersonalBest.highestLoad);
  final sameZone = [for (final h in before) if (h.mainZone != null && h.mainZone == s.mainZone) h];
  if (s.mainZoneSec != null && sameZone.isNotEmpty && sameZone.every((h) => s.mainZoneSec! > (h.mainZoneSec ?? 0))) out.add(PersonalBest.mostTimeInZone);
  return out;
}
