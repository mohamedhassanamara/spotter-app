import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/training.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/gamification/domain/xp.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/exercise_info.dart';
import 'package:spotter/features/store/data/credits_repository.dart';
import 'package:spotter/features/store/data/store_keys.dart';
import 'package:spotter/features/store/data/store_repository.dart';
import 'package:spotter/features/store/domain/ego_penalty.dart';
import 'package:spotter/features/store/domain/store_catalog.dart';
import 'package:spotter/features/workout/data/finish_service.dart';
import 'package:spotter/features/workout/data/session_writer.dart';

const _bench = 'Barbell_Bench_Press_-_Medium_Grip';

LoggedSet _set(int reps, {bool override = true, int min = 10, int max = 10}) =>
    LoggedSet(weight: 80, reps: reps, isOverride: override, targetMin: min, targetMax: max);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  group('ego sets: only below the extended range', () {
    test('a 10-rep target allows 9–11: 9 is fine, 8 is ego lifting', () {
      expect(_set(11).isEgoSet, isFalse);
      expect(_set(10).isEgoSet, isFalse);
      expect(_set(9).isEgoSet, isFalse);
      expect(_set(8).isEgoSet, isTrue);
      expect(_set(8, override: false).isEgoSet, isFalse, reason: 'following the suggestion is never ego lifting');
      expect(_set(7, min: 8, max: 12).isEgoSet, isFalse);
      expect(_set(6, min: 8, max: 12).isEgoSet, isTrue);
    });

    test('a clean override is heavier and inside (or above) the range, whatever the effort; it earns bonus XP', () {
      expect(_set(10).isCleanOverride, isTrue);
      expect(LoggedSet(weight: 80, reps: 10, rpe: 10, isOverride: true, targetMin: 8, targetMax: 12, targetRir: 2).isCleanOverride, isTrue);
      expect(_set(9).isCleanOverride, isFalse, reason: 'one short: neither penalized nor rewarded');
      expect(_set(10, override: false).isCleanOverride, isFalse);
      expect(const XpRules().cleanOverrideBonus([_set(10), _set(12), _set(9), _set(8)]), 2 * XpRules.perCleanOverride);
    });
  });

  group('the meter', () {
    test('ego sets add up; clean workouts take points off, more with a clean override; never below 0 or above the cap', () {
      expect(EgoPenaltyRules.next(0, egoSets: 2, cleanOverrides: 0), 2);
      expect(EgoPenaltyRules.next(2, egoSets: 1, cleanOverrides: 3), 3, reason: 'an ego set means no relief that workout');
      expect(EgoPenaltyRules.next(3, egoSets: 0, cleanOverrides: 0), 2);
      expect(EgoPenaltyRules.next(3, egoSets: 0, cleanOverrides: 1), 1);
      expect(EgoPenaltyRules.next(1, egoSets: 0, cleanOverrides: 1), 0);
      expect(EgoPenaltyRules.next(9, egoSets: 5, cleanOverrides: 0), EgoPenaltyRules.maxPoints);
    });

    test('penalties climb: less XP, then no deal, then locked looks, then deductions', () {
      expect(PenaltyTier.of(0), PenaltyTier.none);
      expect(PenaltyTier.of(1), PenaltyTier.xpCut);
      expect(PenaltyTier.of(3), PenaltyTier.noDeal);
      expect(PenaltyTier.of(5), PenaltyTier.lockedLooks);
      expect(PenaltyTier.of(7), PenaltyTier.deductions);
      final top = PenaltyTier.deductions;
      expect([top.cutsXp, top.hidesDeal, top.locksLooks, top.deducts], everyElement(isTrue));
      expect(PenaltyTier.xpCut.hidesDeal, isFalse);
      expect(PenaltyTier.none.xpFactor, 1);
      expect(PenaltyTier.xpCut.xpFactor, lessThan(1));
    });

    test('a workout counts once', () {
      final s = const EgoPenaltyState().after(1, egoSets: 2, cleanOverrides: 0);
      expect(s.after(1, egoSets: 2, cleanOverrides: 0).points, 2);
      expect(EgoPenaltyState.decode(s.encode()).points, 2);
      expect(EgoPenaltyRules.cleanWorkoutsBelow(10, PenaltyTier.xpCut), 5);
    });
  });

  group('in a finished workout', () {
    late AppDatabase db;
    late Map<String, ExerciseInfo> catalog;
    var day = 1;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      await bootstrapDatabase(db);
      catalog = await ExerciseRepository(db).watchCatalog().first;
      day = 1;
    });
    tearDown(() => db.close());

    /// A bench workout of [reps] at 80 kg against a suggestion of 70 (all overrides), 10-rep target.
    Future<SessionSummary> lift(List<int> reps, {double suggested = 70}) async {
      final start = DateTime(2026, 12, day++, 18);
      final end = start.add(const Duration(minutes: 50));
      final id = await writeSession(db, name: 'Upper', startedAt: start, endedAt: end, source: 'app', exercises: [
        WrittenExercise(exerciseId: _bench, suggestedWeight: suggested, sets: [
          for (final (i, r) in reps.indexed) WrittenSet(warmup: false, weight: 80, reps: r, at: start.add(Duration(minutes: 5 + i * 3))),
        ]),
      ]);
      final exIds = [for (final e in await (db.select(db.sessionExercises)..where((t) => t.sessionId.equals(id))).get()) e.id];
      await (db.update(db.workoutSets)..where((t) => t.sessionExerciseId.isIn(exIds)))
          .write(const WorkoutSetsCompanion(targetRepMin: Value(10), targetRepMax: Value(10), targetRir: Value(2)));
      return FinishService(db).finish(sessionId: id, now: end, catalog: catalog, settings: const SettingsModel(), endedAt: end);
    }

    test('clean overrides earn bonus XP and no penalty; one rep short is neutral', () async {
      final s = await lift([10, 10, 9]);
      expect(s.egoSets, 0);
      expect((await lift([10, 10, 10])).penaltyAfter, 0);
      expect(s.xpOverride, 2 * XpRules.perCleanOverride);
      expect(s.xpPenalty, 0);
      expect(s.penaltyAfter, 0);
    });

    test('a short clean workout gives no relief; a short ego workout still counts', () async {
      expect((await lift([8, 10])).penaltyAfter, 1);
      expect((await lift([10, 10, 10])).penaltyAfter, 1);
    });

    test('ego sets raise the meter and cut that workout\'s XP; clean workouts bring it back down', () async {
      final s = await lift([8, 8, 10]);
      expect(s.egoSets, 2);
      expect(s.penaltyAfter, 2);
      expect(s.xpPenalty, greaterThan(0));
      final clean = await lift([10, 10, 10, 10, 10, 10]);
      expect(clean.penaltyAfter, 0, reason: 'a clean workout with clean overrides takes 2 off');
    });

    test('high on the meter: the special Spotter is off and the theme is the default, the choice kept; at the top credits are taken', () async {
      final store = StoreRepository(db);
      final skin = StoreCatalog.all(const []).firstWhere((i) => i.kind == StoreItemKind.mascot).id;
      await store.setCosmetic(CosmeticSlot.skin, skin);
      await db.putSetting(StoreKeys.equippedTheme, 'ember');
      await store.saveEgoPenalty(const EgoPenaltyState(points: 6));
      expect(await store.equippedSkin(), isNull);
      expect((await store.watchCosmetics().first)[CosmeticSlot.skin], isNull);
      expect(await db.getSetting(StoreKeys.equippedTheme), 'ember');

      await CreditsRepository(db).debugAdjustTo(100, DateTime(2026, 12, 1));
      final s = await lift([8, 10, 10]);
      expect(s.penaltyAfter, 7);
      expect(s.creditsPenalty, EgoPenaltyRules.creditsPerEgoSet);
      expect(s.xpPenalty, greaterThanOrEqualTo(EgoPenaltyRules.xpPerEgoSet));

      await store.saveEgoPenalty(const EgoPenaltyState());
      expect(await store.equippedSkin(), skin, reason: 'back on once the penalty is gone');
    });
  });
}
