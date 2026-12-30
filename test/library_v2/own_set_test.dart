// Our own exercise set: every exercise the app ships has its pictures and steps, and moving an install onto a newer set loses nothing.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/data/library_installer.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';

import '../support/v2_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(loadLibraryMeta);

  Set<String> files(String kind) => {for (final f in Directory('assets/library/$kind').listSync().whereType<File>()) f.uri.pathSegments.last};

  test('a moving and a list picture for every exercise, and no others', () {
    final ids = {for (final i in LibraryMeta.items) i.id, for (final c in LibraryMeta.customs) c.id};
    expect(ids.length, greaterThan(1200));
    expect(files('steps'), {for (final id in ids) '$id.webp'});
    expect(files('small'), {for (final id in ids) '$id.webp'});
    for (final id in ids) {
      final head = String.fromCharCodes(File(LibraryMeta.stepsAsset(id)).openSync().readSync(64));
      expect(head.startsWith('RIFF') && head.contains('ANIM'), isTrue, reason: '$id moves');
      expect(LibraryMeta.hasPicture(id), isTrue);
    }
    expect(LibraryMeta.hasPicture('custom_1'), isFalse);
  });

  test('every exercise has a name and steps; every old id still leads to one', () {
    for (final i in LibraryMeta.items) {
      expect(i.name.trim(), isNotEmpty);
      expect(i.instructions, isNotEmpty, reason: i.name);
      expect(i.aliases, isNot(contains(i.name)));
    }
    for (final c in LibraryMeta.customs) {
      expect(c.instructions, isNotEmpty, reason: c.name);
    }
    for (final to in parseIdMap(File(LibraryMeta.idMapPath).readAsStringSync()).values) {
      expect(LibraryMeta.hasPicture(to), isTrue, reason: to);
    }
  });

  test('nothing of the old picture sources is left in the list', () {
    final text = File(LibraryMeta.assetPath).readAsStringSync().toLowerCase();
    for (final w in ['gymvisual', 'gym visual', '.gif', 'githubusercontent', 'exercisedb']) {
      expect(text, isNot(contains(w)));
    }
    expect(text, contains('mit license'), reason: 'the notice for the exercise data');
  });

  test('an install on the set before: history, favorites, notes, own exercises and edits stay', () async {
    final exports = <String>[];
    final db = AppDatabase(NativeDatabase.memory(), saveExport: (label, json) async => exports.add(label));
    addTearDown(db.close);
    await ExerciseRepository(db).ensureSeeded();
    const bench = 'Barbell_Bench_Press_-_Medium_Grip';
    final shipped = LibraryMeta.customs.first;
    // As the version before left it.
    await db.putSetting(LibraryInstaller.versionKey, '1');
    await (db.update(db.exercises)..where((t) => t.id.equals(bench))).write(const ExercisesCompanion(name: Value('Old name'), isFavorite: Value(true), notes: Value('seat 4')));
    await (db.update(db.exercises)..where((t) => t.id.equals(shipped.id))).write(const ExercisesCompanion(name: Value('My row'), instructions: Value('[]')));
    final mine = await ExerciseRepository(db).createCustom(name: 'Mine', primaryMuscles: ['chest'], secondaryMuscles: [], equipment: null, compound: true);
    await db.customStatement("INSERT INTO sessions (id, name, started_at, status) VALUES (1, 'Push', 1790000000, 'finished')");
    for (final (i, id) in [bench, shipped.id, mine].indexed) {
      await db.customInsert(
          "INSERT INTO session_exercises (id, session_id, exercise_id, position, rep_min, rep_max, target_sets, rest_seconds) VALUES (${i + 1}, 1, '$id', $i, 6, 8, 2, 120)");
      await db.customInsert('INSERT INTO workout_sets (session_exercise_id, position, weight, reps) VALUES (${i + 1}, 0, ${60 + i}, 8)');
    }
    final before = [for (final r in await db.select(db.workoutSets).get()) r.toJson()];
    final count = (await db.select(db.exercises).get()).length;

    final r = (await ExerciseRepository(db).ensureSeeded())!;
    expect(r.backupWritten, isTrue);
    expect(exports, ['library-v${LibraryMeta.version}']);
    expect((r.removed, r.remapped.length, r.toCustom.length), (0, 0, 0));
    final rows = {for (final e in await db.select(db.exercises).get()) e.id: e};
    expect(rows.length, count);
    expect(rows[bench]!.name, LibraryMeta.of(bench)!.name);
    expect((rows[bench]!.isFavorite, rows[bench]!.notes), (true, 'seat 4'));
    expect((rows[shipped.id]!.name, rows[shipped.id]!.isCustom), ('My row', true));
    expect(jsonDecode(rows[shipped.id]!.instructions), shipped.instructions);
    expect((rows[mine]!.name, rows[mine]!.isCustom), ('Mine', true));
    expect([for (final r in await db.select(db.workoutSets).get()) r.toJson()], before);
    expect({for (final e in await db.select(db.sessionExercises).get()) e.exerciseId}, {bench, shipped.id, mine});
    expect(await ExerciseRepository(db).ensureSeeded(), isNull, reason: 'once');
  });

  test('a correction saved on the device by an older version still counts', () {
    final item = LibraryMeta.items.firstWhere((i) => i.hidden);
    LibraryMeta.load(File(LibraryMeta.assetPath).readAsStringSync(),
        fixes: LibraryFix.parseAll(jsonEncode({'overrides': {item.fixKey: {'name': 'Mine now', 'approve': true, 'reject_gif': true}}})));
    expect((LibraryMeta.of(item.id)!.name, LibraryMeta.of(item.id)!.listed), ('Mine now', true));
  });
}
