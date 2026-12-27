import 'achievements.dart';

/// One achievement that levels up: every step on the same metric, lowest first (Workouts: 1, 25, 100, 250). The steps stay what is
/// unlocked, stored and paid; a track only shows them as one.
class AchievementTrack {
  const AchievementTrack(this.type, this.steps);
  final AchievementType type;
  final List<TrackStep> steps;

  /// How it is stored when equipped.
  String get id => type.name;
  String get name => trackName(type);
  AchievementCategory get category => steps.first.def.category;

  /// The stage reached: 0 (nothing yet) … [stages]. A higher step held on its own counts for the ones under it.
  int get stage => steps.lastIndexWhere((s) => s.unlockedAt != null) + 1;
  int get stages => steps.length;
  bool get started => stage > 0;
  bool get complete => stage == stages;

  /// The step held now, and the one being worked on (null at the top).
  TrackStep? get current => started ? steps[stage - 1] : null;
  TrackStep? get next => complete ? null : steps[stage];
}

class TrackStep {
  const TrackStep(this.def, this.unlockedAt, this.progress);
  final AchievementDef def;
  final DateTime? unlockedAt;

  /// 0..1 of its threshold.
  final double progress;
}

/// The steps grouped by what they measure, in the order the definitions first name each metric.
List<AchievementTrack> buildTracks(Iterable<TrackStep> steps) {
  final by = <AchievementType, List<TrackStep>>{};
  for (final s in steps) {
    (by[s.def.type] ??= []).add(s);
  }
  int order(TrackStep a, TrackStep b) {
    final p = (a.def.param ?? 0).compareTo(b.def.param ?? 0);
    return p != 0 ? p : a.def.threshold.compareTo(b.def.threshold);
  }

  return [for (final e in by.entries) AchievementTrack(e.key, e.value..sort(order))];
}

String trackName(AchievementType t) => switch (t) {
      AchievementType.sessions => 'Workouts',
      AchievementType.streakDays => 'Streak',
      AchievementType.prs => 'Records',
      AchievementType.totalVolumeKg => 'Volume',
      AchievementType.totalSets => 'Sets',
      AchievementType.maxSessionVolumeKg => 'Big day',
      AchievementType.level => 'Level',
      AchievementType.bestExerciseTier => 'Best lift',
      AchievementType.overallTier => 'Overall rank',
      AchievementType.musclesAtTier => 'Gold muscles',
      AchievementType.regionsAtTier => 'Whole body',
      AchievementType.musclesRanked => 'Muscle map',
      AchievementType.distinctExercises => 'Explorer',
      AchievementType.greenSessions => 'Green days',
      AchievementType.sleepStreak => 'Sleep streak',
      AchievementType.fullProgramWeeks => 'Full weeks',
      AchievementType.zone2Hours => 'Easy hours',
      AchievementType.vo2Gain => 'VO2 max',
      AchievementType.importedSessions => 'Cardio',
      AchievementType.planSessions => 'Plan sessions',
      AchievementType.planWeeks => 'Cardio weeks',
      AchievementType.plansDone => 'Cardio plan',
      AchievementType.hybridAthlete => 'Hybrid athlete',
    };

/// Badges a card can carry.
const maxEquippedBadges = 3;

/// The stored form of the equipped badges (`sessions,prs`), unknown and repeated ids dropped.
List<String> parseBadges(String? raw) => [
      for (final id in {...?raw?.split(',')})
        if (AchievementType.values.any((t) => t.name == id)) id,
    ].take(maxEquippedBadges).toList();
