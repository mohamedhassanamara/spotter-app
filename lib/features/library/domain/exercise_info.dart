import '../../../core/domain/equipment.dart';
import '../../../core/domain/muscles.dart';
import '../../../core/domain/training.dart';
import 'muscle_mapping.dart';

/// Pure view of an exercise from the catalogue.
class ExerciseInfo {
  ExerciseInfo({
    required this.id,
    required this.name,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.equipment,
    required this.level,
    required this.mechanic,
    required this.category,
    required this.instructions,
    required this.images,
    required this.isCustom,
    required this.isFavorite,
    required this.notes,
    this.extraImages = const [],
    this.source,
    this.edbV1Id,
    this.credits = const [],
  })  : targets = targetsFor(id, name, primaryMuscles, secondaryMuscles),
        equipmentKind = EquipmentKind.fromDataset(equipment);

  final String id;
  final String name;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
  final String? equipment;
  final String? level;
  final String? mechanic;
  final String? category;
  final List<String> instructions;
  final List<String> images;
  final bool isCustom;
  final bool isFavorite;
  final String? notes;

  /// Legacy (v1 libraries' photo URLs); always empty since library v2: no photos of real people.
  final List<String> extraImages;

  /// library (v2) | custom.
  final String? source;

  /// The library entry's media id (same ids as ExerciseDB V1).
  final String? edbV1Id;

  /// Legacy per-exercise credits (empty since library v2; the library's credits are in Settings → About).
  final List<Map<String, dynamic>> credits;

  final MuscleTargets targets;
  final EquipmentKind equipmentKind;

  /// Compounds default to 6–10 reps, everything else to 10–15.
  bool get isCompound => mechanic == 'compound';

  RepRange defaultRange({RepRange compound = RepRange.compound, RepRange isolation = RepRange.isolation}) =>
      isCompound ? compound : isolation;


  /// The main muscles, in the app's 20-muscle vocabulary (strongest first).
  String get muscleSummary {
    if (!targets.isEmpty) return targets.ranked.take(3).map((m) => m.key.label).join(', ');
    final all = [...primaryMuscles, ...secondaryMuscles];
    return all.isEmpty ? 'No muscles listed' : all.take(3).join(', ');
  }
}
