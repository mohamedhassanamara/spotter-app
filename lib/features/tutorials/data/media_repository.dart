import 'package:drift/drift.dart';

import '../../../core/db/database.dart';
import '../../library/data/library_media.dart';
import '../../library/domain/exercise_info.dart';
import '../../library/domain/v2/library_meta.dart';

/// Bump when what an exercise shows changes, so the rows are rewritten.
const int mediaMatchVersion = 5; // v5: library v2, every exercise shows its own GIF (bundled or from the pinned dataset commit); customs a silhouette

/// One row per exercise in media_matches: the library entry's own GIF, or none (custom exercises, rejected GIFs) and the
/// silhouette with the exercise's muscles lit. No guessing, no hotlinks, no photos of real people.
class MediaRepository {
  MediaRepository(this._db);
  final AppDatabase _db;

  static const _versionKey = 'media_match_version';

  static MediaMatchesCompanion rowFor(String exerciseId, DateTime now) {
    final item = LibraryMeta.of(exerciseId);
    final ok = item != null && item.hasGif;
    return MediaMatchesCompanion.insert(
      exerciseId: exerciseId,
      edbId: Value(ok ? item.media : null),
      edbName: Value(ok ? item.sourceName : null),
      gifUrl: Value(ok ? LibraryMeta.gifUrl(item) : null),
      confidence: Value(ok ? 1 : 0),
      source: const Value('library'),
      updatedAt: now,
    );
  }

  /// Writes the rows for exercises that have none (new customs) or all of them after a version bump.
  Future<void> ensureMatched(Map<String, ExerciseInfo> catalog, {required DateTime now}) async {
    final version = int.tryParse(await _db.getSetting(_versionKey) ?? '') ?? 0;
    final existing = {for (final r in await _db.select(_db.mediaMatches).get()) r.exerciseId};
    final todo = version == mediaMatchVersion ? catalog.keys.where((id) => !existing.contains(id)).toList() : catalog.keys.toList();
    if (todo.isNotEmpty) {
      await _db.batch((b) {
        if (version != mediaMatchVersion) b.deleteWhere(_db.mediaMatches, (t) => t.exerciseId.isNotIn(catalog.keys));
        for (final id in todo) {
          final row = rowFor(id, now);
          b.insert(_db.mediaMatches, row, onConflict: DoUpdate((_) => row));
        }
      });
    }
    if (version != mediaMatchVersion) await _db.putSetting(_versionKey, '$mediaMatchVersion');
  }

  /// Rewrites one exercise's row (after a Library review fix).
  Future<void> refresh(String exerciseId, {required DateTime now}) {
    final row = rowFor(exerciseId, now);
    return _db.into(_db.mediaMatches).insert(row, onConflict: DoUpdate((_) => row));
  }

  Stream<MediaMatchRow?> watchMatch(String exerciseId) =>
      (_db.select(_db.mediaMatches)..where((t) => t.exerciseId.equals(exerciseId))).watchSingleOrNull();

  Stream<List<MediaMatchRow>> watchAll() => _db.select(_db.mediaMatches).watch();

  Future<MediaMatchRow?> match(String exerciseId) =>
      (_db.select(_db.mediaMatches)..where((t) => t.exerciseId.equals(exerciseId))).getSingleOrNull();

  /// Downloads (once, into the permanent cache) the GIFs of these exercises that aren't bundled.
  Future<int> prefetch(Iterable<String> exerciseIds) => LibraryMedia.prefetch(exerciseIds);
}
