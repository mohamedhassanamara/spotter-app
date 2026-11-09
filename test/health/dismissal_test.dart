import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/core/providers.dart' show clockProvider, databaseProvider;
import 'package:spotter/features/cardio/data/cardio_health_source.dart';
import 'package:spotter/features/cardio/data/cardio_providers.dart';
import 'package:spotter/features/health_import/data/health_import_service.dart';

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  late AppDatabase db;
  late ProviderContainer c;
  var now = DateTime(2026, 11, 9, 20);
  HealthWorkout hw(String id, int daysAgo) => HealthWorkout(id: id, type: 'strength', label: 'Traditional Strength Training', kind: 'strength', start: DateTime(2026, 11, 9 - daysAgo, 17), end: DateTime(2026, 11, 9 - daysAgo, 18), source: 'watch');

  setUp(() {
    now = DateTime(2026, 11, 9, 20);
    db = AppDatabase(NativeDatabase.memory());
    c = ProviderContainer(overrides: [
      databaseProvider.overrideWithValue(db),
      clockProvider.overrideWithValue(() => now),
      cardioHealthSourceProvider.overrideWithValue(FakeCardioHealthSource(healthWorkouts: [hw('a', 0), hw('b', 1), hw('old', 20)])),
    ]);
    c.listen(unlinkedTodayProvider, (_, _) {});
  });
  tearDown(() async {
    c.dispose();
    await db.close();
  });

  test('"Not now" hides the card for a day, then it comes back while the workout is unlinked and recent', () async {
    final svc = c.read(healthImportProvider);
    expect((await c.read(unlinkedTodayProvider.future))?.id, 'a');
    await svc.snooze('a');
    c.invalidate(unlinkedTodayProvider);
    expect((await c.read(unlinkedTodayProvider.future))?.id, 'b', reason: 'only that one is snoozed; the next unlinked workout is offered');
    expect((await svc.unlinked()).map((w) => w.id), containsAll(['a', 'b']), reason: 'the import list still has it');
    now = now.add(const Duration(hours: 25));
    c.invalidate(unlinkedTodayProvider);
    expect((await c.read(unlinkedTodayProvider.future))?.id, 'a', reason: 'back after 24 h');
  });

  test('the next app open also ends "Not now"', () async {
    final svc = c.read(healthImportProvider);
    await svc.snooze('a');
    await svc.onLaunch();
    expect((await svc.snoozed()), isEmpty);
  });

  test('"Don\'t ask about this one" hides only that workout, and Restore brings it back', () async {
    final svc = c.read(healthImportProvider);
    await svc.hide('a');
    expect((await svc.unlinked()).map((w) => w.id), ['b']);
    expect((await svc.ignored()).map((w) => w.id), ['a']);
    await svc.restore('a');
    expect((await svc.unlinked()).map((w) => w.id), ['a', 'b']);
    expect(await svc.ignored(), isEmpty);
  });

  test('migration: an existing dismissal is reset once, later ones stay', () async {
    final svc = c.read(healthImportProvider);
    await db.putSetting('health_hidden', '["a","b"]'); // what the old version left behind
    await svc.onLaunch();
    expect((await svc.unlinked()).map((w) => w.id), ['a', 'b'], reason: 'the missed workouts are back');
    await svc.hide('a');
    await svc.onLaunch();
    expect((await svc.unlinked()).map((w) => w.id), ['b'], reason: 'a deliberate ignore survives later launches');
  });

  test('the History badge counts every unlinked strength or cardio workout of the last 14 days', () async {
    expect(await c.read(unlinkedCountProvider.future), 2);
  });
}
