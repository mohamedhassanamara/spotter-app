# Redesign inventory

Every screen, sheet and dialog of Spotter, with its "before" screenshot (`docs/redesign/before/`), and a checkbox that is ticked when the screen is
redesigned (`docs/redesign/after/`). Source of the shots: `integration_test/redesign_shots_test.dart` (seeded data; same file produces *after*).
Screens marked **(no shot)** cannot be reached by the script and are captured from their own flow test or by hand.

Legend: `[ ]` still in the old style · `[x]` redesigned.

## Foundation (Phase 1)
- [x] Design tokens (colors, type, spacing, radii, shadows, motion) · `lib/core/theme/tokens.dart`
- [x] Component library · `lib/core/ui/`
- [x] Navigation shell: floating pill tab bar, live workout bar, transitions · `lib/core/ui/nav_shell.dart`
- [x] Component gallery (debug) · `/settings/debug/gallery`

## Home
- [x] Home (rank hero, workout card, readiness + streak, cardio/recovery list, weekly challenges) · `01-home`, `01b-home-scrolled`
- [x] Readiness detail sheet (new: the details the compact card no longer shows) · (no shot)
- [x] Streak lost snackbar · (no shot)

## Train
- [ ] Train, Routines segment · `02-train-routines`
- [ ] Train, Library segment · `03-train-library`, `03b-library-search`
- [ ] Routine details / editor · `04-routine-editor`
- [ ] Exercise picker (search) · `10-pick-exercise`
- [ ] New / edit custom exercise · `09-new-exercise`
- [ ] Sheets: replace exercise, from-the-program replace, routine program edit, rep-range, step picker, form check, program video

## Workout logger
- [ ] Active workout · `30-workout`, `32-workout-set-done`
- [ ] Keypad · `31-workout-keypad`
- [ ] Rest timer sheet · `33-rest-sheet`
- [ ] Exercise menu sheet · `34-exercise-menu`
- [ ] Add exercise · `35-add-exercise`
- [ ] Finish dialog · `37-finish-dialog`
- [ ] Override-reason sheet, adjustment explanation dialog, discard/cancel dialogs · (no shot)
- [ ] Live workout bar · `36-mini-workout-bar`

## Exercise page
- [ ] About · `05-exercise-about`
- [ ] Rank · `06-exercise-rank`
- [ ] Stats · `07-exercise-stats`
- [ ] History · `08-exercise-history`
- [ ] Exercise history screen (from the logger)

## Cardio
- [ ] Cardio tab (Today, This week, Engine card, My plan) · `11-cardio-tab`, `11b-cardio-tab-scrolled`
- [ ] Questionnaire · `16-cardio-questionnaire`
- [ ] Plan view · `12-cardio-plan`
- [ ] Guide · `13-cardio-guide`
- [ ] Machine picker / prep · `18-cardio-prep`
- [ ] Live session screen (+ stop / switch dialog) · (no shot: needs a running session; covered by `cardio_session_flow_test`)
- [ ] Session details · `17-cardio-details`
- [ ] Engine screen · `14-cardio-engine`
- [ ] Engine ladder · `15-ladder`
- [ ] Cardio result (after-session flow) · `42-cardio-result`
- [ ] Engine rank-up · `43-engine-rank-up`

## Progress
- [ ] Body (body map, modes, muscle list) · `19-progress-body`
- [ ] Ranks (overall card, chart, ladder) · `20-progress-ranks`
- [ ] Lifts · `21-progress-lifts`
- [ ] History (calendar) · `22-progress-history`
- [ ] Muscle sheet, rank row sheet
- [ ] Session detail · `28-session-detail`

## Profile
- [ ] Profile (level, achievements, Hybrid Athlete, stats) · `23-profile`, `23b-profile-scrolled`
- [ ] Achievement dialog

## Settings, onboarding, import
- [ ] Settings · `24-settings`, `24b-…`, `24c-…`
- [ ] Gym equipment card + dialogs, leg days card, cardio settings card
- [ ] Import from Liftoff · `25-import-liftoff`
- [ ] Error log · `26-error-log`
- [ ] Debug menu and debug screens (badge gallery, Engine gallery, prediction check, media matching, exercise audit, summary preview) · `27-debug-menu`
- [ ] Onboarding · `00-onboarding`

## After-workout flows
- [ ] Calculating results
- [ ] Congratulations · `38-after-complete`
- [ ] Rank sequence · `40-rank-sequence`
- [ ] Rank-up · `39-rank-up`
- [ ] Streak · `41-streak`
- [ ] Cardio after-flow (complete, rating, Engine, goal, streak)

## Shared sheets, dialogs, snackbars, empty states
- [ ] Prompt / confirm dialogs (`common.dart`)
- [ ] Sheet body (`SheetBody`)
- [ ] Snackbars (theme)
- [ ] Empty states (`EmptyState`)
- [ ] Skeleton loaders
- [ ] Live Activity (Swift, `ios/`): colors and typography
