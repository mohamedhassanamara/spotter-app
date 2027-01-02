// Green, Yellow and Red for every exercise of my routines, from my real Liftoff export: what the coach suggested before (Yellow and
// Red repeated last time) and what it suggests now. Writes docs/LIGHTER_DAYS.md. Skipped unless LIFTOFF_CSV points at the file:
//
//   LIFTOFF_CSV=~/Desktop/DOCS/liftoff_workout_data.csv LIFTOFF_BW=108@2026-04-19,106@2026-10-11 \
//     flutter test test/tool/lighter_day_compare_test.dart
import 'dart:io';
import 'dart:math' as math;

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/bootstrap.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/domain/equipment.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/coach/data/coach_context.dart';
import 'package:spotter/features/coach/domain/suggestion_engine.dart';
import 'package:spotter/features/import/data/liftoff_import_service.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/program/data/program_repository.dart';
import 'package:spotter/features/program/domain/program.dart';
import 'package:spotter/features/ranks/data/ranks_repository.dart';
import 'package:spotter/features/readiness/data/readiness_repository.dart';
import 'package:spotter/features/readiness/domain/readiness.dart';
import 'package:spotter/features/workout/data/history_repository.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final path = Platform.environment['LIFTOFF_CSV']?.replaceFirst('~', Platform.environment['HOME'] ?? '~');

  test('Green, Yellow and Red, before and now → docs/LIGHTER_DAYS.md', () async {
    final now = DateTime(2026, 10, 13, 9);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await bootstrapDatabase(db);
    final weighIns = [
      for (final p in (Platform.environment['LIFTOFF_BW'] ?? '').split(',').where((p) => p.contains('@'))) (double.parse(p.split('@')[0]), DateTime.parse(p.split('@')[1])),
    ];
    for (final (kg, at) in weighIns) {
      await BodyWeightRepository(db).addManual(kg, at: at);
    }
    final service = LiftoffImportService(db), before = await ExerciseRepository(db).watchCatalog().first;
    await service.commit(await service.preview(File(path!).readAsStringSync(), catalog: before), catalog: before, settings: const SettingsModel(), now: now);
    final cat = await ExerciseRepository(db).watchCatalog().first;
    final history = await HistoryRepository(db).load(cat);
    final program = await ProgramRepository.load();
    final loaded = RanksRepository.bodyweightLoadedIds(await RanksRepository.loadStandards(), cat);

    CoachContext coach(int score, ReadinessBand band) => CoachContext(
          history: history,
          readiness: ReadinessResult(
            date: now, score: score, band: band, calibrating: false, baselineDays: 30, combinedZ: 0, reason: '', missing: const [], //
            hrv: const MetricReading(), restingHr: const MetricReading(), sleep: const MetricReading(),
          ),
          overloaded: const {},
          freezes: const {},
          increments: Increments.defaults,
          now: now,
          bodyweight: weighIns.lastOrNull?.$1 ?? 0,
          bodyweightLoaded: loaded,
        );
    final green = coach(70, ReadinessBand.green), yellow = coach(45, ReadinessBand.yellow), red = coach(30, ReadinessBand.red);

    String sets(Suggestion s) => [
          for (final t in s.perSet)
            '${formatKg(t.weight)} × ${t.reps}${t.drop == null ? '' : t.drop!.pause != null ? ' + ${t.drop!.reps} after ${t.drop!.pause} s' : ' + drop ${formatKg(t.drop!.weight)} × ${t.drop!.reps}'}',
        ].join(', ');
    String light(Suggestion s) => s.lighterDay == null ? '${sets(s)} (${s.repeat == null ? 'no recent sets at these reps: as on Green' : 'as last time'})' : '${sets(s)} (**${s.lighterDay!.percent >= 0 ? '+' : ''}${s.lighterDay!.percent} %**)';

    final rows = <String>[], more = <int>[];
    var slots = 0, yellowLighter = 0, redLighter = 0, withDrops = 0;
    for (final r in await RoutineRepository(db).watchRoutines().first) {
      for (final re in r.exercises) {
        final info = cat[re.exerciseId]!, groups = <List<SetPrescription>>[];
        for (final p in prescribeSets(program: program, slotIds: decodeSlots(re.programSlots), sets: re.targetSets)) {
          if (groups.isEmpty || groups.last.first.slotId != p.slotId) groups.add([]);
          groups.last.add(p);
        }
        for (final (g, group) in groups.indexed) {
          final range = group.first.repRange;
          final last = history.logsForRange(info.id, range).where((l) => l.hasWorkingSets).lastOrNull;
          if (last == null) continue;
          Suggestion of(CoachContext c) => c.suggest(info, range, group.length, group.first.targetRir ?? 0, earlierToday: g);
          final a = of(green), y = of(yellow), d = of(red);
          slots++;
          if (y.lighterDay != null) yellowLighter++;
          if (d.lighterDay != null) redLighter++;
          if (d.perSet.any((t) => t.drop != null)) withDrops++;
          for (final s in [y, d]) {
            final l = s.lighterDay;
            if (l == null) continue;
            more.add(l.percent);
            expect(l.work, greaterThanOrEqualTo(l.before - 0.01), reason: info.name);
          }
          rows.add('| ${r.routine.name} · ${re.displayName ?? info.name} ($range) | ${[for (final s in last.workingSets) '${formatKg(s.weight)} × ${s.reps}'].join(', ')} | ${sets(a)} | ${light(y)} | ${light(d)} |');
        }
      }
    }
    more.sort();
    final summary = '$slots exercise slots. Lighter on Yellow: $yellowLighter, on Red: $redLighter ($withDrops of them with drops or a pause). '
        'Work compared with last time: +${more[more.length ~/ 2]} % in the middle, +${more.first} % to +${more.last} % in all.';
    File('docs/LIGHTER_DAYS.md').writeAsStringSync('''
# Yellow and Red days, before and now

Generated by `test/tool/lighter_day_compare_test.dart` from my Liftoff export (history up to 11 Oct; the CSV is not in the repo).
Before, a Yellow or Red day repeated the "Last time" column. The percentage is the work (weight × reps, bodyweight included) compared with last time.

$summary

| Exercise | Last time | Green | Yellow | Red |
|---|---|---|---|---|
${rows.join('\n')}
''');
    // ignore: avoid_print
    print(summary);
    expect(slots, greaterThan(math.max(10, 0)));
  }, skip: path == null ? 'LIFTOFF_CSV is not set' : false, timeout: const Timeout(Duration(minutes: 2)));
}
