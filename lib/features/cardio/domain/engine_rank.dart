/// The Engine rank: a cardio identity separate from the lifting ranks.
enum EngineTier {
  spark('Spark'),
  ember('Ember'),
  flame('Flame'),
  blaze('Blaze'),
  inferno('Inferno'),
  nova('Nova'),
  supernova('Supernova');

  const EngineTier(this.label);
  final String label;

  /// Two letters for the side of the chart (Spark and Supernova start the same).
  String get short => this == supernova ? 'SN' : label.substring(0, 2);

  /// Lower bound of this tier's VO2 percentile band.
  double get percentileFrom => EngineRankConfig.bands[index];
  double get percentileTo => EngineRankConfig.bands[index + 1];
}

abstract final class EngineRankConfig {
  /// Percentile bands: Spark < 20, Ember 20–40, Flame 40–60, Blaze 60–75, Inferno 75–90, Nova 90–97, Supernova 97+.
  static const List<double> bands = [0, 20, 40, 60, 75, 90, 97, 100];
}

class EngineRank {
  const EngineRank({required this.tier, required this.level, required this.heat, required this.position});
  final EngineTier tier;

  /// 1–3, or null for Supernova (no levels).
  final int? level;

  /// Progress inside the level, 0–100 degrees.
  final double heat;

  /// Tier × 3 + position inside the tier (0–3): orders ranks and drives the chart.
  final double position;

  static const _roman = ['I', 'II', 'III'];
  String get levelLabel => level == null ? '' : _roman[level! - 1];
  String get name => level == null ? tier.label : '${tier.label} $levelLabel';
  String get progressLabel => '$name · ${heat.round()}° / 100°';

  /// For comparisons ("peak rank"): whole levels only.
  int get ordinal => tier.index * 3 + ((level ?? 3) - 1);
}

/// Rank from a VO2 max percentile (1–99.9): the Engine moves only with VO2 max.
EngineRank engineRankFromPercentile(double percentile) {
  final p = percentile.clamp(0.0, 100.0);
  var t = 0;
  for (var i = 0; i < 7; i++) {
    if (p >= EngineRankConfig.bands[i]) t = i;
  }
  final lo = EngineRankConfig.bands[t], hi = EngineRankConfig.bands[t + 1];
  final f = ((p - lo) / (hi - lo)).clamp(0.0, 1.0);
  return engineRankAt(t * 3 + f * 3);
}

/// The rank at a [EngineRank.position].
EngineRank engineRankAt(double at) {
  final position = at.clamp(0.0, 21.0 - 1e-9);
  final tier = EngineTier.values[(position ~/ 3).clamp(0, 6)];
  final within = position - tier.index * 3;
  if (tier == EngineTier.supernova) {
    return EngineRank(tier: tier, level: null, heat: (within / 3 * 100).clamp(0, 100), position: position);
  }
  final lvl = within.floor().clamp(0, 2);
  return EngineRank(tier: tier, level: lvl + 1, heat: ((within - lvl) * 100).clamp(0, 100), position: position);
}

/// Every step of the Engine ladder, lowest first: Spark I … Nova III, Supernova.
final List<EngineRank> engineSteps = [
  for (final t in EngineTier.values)
    if (t == EngineTier.supernova) EngineRank(tier: t, level: null, heat: 0, position: t.index * 3.0) else for (var l = 1; l <= 3; l++) EngineRank(tier: t, level: l, heat: 0, position: t.index * 3.0 + l - 1),
];

/// Where Supernova, the last step, begins on [EngineRank.position].
const double engineApex = 18;

/// The VO2 max percentile at which [step] begins.
double enginePercentileFrom(EngineRank step) {
  final t = step.tier;
  return t.percentileFrom + (t.percentileTo - t.percentileFrom) * ((step.level ?? 1) - 1) / 3;
}
