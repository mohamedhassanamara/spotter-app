import 'rewards.dart';

/// The year in four seasons of three months. A season's progress is the days you trained in it (lifting or cardio, each calendar day
/// once); four chests along the way open when the season ends, and are claimed then (or any time after).
class Season {
  const Season(this.year, this.quarter);

  /// The season [day] falls in.
  factory Season.of(DateTime day) => Season(day.year, (day.month - 1) ~/ 3 + 1);

  /// `2026-4`.
  factory Season.parse(String key) {
    final p = key.split('-');
    return Season(int.parse(p[0]), int.parse(p[1]));
  }

  final int year;

  /// 1–4.
  final int quarter;

  String get key => '$year-$quarter';

  static const names = ['Frost', 'Bloom', 'Blaze', 'Harvest'];
  String get name => names[quarter - 1];
  String get label => '$name Season $year';

  DateTime get start => DateTime(year, (quarter - 1) * 3 + 1);

  /// The first day after the season.
  DateTime get end => DateTime(year, quarter * 3 + 1);

  int get lengthDays => _utc(end).difference(_utc(start)).inDays;

  static DateTime _utc(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
  bool endedBy(DateTime now) => !now.isBefore(end);

  Season get previous => quarter == 1 ? Season(year - 1, 4) : Season(year, quarter - 1);
  Season get next => quarter == 4 ? Season(year + 1, 1) : Season(year, quarter + 1);

  /// The three months (first day of each).
  List<DateTime> get months => [for (var i = 0; i < 3; i++) DateTime(year, (quarter - 1) * 3 + 1 + i)];

  /// Whole days until the season ends (0 on its last day).
  int daysLeft(DateTime now) {
    final left = _utc(end).difference(_utc(now)).inDays - 1;
    return left < 0 ? 0 : left;
  }

  @override
  bool operator ==(Object other) => other is Season && other.year == year && other.quarter == quarter;
  @override
  int get hashCode => Object.hash(year, quarter);
}

/// One chest on a season's track.
class SeasonChest {
  const SeasonChest({required this.index, required this.days, required this.name, required this.rarity, required this.reward});
  final int index;

  /// Training days in the season that open it.
  final int days;
  final String name;
  final Rarity rarity;
  final RewardBundle reward;

  String claimKey(Season s) => 'season:${s.key}:$index';
}

/// The title the top chest of [s] gives.
String seasonTitleId(Season s) => 'title:season_${s.year}_${s.quarter}';

/// `Frost 2026 Champion`, from a [seasonTitleId]; null for other ids.
String? seasonTitleName(String id) {
  final m = RegExp(r'^title:season_(\d{4})_([1-4])$').firstMatch(id);
  if (m == null) return null;
  return '${Season.names[int.parse(m.group(2)!) - 1]} ${m.group(1)} Champion';
}

/// The four chests of [s]: about one workout a week opens the first, four a week all of them.
List<SeasonChest> seasonChests(Season s) => [
      const SeasonChest(index: 0, days: 12, name: 'Bronze chest', rarity: Rarity.common, reward: RewardBundle(credits: 50, items: ['boost:x15_3w'])),
      const SeasonChest(index: 1, days: 25, name: 'Silver chest', rarity: Rarity.rare, reward: RewardBundle(credits: 100, items: ['boost:x2_24h'])),
      const SeasonChest(index: 2, days: 38, name: 'Gold chest', rarity: Rarity.epic, reward: RewardBundle(credits: 175, items: ['shield', 'boost:x2_24h'])),
      SeasonChest(
        index: 3,
        days: 50,
        name: 'Diamond chest',
        rarity: Rarity.legendary,
        reward: RewardBundle(credits: 300, items: const ['boost:x3_24h'], unlocks: [seasonTitleId(s)]),
      ),
    ];

/// Training days of [s]: each calendar day with a workout or an imported cardio session, once.
Set<DateTime> seasonTrainingDays(Season s, Iterable<DateTime> starts) => {
      for (final t in starts)
        if (s.contains(t)) DateTime(t.year, t.month, t.day),
    };
