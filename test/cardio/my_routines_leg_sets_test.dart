import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/cardio/domain/leg_days.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';

/// The owner's routines (assets/programs/my_routines.json) run through the leg-day rule; the table is written to
/// docs/cardio/MY_ROUTINES_LEG_SETS.md for the report.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('leg sets per routine of the owner\'s program', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final ex = ExerciseRepository(db);
    await ex.ensureSeeded(
      jsonOverride: File('assets/exercises.json').readAsStringSync(),
      extraJsonOverride: File('assets/extra_exercises.json').readAsStringSync(),
      sourcesJsonOverride: File('assets/library_sources.json').readAsStringSync(),
    );
    final catalog = await ex.watchCatalog().first;
    final program = jsonDecode(File('assets/programs/my_routines.json').readAsStringSync()) as Map<String, dynamic>;
    final out = StringBuffer('# Leg sets per routine (threshold $defaultLegSetThreshold)\n\nWeighted leg working sets from the exercise → muscle contributions (quads, hamstrings, glutes, calves, adductors, abductors).\n\n| Routine | Weighted leg sets | Leg day? | Leg exercises |\n|---|---|---|---|\n');
    var legDays = 0;
    for (final r in program['routines'] as List<dynamic>) {
      final routine = r as Map<String, dynamic>;
      final inputs = <LegSetInput>[];
      final legEx = <String>[];
      for (final e in routine['exercises'] as List<dynamic>) {
        final m = e as Map<String, dynamic>;
        final info = catalog[m['exercise_id'] as String];
        expect(info, isNotNull, reason: 'exercise ${m['exercise_id']} is in the library');
        final input = LegSetInput(exerciseId: info!.id, sets: m['sets'] as int, targets: info.targets);
        inputs.add(input);
        final one = weightedLegSets([LegSetInput(exerciseId: info.id, sets: 1, targets: info.targets)]);
        if (one > 0) legEx.add('${m['name']} ×${m['sets']}');
      }
      final sets = weightedLegSets(inputs);
      final leg = isLegDay(sets);
      if (leg) legDays++;
      out.writeln('| ${routine['name']} | ${sets.toStringAsFixed(1)} | ${leg ? '**yes**' : 'no'} | ${legEx.isEmpty ? '–' : legEx.join(', ')} |');
      stdout.writeln('LEGSETS ${legDayLabel(routine['name'] as String, sets)}');
    }
    Directory('docs/cardio').createSync(recursive: true);
    File('docs/cardio/MY_ROUTINES_LEG_SETS.md').writeAsStringSync(out.toString());
    expect(legDays, greaterThanOrEqualTo(1), reason: 'the program has a leg day');
  });
}
