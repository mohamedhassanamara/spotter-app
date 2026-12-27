# Experience audit

Branch `app-fable-experience`, started from `app-without-cardio-feat` at `cfc91b2`.
Every screen was walked on the iPhone 17 Pro simulator with seeded data (three weeks of lifting, one imported run), and every
presentation file of the core flows was read. Screenshots of the state before any change are in `screenshots/before/`, recordings
in `videos/before/`.

## The one-line diagnosis

Spotter already **has** a design system (Mint Dark tokens, `Motion`, `Pressable`, `Entrance`, `CountUpText`, skeletons, `SSegmented`,
a spring tab pill), but most screens **do not use it**. The static look is not a missing-library problem, it is an adoption
problem. Counted in `lib/` before this work:

| What | Count | What it means for the feel |
|---|---|---|
| `Entrance(` (staggered entrance) outside the debug gallery | 0 | Every screen appears all at once |
| Raw `InkWell` with the theme's `NoSplash` + transparent highlight | 29 | 29 tap targets with **no feedback at all** under the finger |
| `ListTile(` (same theme, same problem) | 78 | Rows in sheets and Settings feel dead |
| Direct `HapticFeedback.*` calls, each choosing its own strength | 19 | No vocabulary: a tab switch and a logged set feel the same, a rank tick and a rest end feel the same |
| Material `SegmentedButton` next to the app's own `SSegmented` | 2 vs 0 uses | Two looks for the same control; the app's sliding thumb is never seen |
| `if (open) …` for content that expands | everywhere | Cards jump open and shut |

## Findings, ranked by impact

Impact = how often a person meets it × how much it costs the feeling of quality.

### 1. The core loop gives almost nothing back (highest impact)
`screenshots/before/20-logger.png`, `22-logger-set-done.png`, `videos/before/logging-a-set.mp4`

- **Ticking a set**, the most repeated action in the app, is a 150 ms color change and a light tap. Nothing marks it as the moment
  the workout is made of. The last set of an exercise feels identical to the first.
- **The keypad appears and disappears in one frame**, and the list jumps by its full height.
- **Collapse, the ⓘ details, a new set, a deleted set, hidden warm-ups**: all instant layout jumps. After a swipe-delete the rows
  below snap up.
- **Swipe to complete** returns with a linear ease and gives no signal at the point where letting go will act.
- **The workout opens with a sideways push** but is closed with a *down* chevron and lives in a bar at the *bottom*: the motion
  contradicts the model.
- There is no sense of the workout as a whole: how far through it you are is only visible by scrolling.
- The rest ends with a single buzz; if the phone is on the floor you find out when it has already ended.

### 2. The moments of delight are under-played
`screenshots/before/32-summary.png`, `33-rank-up-overall.png`, `34-rank-sequence.png`, `videos/before/finishing-a-workout.mp4`, `rank-up.mp4`

- **Rank sequence: two layout defects.** With few rows the list is stuck to the bottom of an empty screen, and **Skip floats in
  the middle of the right edge** (`34-rank-sequence.png`). The Continue button pops in and pushes the list.
- **Rank-up**: a good burst, but the old rank is never shown, so there is no "from → to"; one haptic for the whole moment.
- **Summary**: the seal is a static icon; only the XP counts; records arrive like any other card; the calculating screen is
  replaced by a sideways push although this is a sequence, not a deeper level.
- **Streak**: Continue replaces a spacer of a different height (a 2 pt jump).

### 3. Tappable things that do not respond
Every `InkWell` and `ListTile` (library rows, muscle rows, region headers, calendar days, sheet options, the prescription line,
the rest row). On iOS a row that does not react reads as a broken row. This is the cheapest high-impact fix in the audit.

### 4. Nothing arrives, everything is just there
`screenshots/before/01-home.png`, `05-progress-body.png`, `07-progress-lifts.png`

- Home, Progress and the lists appear fully formed. The XP ring, the body map and the sparklines are drawn at their final state.
- Loading: skeletons exist, but content **replaces** them in one frame; the logger and the app start show a bare spinner.
- Switching the body map between Rank, Recovery and Volume recolors every muscle in one frame; a tapped muscle's outline just appears.
- Region cards, the History month and the "What if" panel change without transition.

### 5. Inconsistent controls and two real layout bugs
`screenshots/before/02-train.png`, `05-progress-body.png`

- `SegmentedButton` (Material) on Train and on the body map: a different height, shape and behavior from the app's `SSegmented`;
  on Train it is centered and narrow, on Progress full width.
- **The "+ Routine" and "+ Custom" buttons sit under the floating tab bar** (`02-train.png`, bottom right: only a mint corner
  shows). The inner scaffold knows about the home indicator, not about the bar.
- Dialogs: `confirm` / `promptText` use Material's default fade while `showAppDialog` (scale and fade) exists.
- `BigButton` is a Material `FilledButton` (no press scale) next to `SButton` (press scale): the two primary buttons of the app
  react differently.

### 6. Flat depth
App bars have the page's color and no separation: content scrolls "into" the title. Cards are the only layer.

### 7. Empty and error states are an icon and two grey lines
`screenshots/before/e3-history-empty.png`, `e2-progress-empty.png`
A grey 56 pt icon, no entrance, no color. Errors are a red paragraph with the raw exception.

### 8. Not broken, left alone
- The floating tab pill and its spring: already the best-feeling control in the app.
- Sheets (spring in, quick out), the fire streak, the calculating screen, the rank row's live climb in the logger.
- Typography and the palette: consistent after the redesign.

## Performance baseline (before)
`perf-before.json`. Simulator, debug build, so absolute numbers are several times slower than a phone in release; they are a
baseline for comparison only.

| Screen | Frames | Build p50 / p90 / p99 (ms) | Raster p50 / p90 / p99 (ms) | Frames over 8.3 ms |
|---|---|---|---|---|
| Home (scroll) | 396 | 1.19 / 2.26 / 6.99 | 1.03 / 1.48 / 2.10 | 1.0 % |
| Progress → Body (scroll, mode switches) | 599 | 0.62 / 1.65 / 3.91 | 1.85 / 3.02 / 3.86 | 0.7 % |
| Logger (scroll, keypad, a set) | 879 | 1.11 / 2.01 / 4.89 | 1.98 / 2.51 / 3.44 | 0.8 % |
| Tab switches (first frame of each tab) | 333 | 0.92 / 2.69 / 43.9 | 1.51 / 5.07 / 8.52 | 9.0 % |

There is headroom everywhere except the first build of a tab, which is not an animation problem (and is a debug-build cost).
