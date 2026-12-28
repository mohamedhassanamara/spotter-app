// The file another Spotter exports comes into this one whole, once, and only when it can be trusted.
import 'dart:convert';

import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/settings/app_settings.dart';
import '../support/seed_generator.dart';
import 'package:spotter/features/export/data/export_service.dart';
import 'package:spotter/features/import/data/spotter_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/program/data/starter_plan_installer.dart';
import 'package:spotter/features/program/domain/starter_plans.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/domain/set_targets.dart';

final now = DateTime(2026, 10, 12, 9);

Future<AppDatabase> fresh() async {
  final db = AppDatabase(NativeDatabase.memory());
  addTearDown(db.close);
  await ExerciseRepository(db).ensureSeeded();
  return db;
}

Map<String, dynamic> roundTrip(Map<String, Object?> doc) => SpotterImportService.parse(jsonEncode(doc));

/// What must survive the trip: the export without the ids of rows nothing refers to.
Object? comparable(Object? v) => switch (v) {
      final Map<dynamic, dynamic> m => {
          for (final e in m.entries)
            if (!const {'exported_at', 'set_id', 'session_exercise_id'}.contains(e.key)) e.key: comparable(e.value),
        },
      final List<dynamic> l => [for (final x in l) comparable(x)],
      _ => v,
    };

/// A superset's number is only a label: number them by first appearance, so the same exercises must still be paired.
List<dynamic> pairs(List<dynamic> routines) {
  final seen = <int, int>{};
  return [
    for (final r in routines.cast<Map<String, dynamic>>())
      {
        ...r,
        'exercises': [
          for (final e in (r['exercises'] as List).cast<Map<String, dynamic>>())
            {...e, 'superset_group': switch (e['superset_group']) { final int g => seen[g] ??= seen.length, _ => null }},
        ],
      },
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Map<String, dynamic> file;

  setUpAll(() async {
    final db = AppDatabase(NativeDatabase.memory());
    final exercises = ExerciseRepository(db);
    await exercises.ensureSeeded();
    await SeedGenerator(db).seed(now: now, catalog: await exercises.watchCatalog().first, settings: const SettingsModel());
    // A routine with sets of its own and replacements travels too.
    final routines = RoutineRepository(db), catalog = await exercises.watchCatalog().first;
    await routines.addExercise(await routines.create('By hand'), catalog['Barbell_Bench_Press_-_Medium_Grip']!, const SettingsModel());
    final row = (await routines.watchRoutines().first).last.exercises.single;
    await routines.setTargets(row, const [PlannedSet(4, 6, 0), PlannedSet(4, 6, 1), PlannedSet(20, 20, 0)]);
    await routines.setAlternatives(row, ['Dumbbell_Bench_Press', 'Leverage_Chest_Press']);
    await db.putSetting('default_rir', '1');
    await db.putSetting('fake_health', 'true');
    file = roundTrip(await ExportService(db).buildJson(now));
    await db.close();
  });

  test('into an empty app everything arrives, value for value', () async {
    final db = await fresh();
    await StarterPlanInstaller(db).install(StarterPlan.fullBody, now: now);
    final service = SpotterImportService(db);
    final p = await service.preview(file);
    expect(p.workouts, greaterThan(40));
    expect(p.fresh, p.workouts);
    final r = await service.import(file, now: now);
    expect(r.everything, isTrue);
    expect(r.workouts, p.workouts);

    final hand = (await RoutineRepository(db).watchRoutines().first).last.exercises.single;
    expect(PlannedSet.decodeAll(hand.setTargets), const [PlannedSet(4, 6, 0), PlannedSet(4, 6, 1), PlannedSet(20, 20, 0)]);
    expect(decodeAlternatives(hand.alternatives), ['Dumbbell_Bench_Press', 'Leverage_Chest_Press']);
    final again = roundTrip(await ExportService(db).buildJson(now));
    for (final k in ['sessions', 'routines', 'readiness_days', 'xp_events', 'achievements', 'store', 'cardio_sessions']) {
      Object? view(Map<String, dynamic> d) => comparable(k == 'routines' ? pairs(d[k] as List) : d[k]);
      expect(view(again), view(file), reason: k);
    }
    expect((again['bodyweights'] as List).length, (file['bodyweights'] as List).length);
    expect(again['settings'], containsPair('default_rir', '1'));
    expect(await db.getSetting('fake_health'), isNull, reason: 'only the settings that belong to a person travel');
  });

  test('importing the same file twice adds nothing', () async {
    final db = await fresh();
    final service = SpotterImportService(db);
    await service.import(file, now: now);
    final before = await db.exportAllTables();
    expect((await service.preview(file)).fresh, 0);
    final r = await service.import(file, now: now);
    expect((r.workouts, r.sets, r.routines, r.everything), (0, 0, 0, false));
    Object? tables(String s) => (jsonDecode(s) as Map<String, dynamic>)..remove('exportedAt');
    expect(tables(await db.exportAllTables()), tables(before));
  });

  test('into an app in use only training is added; XP and credits stay as they were', () async {
    final db = await fresh();
    await db.into(db.sessions).insert(SessionsCompanion.insert(name: 'Mine', startedAt: DateTime(2026, 10, 11, 7), endedAt: Value(DateTime(2026, 10, 11, 8)), status: const Value('finished')));
    final r = await SpotterImportService(db).import(file, now: now);
    expect(r.everything, isFalse);
    expect(await db.select(db.xpEvents).get(), isEmpty);
    expect(await db.select(db.creditLedger).get(), isEmpty);
    final all = await db.select(db.sessions).get();
    expect(all.length, r.workouts + 1);
    expect(all.where((s) => s.name == 'Mine'), hasLength(1));
    expect(all.fold<int>(0, (n, s) => n + s.xpEarned), 0);
  });

  test('a running workout is never touched', () async {
    final db = await fresh();
    await db.into(db.sessions).insert(SessionsCompanion.insert(name: 'Now', startedAt: now));
    await expectLater(SpotterImportService(db).import(file, now: now), throwsA(isA<SpotterImportException>()));
    expect(await db.select(db.sessions).get(), hasLength(1));
  });

  test('a file that breaks half way changes nothing', () async {
    final db = await fresh();
    final broken = jsonDecode(jsonEncode(file)) as Map<String, dynamic>;
    ((broken['sessions'] as List).last as Map<String, dynamic>)['started_at'] = 'yesterday';
    final before = await db.exportAllTables();
    await expectLater(SpotterImportService(db).import(broken, now: now), throwsA(anything));
    expect((jsonDecode(await db.exportAllTables()) as Map<String, dynamic>)['tables'], (jsonDecode(before) as Map<String, dynamic>)['tables']);
  });

  test('other files are refused in plain words', () {
    for (final bad in ['nope', '[]', '{"app":"other","sessions":[]}', '{"app":"spotter","schema_version":99,"sessions":[]}']) {
      expect(() => SpotterImportService.parse(bad), throwsA(isA<SpotterImportException>()));
    }
  });
}
