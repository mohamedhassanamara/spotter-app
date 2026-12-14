/// Exercises whose load is logged relative to bodyweight.
library;

import '../../../core/domain/load_types.dart';
import 'v2/library_meta.dart';

/// Assisted machines/bands: assistance is logged as negative weight, effective load = bodyweight + weight.
const Set<String> assistedExerciseIds = {'sp_assisted_pull_up_machine', 'sp_assisted_dip_machine', 'Band_Assisted_Pull-Up'};

/// Bodyweight exercises whose dataset equipment isn't "body only" (logged as optional added load).
const Set<String> extraBodyweightExerciseIds = {...assistedExerciseIds, 'Hyperextensions_Back_Extensions'};

/// Assisted: the ids above, or a v2 library entry whose load type is assisted (assisted machines).
bool isAssisted(String exerciseId) => assistedExerciseIds.contains(exerciseId) || LibraryMeta.of(exerciseId)?.load == LoadType.assisted;
