# Checkpoint feedback round: what changed

Open `docs/redesign/after/logger/index.html` for the logger, before | after, in all its states.

## 1. Home
Reverted to the previous Home (layout and content). The new floating tab bar and the live workout bar stay; the Home list pads for the bar.
The redesigned Home is kept in commit `95aa9f4` for later.

## 2. Navbar
Active label 13 pt semibold, active icon 21 pt, pill 108 pt wide. `test/widget/tab_bar_test.dart` checks every tab active at 375 (smallest supported iPhone), 393 and 430 pt:
label and icon fit inside the pill with >= 10 pt padding, tap targets >= 44 pt, no overflow.

## 3. Safe area and navbar overlap
- All sheets go through `showAppSheet` (root navigator, spring, bottom safe area): they open above the tab bar. All 23 former `showModalBottomSheet` calls use it.
- Snackbars raised from a tab float above the bar (the shell sets the snackbar inset to the bar's height).
- The cardio questionnaire is a full-screen flow (root route, no tab bar), Back/Next pinned above the safe area. Onboarding, import and the routine editor already were root routes; import got the bottom inset.
- Every tab's scrollables end above the bar (`MediaQuery.padding.bottom` of the extended body).
- `integration_test/nav_overlap_flow_test.dart`: scrolls Home, Train (both segments), Cardio, the four Progress tabs and Profile to the bottom and checks the last element is above the bar and hit-testable;
  opens a sheet from each of the 5 tabs (above the bar, last row clear of the safe area, closes from the barrier); shows a snackbar from each tab; checks the questionnaire has no tab bar.

## 4. Colors, chips, step indicator, progress bars
- `#5AB8FF` is gone (`AppColors.accent` is mint). Every hard-coded hex moved into tokens (`AppColors.zones`, `volumeUnder/Low`, `gifBackdrop`, `bodyStructure`, tier card tracks ...).
  `test/lint/no_hardcoded_colors_test.dart` fails on any `Color(0x...)`, `Color.fromARGB/RGBO` or Material named hue outside `lib/core/theme/` and three artwork painters (Engine orb, fire, rank badges).
- `SChip` (every ChoiceChip/FilterChip/ActionChip in the app): unselected raised + secondary text, 40 pt pill in a 44 pt hit area, 15 pt; selected mint 15 % fill, 1.5 pt mint border, white text, mint check; fill/border transition, pop, light haptic.
- `SOptionRow` (radio or check on the right): used for the questionnaire's "Where you are now" lists (run ability, last cardio, smoking), race goals and health goals.
- `SStepIndicator`: one segment per step (mint done/current, raised upcoming) and "Step 2 of 6".
- One bar: `SProgressBar` (6-8 pt, rounded, animated fill). `ProgressBar`, `RrBar` and every `LinearProgressIndicator` (cardio session, plan progress, calculating) now use it.
- Cardio live session: tokens, zone card with a zone-colored pill (`AppColors.zone`), `SProgressBar`, big timer, SButtons, **minimize button** (the live workout bar returns to it; covered in `cardio_session_flow_test`).

## 5. Workout logger
Logic untouched (set table, keypad, suggestions, effort, supersets, drop sets).
- **Sticky exercise header** (pinned per exercise): thumbnail, name, "2 / 3 sets" with a slim bar, collapse, menu.
- **Exercise navigator**: strip of thumbnails (done: mint ring and check; current: mint ring; upcoming: dimmed); a tap saves what is typed and scrolls to that exercise.
- **Set states**: upcoming dimmed; **active set** (the first one left after the last ticked) with a mint left accent, larger inputs and the coach's suggestion as grey placeholder; done: filled mint check, mint-tinted row, white values; warm-ups compact "W" rows (collapsible as before).
- **Set completion**: the check pops in (scale, `Motion.pop`), the row tints (250 ms), light haptic, rest starts.
- **Effort badge** F / 1 / 2 / 3+ : red / orange / yellow / grey tint.
- **Rest timer**: header pill with a draining ring ("REST 2:57"), the next set labelled **UP NEXT**; the rest sheet uses the ring and SButtons.
- **Rank strip**: name in white, tier color only on the badge and its bar.
- **Keypad**: 54 pt rounded keys on the raised surface, pill +/- keys, secondary Copy and +/-, mint NEXT, press scale + haptic on every key.
- **Notes and prescription**: still one line with an info icon that opens the why/notes.
- **Finish**: a confirmation sheet always shows (sets done, exercises, time, and the sets not completed by exercise, "will be dropped"); the test harness gets `h.confirmFinish()`.
- Golden tests: `test/golden/logger_golden_test.dart` (active, resting, keypad, all done).

## Tests
- `flutter analyze`: clean. Unit/widget/golden/lint: 719 pass.
- Integration: all 60 flows pass on the simulator (59 existing + the overlap test).
- Test edits (nothing weakened): Home texts/keys back to the original; `q-next` is an `SButton`; the questionnaire has no tab bar; `q-race-*` is an option row; the prep and exercise-page tests scroll their target into view
  (the new type is taller); Finish goes through `h.confirmFinish()`.

## Deviations and notes
- The Finish sheet appears every time (also when all sets are done), as asked, so an accidental tap cannot end the workout.
- "Where you are now" and the other long lists are option rows; short lists (goal type, sex, weekdays, joints, equipment) stay chips.
- Sticky headers are scoped to each exercise (the next exercise's header pushes the previous one out).
- The rest row (timer + switch) is kept per exercise (tests and use depend on it), only made smaller.
- Still to do after your review: the other screen groups in the order you gave, Home later, Live Activity, performance profiling.
