import 'package:flutter/services.dart' show rootBundle;

import 'core/content.dart';
import 'core/db/data_fixes.dart';
import 'core/db/database.dart';
import 'core/domain/units.dart';
import 'core/domain/weight_step.dart';
import 'core/settings/app_settings.dart';
import 'core/theme/active_theme.dart';
import 'core/theme/theme_registry.dart';
import 'features/store/data/store_providers.dart' show shownTheme;
import 'features/coach/data/gym_repository.dart';
import 'features/library/data/exercise_repository.dart';
import 'features/library/domain/muscle_mapping.dart';
import 'features/program/data/program_repository.dart';
import 'features/ranks/data/rank_exclusions.dart';
import 'features/tutorials/data/edb_v2/edb_mapping_repository.dart';
import 'features/workout/data/history_repository.dart';

/// Work that must finish before the first frame (shared by main() and the integration tests): the
/// muscle contributions table, the exercise library, then the start-up data fixes.
Future<void> bootstrapDatabase(AppDatabase db) async {
  if (!ExerciseMuscleTable.isLoaded) ExerciseMuscleTable.load(await rootBundle.loadString('assets/exercise_muscles.json'));
  // Library v2: the bundled library, and on an existing install the one-time migration onto it (full export written first).
  await ExerciseRepository(db).ensureSeeded();
  await ProgramRepository.ensureMyRoutinesInstalled(db);
  await ProgramRepository.ensureCanonicalWeek(db);
  await ProgramRepository.ensureProgramSupersets(db);
  await ProgramRepository.ensureRoutineSetCounts(db);
  await ProgramRepository.ensureSingleArmReverseFly(db);
  await DataFixes.runAll(db);
  await HistoryRepository.markSavedValuesFixed(db, DateTime.now());
  await GymRepository.ensureSmallestPlate(db);
  await RankExclusions.ensureMigrated(db);
  if (await Content.ownerText(EdbMappingRepository.assetPath) case final edb?) await EdbMappingRepository(db).seedFromAsset(edb, now: DateTime.now());
  // The unit weights are written in, before anything is written.
  Units.weight = await db.getSetting(SettingsModel.kWeightUnit) == 'lb' ? WeightUnit.lb : WeightUnit.kg;
  // The equipped theme, before the first frame (themes are data files: assets/themes/).
  await ThemeRegistry.load();
  ActiveTheme.equip(await shownTheme(db));
}
