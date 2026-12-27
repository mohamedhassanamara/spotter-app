import 'dart:convert';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/app_providers.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/settings/app_settings.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/widgets/data/widget_sync.dart';
import 'package:spotter/features/workout/data/routine_repository.dart';
import 'package:spotter/features/workout/presentation/workout_actions.dart';

import '../support/library_ids.dart';

class _Writer implements WidgetWriter {
  final written = <(Map<String, Object?>, Set<String>)>[];
  @override
  Future<bool> write(String json, Map<String, Uint8List> images) async {
    written.add(((jsonDecode(json) as Map).cast<String, Object?>(), images.keys.toSet()));
    return true;
  }

  @override
  void onLink(void Function(String path) open) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('the widgets get the next workout, then the running one; pictures only when they changed; nothing when nothing did', () async {
    final db = AppDatabase(NativeDatabase.memory()), writer = _Writer();
    addTearDown(db.close);
    final exercises = ExerciseRepository(db);
    await exercises.ensureSeeded();
    final catalog = await exercises.watchCatalog().first, routines = RoutineRepository(db);
    final id = await routines.create('Arms');
    await routines.addExercise(id, catalog[v2('Barbell_Curl')]!, const SettingsModel());
    final c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      widgetWriterProvider.overrideWithValue(writer),
      clockProvider.overrideWithValue(() => DateTime(2026, 12, 1, 18)),
    ]);
    addTearDown(c.dispose);
    final sync = c.read(widgetSyncProvider)..start();
    for (final ProviderListenable<Object?> p in [routinesProvider, catalogProvider, historyProvider, gymEquipmentProvider, bodyweightLoadedIdsProvider]) {
      c.listen(p, (_, _) {});
    }
    c.listen(activeSessionProvider, (_, _) {});
    await c.read(routinesProvider.future);
    await c.read(historyProvider.future);
    await pumpEventQueue();
    await sync.flush();
    final (first, pictures) = writer.written.last;
    expect((first['next']! as Map)['name'], 'Arms');
    expect(first['active'], isNull);
    expect(pictures, {'emblem.png', 'spotter.png'});

    final n = writer.written.length;
    await sync.flush();
    expect(writer.written.length, n);

    await prepareWorkout(c.read, routine: (await c.read(routinesProvider.future)).single);
    await pumpEventQueue();
    await sync.flush();
    final (second, again) = writer.written.last;
    expect((second['active']! as Map)['name'], 'Arms');
    expect((second['active']! as Map)['done'], 0);
    expect(again, isEmpty);
  });
}
