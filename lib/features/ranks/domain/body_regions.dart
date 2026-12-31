import '../../../core/domain/muscles.dart';

/// How a body-map part is drawn.
enum RegionRole {
  /// One of the 20 ranking muscles.
  muscle,

  /// Neck and tibialis: real muscles we don't rank, rendered neutral.
  neutral,

  /// Head, hair, hands, feet, knees, ankles: the silhouette.
  structure,
}

/// What each part of the drawn body is.
const Map<String, Muscle> bodySlugToMuscle = {
  'upper-chest': Muscle.upperChest,
  'lower-chest': Muscle.lowerChest,
  'front-delt': Muscle.frontDelt,
  'middle-delt': Muscle.middleDelt,
  'rear-delt': Muscle.rearDelt,
  'upper-back': Muscle.upperBack,
  'lats': Muscle.lats,
  'gluteal': Muscle.glutes,
  'abductors': Muscle.abductors,
  'abs': Muscle.abdominals,
  'obliques': Muscle.obliques,
  'biceps': Muscle.biceps,
  'triceps': Muscle.triceps,
  'forearm': Muscle.forearms,
  'trapezius': Muscle.traps,
  'lower-back': Muscle.lowerBack,
  'quadriceps': Muscle.quadriceps,
  'hamstring': Muscle.hamstrings,
  'calves': Muscle.calves,
  'adductors': Muscle.adductors,
};

const Set<String> neutralBodySlugs = {'neck', 'tibialis'};

RegionRole roleForSlug(String slug) {
  if (bodySlugToMuscle.containsKey(slug)) return RegionRole.muscle;
  if (neutralBodySlugs.contains(slug)) return RegionRole.neutral;
  return RegionRole.structure;
}

/// Which view (front/back) shows a muscle best, for thumbnails and deep links.
bool muscleOnBack(Muscle m) => const {
      Muscle.triceps,
      Muscle.hamstrings,
      Muscle.glutes,
      Muscle.calves,
      Muscle.abductors,
      Muscle.rearDelt,
      Muscle.lats,
      Muscle.upperBack,
      Muscle.traps,
      Muscle.lowerBack,
    }.contains(m);

/// Working sets in the last 7 days vs. the weekly average of the 4 weeks before.
class GroupVolume {
  const GroupVolume({required this.recentSets, required this.weeklyAverage, this.helpingSets = 0, this.helpingAverage = 0});

  /// Sets of the lifts that train it directly (it does at least half the work).
  final int recentSets;
  final double weeklyAverage;

  /// Sets of the lifts it only helps with (rows and pulldowns for the traps). They tire it, so they count, at [helpingShare] each.
  final int helpingSets;
  final double helpingAverage;

  static const double helpingShare = 0.5;

  double get sets => recentSets + helpingSets * helpingShare;
  double get usual => weeklyAverage + helpingAverage * helpingShare;

  /// This week ÷ the usual week; null when there's no 4-week baseline.
  double? get ratio => usual > 0 ? sets / usual : null;

  /// The coach's own load rule looks at the direct sets only.
  bool get coachEasesOff => weeklyAverage > 0 && recentSets / weeklyAverage > 1.5;
}

enum VolumeLevel { none, under, low, onTrack, high, new_ }

/// Heatmap buckets. Under < 50 % of the usual week, low < 85 %, on track ≤ 150 %, high above that
/// (the 1.5× of the readiness load modifier, which looks at the direct sets alone).
VolumeLevel volumeLevel(GroupVolume? v) {
  if (v == null || (v.sets == 0 && v.usual == 0)) return VolumeLevel.none;
  final r = v.ratio;
  if (r == null) return VolumeLevel.new_;
  if (r < 0.5) return VolumeLevel.under;
  if (r < 0.85) return VolumeLevel.low;
  if (r <= 1.5) return VolumeLevel.onTrack;
  return VolumeLevel.high;
}
