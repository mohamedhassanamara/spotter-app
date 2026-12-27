# Library v2 licensing

## What the app bundles and from where

| What | Source | License |
|---|---|---|
| Exercise data: names (normalized), equipment, targets, instructions | [hasaneyldrm/exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset) at `7455efae41b330c265e7cd4b78dfa848e7ce5ebd` | MIT License, © 2026 Hasan Emir Yıldırım |
| Thumbnails (1192 × 180×180 JPEG) and the GIFs of my routine exercises (23 × 180×180) | same repository, `images/` and `videos/` | **Not MIT.** © Gym visual, https://gymvisual.com/ |
| The other GIFs (downloaded on first view from the pinned commit) | same repository, `videos/` | **Not MIT.** © Gym visual |
| Muscle contributions, names of my exercises, pins and fixes | this repository | the app's own |

## Media terms (from the dataset's NOTICE.md)

- The media is the property of **Gym visual** and is redistributed in the dataset **with the rights holder's separate
  written permission**.
- It is distributed at **180×180 only**. The app bundles and downloads the files unmodified, at that size.
- **Attribution is required on every use: "© Gym visual — https://gymvisual.com/".** The app shows it in Settings →
  About → Credits, under each animation ("Animation © Gym visual"), on the exercise page, and in the README.
- Use and reuse are governed by Gym visual's Terms & Conditions of Use:
  https://gymvisual.com/content/3-terms-and-conditions-of-use
- The dataset says explicitly that cloning it grants no license to the media.

## What this means for Spotter

- **Personal use on my own phone** (this repository, a private build) relies on the dataset's redistribution and keeps
  the attribution. Nothing beyond that is claimed.
- **Before any public distribution** (App Store, TestFlight to others, a public repository containing `assets/library/`),
  get a license from Gym visual directly, or remove the media. Bundling the files in a published app is redistribution,
  and the dataset's permission does not cover it.
- The exercise data is MIT. Keep the copyright notice: it is in the README credits and in `assets/library/library.json`
  (`source.data_license`).

## Removed sources

free-exercise-db (public domain, photos of real people), wger (CC-BY-SA and others, photos), and the ExerciseDB V1
copy (`assets/exercisedb_v1.json`, hotlinked GIFs from static.exercisedb.dev, 176 of them dead since 2026-10-12) are no
longer used or bundled. The app shows no photos of real people anywhere. Custom exercises and rejected GIFs show the
generated body silhouette.
