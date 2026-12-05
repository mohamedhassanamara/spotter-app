import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spotter/core/db/database.dart';
import 'package:spotter/features/library/data/exercise_repository.dart';
import 'package:spotter/features/library/domain/v2/library_meta.dart';
import 'package:spotter/features/tutorials/data/media_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('library v2 media: every library exercise its own GIF from the pinned commit; customs and rejected GIFs none', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final ex = ExerciseRepository(db);
    await ex.ensureSeeded();
    final catalog = await ex.watchCatalog().first;
    final repo = MediaRepository(db);
    await repo.ensureMatched(catalog, now: DateTime(2026, 12, 5));
    final rows = {for (final r in await db.select(db.mediaMatches).get()) r.exerciseId: r};
    expect(rows.length, catalog.length);
    expect(LibraryMeta.mediaBase, contains('/hasaneyldrm/exercises-dataset/7455efae41b330c265e7cd4b78dfa848e7ce5ebd/'), reason: 'pinned commit, never a branch');
    for (final e in catalog.values) {
      final item = e.isCustom ? null : LibraryMeta.of(e.id);
      final r = rows[e.id]!;
      if (item == null || item.rejectGif) {
        expect(r.gifUrl, isNull, reason: '${e.name}: silhouette');
      } else {
        expect(r.edbId, item.media, reason: e.name);
        expect(r.gifUrl, '${LibraryMeta.mediaBase}videos/${item.file}.gif');
        expect(LibraryMeta.mediaOfUrl(r.gifUrl!), item.media);
      }
    }
    // Routine exercises play bundled GIFs.
    for (final i in LibraryMeta.items.where((i) => i.routine && !i.rejectGif)) {
      expect(i.gifBundled, isTrue, reason: i.name);
    }
  });
}
