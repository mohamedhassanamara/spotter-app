# Development

Setup, tests and the data files behind Spotter. What the app is and how it is built: [README](../README.md).

## Run on your iPhone

Requirements: a Mac with Xcode and Flutter (stable), and an iPhone on iOS 17 or later.

1. `flutter pub get`
2. Open `ios/Runner.xcworkspace` in Xcode.
3. Select the **Runner** target → **Signing & Capabilities**:
   - Check **Automatically manage signing** and pick your Apple ID team. To add your account, use
     Xcode → Settings → Accounts → **+**.
   - If `com.hassan.spotter` is taken, change the **Bundle Identifier** to something unique,
     e.g. `com.<yourname>.spotter`.
   - Make sure the **HealthKit** capability is listed. The project ships `Runner/Runner.entitlements`
     with HealthKit enabled. If Xcode shows it unconfigured, click **+ Capability → HealthKit**.
4. Connect the iPhone by cable. Enable **Developer Mode** on it (Settings → Privacy & Security →
   Developer Mode) and trust the computer.
5. Run it from the project folder:
   ```sh
   flutter run --release        # or: flutter run (debug, enables the debug menu)
   ```
   The first time, iOS asks you to trust the developer: Settings → General → VPN & Device
   Management → your Apple ID → Trust.
6. During onboarding, tap **Connect Apple Health** and allow every category. To change this later:
   Health app → Profile → Apps → Spotter.

> **Free provisioning expires after 7 days.** With a free Apple ID (no paid Developer Program),
> the installed app stops launching after 7 days. Re-run `flutter run --release` from the Mac to
> reinstall it; your data is kept, because it lives in the app container. A paid account
> extends this to a year.

Readiness needs your Apple Watch to record HRV, resting heart rate and sleep: wear it to bed with
Sleep tracking on. It shows "Calibrating (X/14 days)" until 14 days of baseline exist, and treats
those days as Green for suggestions.

## Watch apps and widgets

See [WATCH.md](WATCH.md).

## ExerciseDB V2 (optional videos)

Off by default. The exercise videos come from ExerciseDB V2 (AscendAPI) via RapidAPI. Your key lives in
`config/secrets.json`, which is git-ignored. Copy `config/secrets.example.json` to that path, put your
key in it, and pass the file to every run or build:

```sh
flutter run --dart-define-from-file=config/secrets.json
```

- Without the key, the app still works and uses the V1 GIFs.
- Enable the pre-commit check once per clone with `git config core.hooksPath .githooks`. It refuses
  any commit where the key appears in a tracked or staged file.
- Your plan allows 2,000 API calls a month; CDN media doesn't count. The app shows a warning at
  1,500 and stops calling at 1,850 until the 1st of the next month, falling back to the V1 GIFs.
  Usage is in Settings → Debug → ExerciseDB V2.

## Tests

```sh
flutter analyze lib test tool
PARTS=4 bash tool/test_all.sh            # unit and widget tests, in parts side by side
bash tool/test_all.sh golden             # picture tests
(cd ios/SpotterWatchApp && swift test)   # Apple Watch core
(cd android && ./gradlew :wear:testDebugUnitTest)   # Wear OS core
```

If you change `lib/core/db/tables.dart`, regenerate the drift code with
`dart run build_runner build --delete-conflicting-outputs`, add a migration step in `AppDatabase.migration` and bump `schemaVersion`.

### Integration tests (real taps on the simulator)

The flows start from a fresh install and **delete the app's database**: use a simulator made for tests, never your own phone.

```sh
flutter test integration_test/<name>_flow_test.dart -d <simulator-id> --dart-define=REPO=$PWD
```

A flow fails if anything is written to the in-app error log. Add `--dart-define=SHOTS_DIR=<folder>` to write screenshots.

### The app with made-up training in it

```sh
flutter run -t tool/demo/main_demo.dart -d <simulator-id>
```

Ten weeks of training are written on the first start with an empty database. No real health data is read.

### Reporting bugs from the phone

Settings → long-press the version label → **Error log** → **Copy all**. It works in release builds.

## Debug menu (debug builds only)

Run a debug build (`flutter run`), then open **Settings** and tap **Debug menu**, or long-press the
version label. From there:

- **Use fake Health data**: switches from HealthKit to a deterministic fake source.
- **Seed 12 weeks of history**: wipes training data and generates about 69 sessions. That's 6 a
  week on a push/pull/legs split, with gradual progression, Red-readiness rest days and three
  override episodes that trigger ego freezes, plus varied HRV, resting HR and sleep. Every session
  goes through the real coach and finish pipeline, so XP, PRs, ranks, quests and achievements are
  consistent.
- **Wipe training data** and **Recompute readiness**.

The debug menu and the fake Health source are compiled out of release builds (`kDebugMode`).

To open a specific screen at launch in debug, e.g. on the simulator: `flutter run --route=/progress`.
Useful routes:
- Progress: `/progress?tab=ranks`, `/progress?back=1&mode=volume&group=chest`
- Debug previews: `/settings/debug/badges`, `/settings/debug/rank-up-preview`, `/settings/debug/summary-preview`, `/settings/debug/media`

## Import from Liftoff

Settings → **Import from Liftoff**. In Liftoff, export your data as CSV and save it to Files, then
choose it in the app. Before anything is written, the preview shows:
- the new sessions and sets, and the date range;
- rows that will be skipped (cardio, timed, empty);
- every exercise name mapping with its method and confidence. Tap a name to pick a different exercise.

Importing the same file again only adds sessions that aren't already in the app.
- Name fixes that should stick go in `assets/liftoff_name_map.json`.

## Exercise media

- Every library exercise shows its own animation. Custom exercises, and any animation rejected in review, show a body figure with the
  exercise's muscles lit. There are no photos of real people.
- Every thumbnail (`assets/library/thumbs/`) and the most used GIFs (`assets/library/gifs/`) are bundled. Any other GIF is downloaded once,
  on first view, from the dataset's pinned commit into a permanent cache.
- **Fix a name, primary muscle or GIF:** debug build → Settings → Debug menu → **Library review**. To keep fixes through rebuilds, tap the
  copy icon and paste the JSON into `tool/library/overrides.json`.

## Editable data

- **Strength standards and muscle contributions:** edit `tool/standards/exercise_data.py`, then run
  `python3 tool/standards/build.py`. It checks the data and writes two assets:
  - `assets/strength_standards.json`: per exercise, five anchors as e1RM ÷ bodyweight (beginner …
    elite). Machine and cable standards are stricter via `machine_strictness`.
  - `assets/exercise_muscles.json`: how much each exercise trains each of the 20 muscles (1.0 = prime
    mover).

  How tiers come from the anchors, and the full anchor table, are in `docs/DECISIONS.md`
  (section 8).
- **Achievements:** `assets/achievements.json`. Each has a key, title, description, icon, a metric
  `type` (sessions, cleanSessionStreak, comebacks, streakDays, bestExerciseTier (tier index 0–9),
  discipline, prs, totalVolumeKg or level) and a `threshold`.
- **Muscle mapping for the rest of the library:** `lib/features/library/domain/muscle_mapping.dart`
  derives contributions from the dataset's muscles plus name keywords (incline → upper chest, lateral
  raise → middle delt…).
- **Exercise library (v2):** `assets/library/library.json` is built from
  [hasaneyldrm/exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset), pinned to one commit, by
  `LIBRARY_DATASET=<clone> flutter test test/tool/library_v2_build_test.dart`. The build applies the naming rules
  (`docs/library/NAMING.md`), maps muscles and validates them (failures go to a review queue), deduplicates, and
  writes `assets/library/id_map.json` (old id → v2 id). It applies the hand decisions for my exercises in
  `tool/library/pins.json` and the review fixes in `tool/library/overrides.json`. Bump `libraryVersion` in that tool
  when the output changes, so installs re-apply it. The audit, migration table and review grid are in
  `docs/library/`.
- **Liftoff names:** `assets/liftoff_name_map.json` maps Liftoff exercise names to library ids, or defines
  a custom exercise for them.
- **Gym equipment, rep ranges, RIR, rest times and the streak reminder:** in the app's Settings.

## How it counts

### Ranks

- **The model:** 20 muscles in 6 regions, as in Liftoff.
- **Scores:** every set scores 0–1000 against its exercise's standard, using your bodyweight on the
  day of the set (Apple Health weigh-ins). Loads are scaled allometrically:
  e1RM ÷ (100 × (bodyweight ÷ 100)^0.67), so heavier lifters aren't penalised.
- **Consistency:** every accessory standard is a base compound (bench, squat, deadlift, overhead press,
  barbell row) times a typical ratio, so a typical lifter ranks about the same across lifts.
- **Muscles, regions and overall:** a muscle ranks from its exercises' best scores of the last 90 days,
  weighted by how much each exercise trains it. Regions average their muscles; overall averages the
  regions.
- **Hiding an exercise:** on its exercise page, turn off *Count toward ranks*. Its records stay, but it
  never affects a rank. Hidden exercises are listed at the bottom of Progress → Ranks.

### Muscle recovery

Display only: suggestions never use it. Each working set adds fatigue to its muscles (contribution ×
effort: F 1.0 / 1 left 0.85 / 2 left 0.7 / 3+ 0.5; drops 0.5) that halves every 48 h for large muscles
and 30 h for small ones, slower on Yellow (×0.85) and Red (×0.7) readiness days. Ready ≥ 90 %,
Recovering 60–89 %, Fatigued < 60 %. Shown as the Home card, the body map's Recovery mode and a
one-line heads-up when a routine's main muscles are still fatigued. Every constant is in
`lib/features/recovery/domain/recovery_config.dart`. It's a heuristic (see DECISIONS.md).

### Streak

Every calendar day counts while the streak is alive, rest days included. Up to two days in a row without a workout are fine; when a third
one ends without one, the streak resets to 0 and the next workout starts it again at 1. A day counts when a finished workout with at least
one completed working set *started* that day.
