# Experience report

Branch `app-fable-experience`, from `app-without-cardio-feat` at `cfc91b2e98fe7ea94f6e5cbade46fc5fc39c9220`. Nothing was pushed, no
other branch was touched. No logic, data, calculation, schema or stored value was changed: every commit is presentation
(`lib/core/ui`, `lib/core/theme`, `lib/core/motion.dart`, `lib/core/haptics.dart`, `presentation/` files, the router's page
transitions) plus tests, tools and these documents.

Companion documents: `AUDIT.md` (what was wrong, ranked), `PLAN.md` (what I chose and what I left out).
Evidence: `screenshots/before|after/`, `videos/before|after/` (on disk, not in git: see "Known issues"), `perf-before.json`,
`perf-after.json`.

## 1. What changed, by impact

The work happened in two rounds. Round one (items 1 to 5) is motion, feedback and the moments. You then looked at it and said
the design and UX could still be improved a lot, and asked me to stop running the full test suite and spend the time there:
round two (item 0, first because it is what you see first) is the design pass. Section 6 says exactly what was and was not
verified because of that.

### 0. The design pass (round two)
`screenshots/before|after/01-home.png`, `02-train.png`, `06-progress-ranks.png`, `07-progress-lifts.png`, `10-settings.png`,
goldens `experience_screen_*.png`

- **Cards have depth.** Every card catches a little light along its top and has a hairline edge, so it sits on the page instead
  of being painted into it. An accent tints the edge and, for the cards that deserve it, washes in from a corner: the overall
  rank in its tier color, the level in XP purple, records in gold, the next workout in mint. (`cardDecoration` in
  `lib/core/ui/surfaces.dart`; the `accent` and `glow` arguments were already passed by 20 call sites and had been ignored since
  the flat redesign.)
- **Home has a "Next workout" card**: the label, the routine's name, its exercises as a strip of overlapping thumbnails, and the
  one solid mint button of the screen. It replaces a bare button with a grey line under it.
- **Train**: "Start empty workout" and "Log a past workout" are one quiet list card with icons and a line of explanation; each
  routine card has a thumbnail strip, a tidy preview and a full-width mint-tinted Start (one solid mint button per screen is
  enough; there were five). The reorder handle moved to the trailing edge.
- **Recovery card**: one band per line with a bar in the band's color and the muscles in a quieter tone, instead of a paragraph.
- **Rank evolution chart**: the app's segmented control for the range, a soft area under the line, a highlighted latest point,
  quieter tier bands, and the chart glides to its new shape when the range or the series changes.
- **Lifts cards**: the best e1RM is a number next to its sparkline; the text no longer wraps mid-number.
- **Every list row** (Settings, sheets, menus): the subtitle is now a quieter second line. It had the title's weight and color.
- Profile's two stat cards share one height; the fade between tabs overlaps, so the screen is never empty for a moment.

### 1. Ticking a set is now a moment (the logger)
`videos/after/logging-a-set.mp4`, `screenshots/after/22-logger-set-done.png`

- The check pops in on the soft spring, a small burst leaves the button, one pass of light sweeps the row while it turns mint,
  and the haptic is a `success` (medium) instead of a tap. Swiping right gives exactly the same result.
- The **last set of an exercise** gets a two-beat haptic, its "3 / 3 sets" bumps and turns mint, and the check pops onto the
  exercise's thumbnail in the top strip.
- The **keypad rises** from the bottom edge (250 ms) and sinks (150 ms); each keystroke bumps the digit it changes. The focused
  cell is scrolled into view once the keypad has finished rising.
- **Nothing snaps any more**: collapse / expand (the chevron turns), the ⓘ details, a set added (it fades up), a set deleted,
  warm-ups hidden: the card's height animates.
- **Swipe rows** follow the finger, spring back carrying its velocity, tick at the point where letting go will complete or delete,
  and the check under the row grows with the pull. Committing a delete is a two-beat `warning`.
- The workout **rises from the bottom** and sinks back when minimized, matching its down chevron and its mini bar.

### 2. The after-workout sequence
`videos/after/finishing-a-workout.mp4`, `videos/after/rank-up.mp4`, goldens `experience_rank_up_charge.png`, `experience_rank_up_landed.png`

- **Rank-up, in four beats** (still 2.6 s, still skippable with a tap): the *old* badge charges (it trembles, glows and gathers
  sparks, with three rising haptic ticks), a soft flash, the *new* badge lands in the existing burst (the heavy haptic), light
  sweeps over it, then the name rises. A first placement, which has no old badge, keeps the fly-in.
- **Rank sequence**: two layout defects fixed (rows were stuck to the bottom of an empty screen; Skip floated mid-screen). Rows
  rise in; a new division gets a burst behind its badge and a pass of light; Continue fades into a place reserved from the
  start, so the list never jumps.
- **Summary**: the seal pops in with a burst and a `success` haptic; volume and record count count up; the level-up pill
  arrives with its own burst and shine once the XP has counted; each record card gets a pass of light and its trophy pops in;
  the two-beat record haptic is now the vocabulary's `celebrate`.
- Calculating → Summary → Rank → Streak **fade through** (same 300 ms as before, now with the app's curves), instead of the
  summary pushing in sideways.
- Streak: Continue fades into a slot of its own height (it used to replace a spacer 2 pt taller).

### 3. Everything tappable answers
- One theme value gives every raw `InkWell` and `ListTile` a pressed wash (107 call sites: library rows, muscle rows, region
  headers, calendar days, sheet options, the prescription line).
- `Pressable` holds its pressed state for at least 90 ms, so even the quickest tap shows, and releases on the spring.
- `BigButton` (Home's Start, every Continue) is now built on `Pressable`: the two primary buttons of the app react the same way.
- A **haptic vocabulary** (below) replaces 19 independent choices.

### 4. Screens arrive instead of appearing
- Home's cards enter in a stagger (once); the XP ring fills; the XP total counts.
- The body map lights up head to toe, **cross-fades every muscle between Rank / Recovery / Volume**, and a tapped muscle's
  outline lands with a pulse while its callout pops out of it. The legend cross-fades with it.
- Region cards open and close; the "What if" panel grows into place; the History calendar slides to the next month from the
  side it was asked from; sparklines draw themselves; Lifts and History rows enter in a stagger.
- Skeletons **dissolve** into content instead of being replaced; the bare spinners at app start and when the logger opens are gone.
- Empty states: the icon pops in on a mint chip, the words rise; errors get the same shape with a readable message.

### 5. Consistency and two layout bugs
- Train and the body map use the app's own `SSegmented` (sliding mint thumb, now with a "selected" state for VoiceOver) instead
  of Material's `SegmentedButton`; Train's two segments fade through like tabs.
- **"+ Routine" and "+ Custom" were hidden under the floating tab bar**; they now sit above it (`screenshots/before|after/02-train.png`).
- `confirm` and the text / number prompts use the app's dialog transition (scale and fade).
- App bars cast a soft shadow once content scrolls under them (depth without a new color); tab switches drift a few pixels in
  the direction of travel.
- Favourite stars bump when toggled.

## 2. The motion language

Tokens live in `lib/core/motion.dart` (`Motion`), haptics in `lib/core/haptics.dart` (`Haptics`), the building blocks in
`lib/core/ui/delight.dart`, `pressable.dart`, `entrance.dart`, `tilt.dart`.

### Durations
| Token | Value | Used for |
|---|---|---|
| `Motion.press` | 90 ms | a finger going down; the minimum time a press shows |
| `Motion.fast` | 150 ms | small state changes, things leaving (keypad out, fades out) |
| `Motion.medium` | 250 ms | things arriving and resizing: keypad in, expand / collapse, entrances, tab switches, dialogs |
| `Motion.slow` | 400 ms | large surfaces: sheets, the workout rising, the body map's mode cross-fade, fills |
| `Motion.emphasized` | 600 ms | a celebration inside a screen: a burst, a line drawing itself |
| `Motion.stagger` | 40 ms | per-item delay of a staggered entrance (first 10 items only) |
| shows | 2.6 s rank-up, ≤ 6.5 s rank sequence, 2.8 s flame | full-screen moments; each has its own timeline and is skippable |

### Curves and springs
| Token | Curve | Used for |
|---|---|---|
| `Motion.enter` | easeOutCubic | anything arriving |
| `Motion.exit` | easeInCubic | anything leaving |
| `Motion.standard` | easeInOutCubic | anything that stays on screen and changes size or position |
| `Motion.spring` | stiffness 520, damping 34 (small overshoot, 0.35 s) | things let go of: a released press, a swiped row, the tab pill, a bump |
| `Motion.springSoft` | stiffness 300, damping 26 (bouncier) | things that land: a check, a badge, a trophy, a tilted badge returning |
| `Motion.springSheet` | stiffness 400, damping 40 (no overshoot) | things that slide to an edge: sheets, the workout page |

### Rules
1. **Arriving decelerates, leaving accelerates, and leaving is faster than arriving** (250 in / 150 out).
2. **Direction carries meaning.** Deeper: a horizontal push (with the edge swipe back). A sequence: fade through. A surface that
   belongs to the bottom of the screen (sheets, the workout, the keypad): it rises and sinks. Siblings (tabs, months): a short
   drift from the side they come from.
3. **Springs are for things with mass that the finger released or that land**; curves are for everything else. Nothing that
   reaches an edge overshoots it.
4. **Layout never jumps.** A height that changes is animated; a late element (Continue) has its place reserved and fades in.
5. **One-shot.** Entrances play once per screen, never again when scrolling back or returning to a tab. Nothing loops, with two
   exceptions that carry state: skeleton shimmer (loading) and the Finish halo (every set done).
6. **Celebrate in proportion.** A set: a burst the size of the button. An exercise: two beats. A record or a level: a burst and a
   shine. A rank: the whole screen.
7. **Reduce Motion** turns every one of these into its end state: no scale on press, no entrances, instant expand, the rank-up
   shown landed, the Finish halo steady, the tilt off. Fades inside implicit color changes remain.
8. **Animate transforms and opacity; animate layout only for small subtrees.** Painters that animate repaint from their own
   `Listenable` behind a `RepaintBoundary` (the body map), so the screen around them does not rebuild.

### Haptic vocabulary
| Word | iOS feedback | Means | Where |
|---|---|---|---|
| `select` | selection | a value or choice changed | steppers, a muscle on the map, a small rank tick, the swipe threshold |
| `tap` | light | a meaningful press | primary buttons, tabs, keypad keys, picking up a badge, the echo after praise |
| `success` | medium | something was completed | a set logged, the summary seal, the streak stamp |
| `milestone` | heavy | a moment that matters | the rest is over, a rank lands, the streak ticks up |
| `exerciseDone` | medium + light | the last set of an exercise | logger |
| `celebrate` | heavy × 2 | a record | summary |
| `rankUp` | 2 × selection, light, heavy | the charge, then the landing | rank-up screen |
| `warning` | medium × 2 | a destructive action committed | swipe-delete |
| `countdown` | selection | 3, 2, 1 before a rest ends | logger and mini bar |

`test/lint/haptics_vocabulary_test.dart` fails on any direct `HapticFeedback` call outside the vocabulary.

## 3. The three "Fable ideas"

**Fable idea 1: Pick it up** (`lib/core/ui/tilt.dart`).
Press and hold a rank badge (Home's hero, Progress → Ranks, and with a plain drag on the rank-up screen): it lifts with a light
haptic, leans toward your finger in 3D while a highlight slides across it, and springs back flat when released. The rank is the
thing people earn in this app; it should feel like an object you own, not a picture of one. It changes nothing a tap or a scroll
does (a long press was unused on those cards), and it is off under Reduce Motion. It is deliberately undiscoverable: a small
secret is part of the charm.

**Fable idea 2: Feel the rest end** (`rest_timer.dart`).
The last three seconds of a rest tick under the thumb (one `select` per second), then the existing heavy beat lands and the clock
throws a ring. In a gym the phone is in a pocket or on the floor between sets: now the end of a rest is felt *coming*. It runs
only while the app is in the foreground (the notification still covers the locked phone) and is one constant to switch off
(`countdownFrom = 0`).

**Fable idea 3: The workout's thread** (`active_workout_screen.dart`).
A 3 pt line under the logger's header shows every working set of the whole session, filling as sets are ticked; when the last
one is done the Finish button starts to breathe with a soft mint halo. The logger showed progress per exercise but never for the
workout; the thread answers "how far am I" at a glance, and the halo turns "am I done?" into an invitation. It reads values that
were already on screen (sets done / total) and stores nothing.

## 4. What I chose not to do

| Not done | Why |
|---|---|
| Sound | Needs designed samples and a real device to judge; a generic click would cheapen the app. Optional in the brief. |
| Container transforms from cards to pages | `OpenContainer` wants to own the destination; with go_router's routes it would mean a second navigation path per card. The existing hero (library thumbnail → exercise demo) and the shared-axis push stay. |
| Collapsing large titles, parallax on hero cards | Short app bars and no imagery: it would be motion without meaning. |
| A per-frame rest ring | The 500 ms tick already moves the ring by a fraction of a pixel; a continuous ticker would keep the screen pipeline awake for minutes for nothing visible. |
| Redesigning Home / Profile / Settings layouts | Identity and layout were out of scope; Home was restored to its original layout at your request earlier. |
| Converting the remaining Material widgets (the Progress `TabBar`, `ListTile` sheets, the exercise menu, `AlertDialog` contents) to the app's components | Tests find several of them by type; they now have press feedback and the app's dialog transition, which was the visible gap. A full conversion is mechanical work better done with the tests in the same change. |
| Onboarding, Cardio, debug screens | Seen once or secondary; they inherit the foundation. |
| New packages | None needed. No network call, service or tracking was added. |

## 5. Suggestions that need a functional change

Each is something I wanted and did not do because it changes behavior or data.

| Suggestion | The exact change needed |
|---|---|
| **Swipe down to minimize the workout** | The workout page now rises like a sheet, so it should also be draggable down. Needs a drag-to-dismiss route (a `DraggableScrollableSheet`-style page or a custom `PopGestureRecognizer`) that calls `_minimize()` (which commits the keypad and saves notes) instead of a bare pop. Note: with the rise transition the iOS edge swipe-back no longer applies to this one page; the chevron is the way out. As far as I can read the code, the old edge swipe popped without `_minimize()` (no `PopScope`), so a value still being typed was not saved; the chevron always saves it. |
| **"Beat last time" mark while logging** | Show a small ▲ beside PREV when the row's kg × reps exceeds the previous session's. Needs a rule for "beats" (e1RM? volume?) in `domain/`, with tests: that is a calculation, not presentation. |
| **Undo for "Finish"** / a grace period before the after-workout sequence | A 5-second "Finished · Undo" state needs `FinishService` to be reversible or delayed. |
| **Rest timer presets by long-pressing the clock**, and auto-opening the rest sheet | New gestures that change rest state: `RestTimerController` behavior. |
| **A setting for haptics strength / the 3-2-1 countdown** | A new field in `SettingsModel` (stored data) and a row in Settings. Today it is a constant. |
| **Sound, off by default** | A setting (stored), audio assets, and an audio session that does not duck the user's music. |
| **Pull to refresh on Progress and Train** | Needs a refresh action for ranks / history providers (Home has one for Health). |
| **Streak and level-up moments outside the Finish flow** (for example a streak saved by an imported cardio session) | Needs an "unseen celebration" flag stored per event. |
| **A milestone celebration on round streaks (7, 30, 100 days)** | The streak screen would need to know which numbers are milestones: a product rule. |
| **The rank sequence's RR bar** uses the shared bar, whose own 400 ms fill follows the row's timeline slightly late | Give `RrBar` an `animate: false` pass-through (a widget API change, no behavior change; I left it because the sequence's widget test asserts on timings). |

## 6. Verification

RESULTS_PLACEHOLDER

## 7. Known issues, and what needs a real device

- **Haptics cannot be felt on the simulator.** The vocabulary is mapped to the standard iOS feedback types, but the *strength
  and spacing* of the patterns (`exerciseDone` 130 ms, `celebrate` 120 ms, the rank-up ticks over 620 ms, the 3-2-1 countdown)
  were designed on paper. They need ten minutes with a phone in the hand; all the numbers are in `lib/core/haptics.dart`.
- **Frame timings are from a debug build on the simulator** (no physical device was reachable: the iPhone 12 on this Mac is not in
  Developer Mode). They show that nothing regressed relative to the same script on the original code; they do not prove 120 fps
  on a ProMotion phone. Worth one `flutter run --profile` session with the performance overlay on: the body map's mode switch
  (two full repaints of ~60 gradient paths per frame for 400 ms) and the rank-up screen (blurred glow + `ShaderMask`) are the two
  places I would watch.
- **`Tilt` adds a `ShaderMask` (an offscreen layer) around three badges**, also at rest. Negligible in the measurements here;
  if the profile run disagrees, mount the mask only while held.
- **The workout page lost the iOS edge swipe-back** (see the first suggestion). Intentional, but it is a change in how the page
  is left.
- **Recordings are not in git** (`docs/experience/videos/.gitignore`): about 45 MB of binaries. `git add -f` them if you want
  them in history. They were recorded by a scripted tour, so taps are instantaneous and there is no finger: the motion is real,
  the pacing is a script's.
- **Goldens were regenerated** for the logger (4 files: the progress thread, the Finish halo, the chevron glyph, and the scroll
  position after the keypad rises) and 5 new ones were added. The diff of `logger_1_active.png` before the thread was added was
  2 pixels (the chevron), which is how I checked that the logger's resting layout was untouched.
- **Entrance replay**: Home's stagger plays once per app session; after a cold start it plays again. That is intended, but if it
  feels like too much on a screen opened twenty times a day, it is one `Entrance` wrapper per card to remove.
- The `SkeletonList` shown for a moment when the logger opens has not been seen on a slow device; it replaces a centered spinner.

## 8. Self-assessment

**Proud of**
- The audit's main finding. The app did not need more animation code; it needed to use what it had and to fix its feedback at
  the root. One theme line fixing 107 dead rows is the best ratio of effort to feel in this branch.
- The set tick. It is the action repeated most, and it now has a beginning (press), a middle (burst, sweep) and an end (the row
  settles mint, the rest starts), in about half a second, without slowing anything: the tap is still instant.
- The rank-up's "from → to". Showing the old badge charging before the new one lands is the difference between an animation
  and a story, and it fit in the same 2.6 seconds.
- Fixing real defects on the way (the hidden "+ Routine" button, the rank sequence layout, the floating Skip), each visible in the
  before / after screenshots.
- Discipline: no logic touched, a lint test for haptics, Reduce Motion handled in every new widget and tested.

**Still rough**
- I could not feel a single haptic. The vocabulary is coherent; whether `success` on every set is satisfying or tiring after
  twenty sets is a question only a workout can answer.
- The Material leftovers (Progress `TabBar`, list-tile sheets, the exercise overflow menu) still look like Material next to the
  app's own components.
- Profile, Settings, Cardio and Onboarding only received what the foundation gives them.
- The burst is drawn with lines and a ring. It is tasteful but generic; a signature shape (the badge's diamond pips?) would
  make it Spotter's.
- Motion was verified from contact sheets of the recordings and from goldens at chosen frames, not by eye at full speed.

**With another day**
1. An hour in a gym with the phone, tuning haptic strengths and the countdown, then a profile run on the two screens named above.
2. Swipe down to minimize the workout (the one gesture the new transition promises and does not deliver).
3. Convert the remaining Material surfaces to the app's components, with their tests.
4. A proper container transform for routine card → routine editor and lift card → exercise page.
5. Sound, designed with the haptics as one system, behind a setting.
