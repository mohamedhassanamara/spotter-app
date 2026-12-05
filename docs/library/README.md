# Exercise library v2

One source, [hasaneyldrm/exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset), pinned to commit
`7455efae41b330c265e7cd4b78dfa848e7ce5ebd`. Files here:

| File | What |
|---|---|
| [AUDIT_BEFORE.md](AUDIT_BEFORE.md) | The library before v2: totals per source, duplicate clusters, wrong GIFs, contradicting muscles, every exercise my data references |
| [NAMING.md](NAMING.md) | Naming rules (Equipment + Movement + Variant) |
| [BUILD_REPORT.md](BUILD_REPORT.md) | Build totals, every merge, the review queue, exclusions, media sizes (generated) |
| [MIGRATION.md](MIGRATION.md) | Every one of my exercises: old id → v2 id and how it matched; custom fallbacks flagged (generated) |
| [REVIEW.html](REVIEW.html) | Static review grid: GIF, name, aliases, muscles, equipment, load type; filters for my exercises, review queue, merged (generated) |
| [FALLBACK_CANDIDATES.md](FALLBACK_CANDIDATES.md) | The exercises that stay custom, the top 3 similar library movements for a borrowed demo, and the missed matches the second pass found (generated) |
| [MEDIA_CHECK.md](MEDIA_CHECK.md) | HEAD check of every GIF the app downloads on demand (`dart run tool/library/verify_media.dart`) |
| [LICENSES.md](LICENSES.md) | Data and media licensing |

Regenerate the library with `LIBRARY_DATASET=<clone at the pinned commit> flutter test test/tool/library_v2_build_test.dart`.
Check the media URLs with `dart run tool/library/verify_media.dart` (writes MEDIA_CHECK.md and `tool/library/missing_gifs.json`;
the next build marks any missing GIF as "no animation", so the app shows the still).
Regenerate the audit with `flutter test test/tool/library_v2_audit_test.dart`.

## The dataset compared with the app's ExerciseDB V1 data

| | ExerciseDB V1 (app copy) | exercises-dataset |
|---|---|---|
| Entries | 1500 | 1324 |
| Shared media ids | 1324 | 1324 (every one is a V1 id) |
| Entries only in V1 | 176, exactly the 176 whose GIF has returned HTTP 404 since 2026-10-12 | 0 |
| GIFs | hotlinked from static.exercisedb.dev | in the repository (`videos/`), 1324 files, 128.7 MB, all present |
| Thumbnails | none | `images/`, 1324 × 180×180 JPEG, 8.9 MB |
| Instructions | English steps | steps in 10 languages (English used) |
| Names | 411 differ, mostly in casing and spelling ("archer pull up" vs "Archer Pull-Up"); V1 also renamed some ("air bike" → "Bicycle Crunch") | lower case, with markers (v. 2, male/female, POV) |
| Equipment / target words | synonyms of the same values ("resistance band"/"band", "abdominals"/"abs", "deltoids"/"delts") | |

The dataset is the same catalogue as V1 without the dead entries, with its media in the repository. That is why it
was chosen: every GIF works, the media can be bundled (no hotlinking), and the media ids are the V1 ids, so the app's
existing `edbv1_…` exercise ids stay valid.

## Media: what is bundled

All 1324 GIFs come to 128.7 MB. That is too large to bundle, so:

- **Thumbnails for everything:** 1192 files, 7.7 MB (`assets/library/thumbs/`).
- **GIFs for my routine exercises:** 23 files, 2.2 MB (`assets/library/gifs/`).
- **Every other GIF:** 1169 files, 107.7 MB in total. Each is downloaded once, on first view, from
  `raw.githubusercontent.com/hasaneyldrm/exercises-dataset/<pinned commit>/videos/<file>.gif` into a permanent cache
  (Application Support/library_gifs, never evicted).

Total added to the app: about 11 MB (library.json 1.2 MB, thumbnails 7.7 MB, GIFs 2.2 MB).

## Borrowed demos for custom exercises

An exercise that stays custom (no library entry with the same movement on the same equipment) keeps its own id, history,
muscles and ranks, and shows the silhouette. In Settings → Debug → Library review → Fallbacks, each one lists up to 3
similar library movements (FALLBACK_CANDIDATES.md). Tapping one approves it as a **borrowed demo**: the exercise page and
the in-workout ⓘ sheet then show that animation, labeled "Similar movement: <name>". List thumbnails keep the silhouette.
"Keep the silhouette" undoes it. Approvals are stored on the device and exported with the other fixes
(`tool/library/overrides.json` → `borrowed_demos`). Nothing is pre-approved.
