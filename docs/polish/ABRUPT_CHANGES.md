# Sudden changes

Found by reading every screen, sheet and flow, and by recording the simulator and looking at the clips frame by frame. Sorted by how often you see
it × how visible it is.

**Fixed: 75 of 75.** Line numbers are from when the row was written.

Left as it is on purpose: buying a Featured item takes its row out of the list in one frame. The purchase moment covers the whole screen while it happens, so you
never see it.

| # | Screen | What jumped | How often | Visible | Fix | Status |
|---|---|---|---|---|---|---|
| 1 | Whole app: every ordinary page (exercise, ladder, settings, store, routine, session…) | Opened and closed in **one frame**, no edge swipe-back, shared elements never flew. go_router 18 stopped recognizing the app's `MaterialApp` and used a page without a transition | Every set / visit | High | Every route names its page (`screenPage` in `router.dart`), with a test that forbids the old form | **Fixed** |
| 2 | Logger: set done | Highlight jumped to the next set | Every set / visit | High | One highlight slides (`SlidingMarks`) | **Fixed** |
| 3 | Logger: set done | Check, row tint and side accent switched in one frame | Every set / visit | High | The check draws, the tint fades, interruptible | **Fixed** |
| 4 | Logger: rest timer | Popped in at the bottom, unrelated to the set | Every set / visit | High | A ring flies from the ticked set to the timer (`RestFlight`), and back on un-tick | **Fixed** |
| 5 | Logger: keypad | Opened, closed and switched field in steps; then the list scrolled as a second move | Every set / visit | High | Rises with the scroll as one move; key labels swap | **Fixed** |
| 6 | Logger: set rows | Adding, deleting and undoing changed the height in one frame; a deleted row flashed back | Every set / visit | High | Animated rows (`PresenceList`) | **Fixed** |
| 7 | Logger: suggested drop, UP NEXT, hint rows | Appeared and disappeared, pushing everything down | Every set / visit | High | Open and close in place (`Reveal`) | **Fixed** |
| 8 | Logger: open from Home/Train, minimize, reopen | Page and live bar were unrelated | Every workout | High | The card grows into the logger, which shrinks into the bar and back (`MorphTransition`) | **Fixed** |
| 9 | Logger: collapse and expand an exercise | Height jumped, not interruptible | Every workout | High | Animated card size, turns around mid-way | **Fixed** |
| 10 | Logger: exercise navigator | Ring and items jumped | Every workout | High | The ring slides; items keep their place | **Fixed** |
| 11 | Logger: add, remove, reorder, replace an exercise; supersets | List rebuilt in one frame, bar and label popped | Every workout | High | Animated list and links | **Fixed** |
| 12 | Live workout bar | Only its height was animated | Every workout | High | Morphs from and to the logger | **Fixed** |
| 13 | Progress: Body, Ranks, Lifts, History | Sub-tabs are not kept alive: reload and replay at every switch (`progress_screen.dart:69`) | Every workout | High | `KeptPage` | **Fixed** |
| 14 | Rank sequence | Rows take their full height in one frame; the bar runs twice, backwards at a division change (`rank_sequence_screen.dart:186-258`) | Every workout | High | One bar move per division, `Reveal` rows | **Fixed** |
| 15 | Logger: weight and reps changed by the app | New number cut in; the old number flashed after typing | Every set / visit | Medium | Rolling digits; never while you type | **Fixed** |
| 16 | Logger: prescription, Ready line, plate chip, rest text | Text and chips replaced in one frame | Every set / visit | Medium | `Swap` with matched sizes | **Fixed** |
| 17 | Home: hero, next workout, readiness, recovery, deload, bodyweight | Skeletons had other heights than the content, so the page jumped while loading | Daily | High | Placeholders remember the real height (`StableSlot`) | **Fixed** |
| 18 | All cards that reload | Skeleton came back at every reload | Daily | High | Old content stays until the new one is there (`AsyncBody`) | **Fixed** |
| 19 | Bars and counters | Restarted from 0 at every visit | Daily | High | Move from the old value (`FollowValue`) | **Fixed** |
| 20 | Home: Ego meter | Refilled from 0 for 900 ms; details cut | Daily | High | Only moves on change, 600 ms | **Fixed** |
| 21 | Home: Start ↔ Resume | Card content replaced in one frame | Daily | High | `Swap`, one card | **Fixed** |
| 22 | Home: claim a task or challenge | Button, title and count snapped to claimed | Daily | High | The button turns over, the row settles (`DoneTile`) | **Fixed** |
| 23 | Home: Engine card | Went blank when leaving the tab; flashed "no Engine" | Daily | High | Keeps the last rank | **Fixed** |
| 24 | Home: rank badge → ladder | Page cut | Daily | High | The badge flies to the top of the ladder | **Fixed** |
| 25 | Library | Rows after the tenth waited 400 ms: blank rows while scrolling (`motion.dart:68`) | Daily | High | Remove the delay per row | **Fixed** |
| 26 | Library: search and filters | Results replaced in one frame (`library_screen.dart:90,171`) | Daily | High | Animated list; swap to the empty text | **Fixed** |
| 27 | Profile | Card goes blank at 150 pt when leaving the tab; achievements skeleton 320 pt (`profile_screen.dart:62,253`) | Daily | High | `StableSlot`, keep the last value | **Fixed** |
| 28 | Cardio | Blank when leaving the tab (`cardio_screen.dart:27`) | Daily | High | Keep the last content | **Fixed** |
| 29 | Cardio: Engine orb | "No Engine yet" flashes while loading (`cardio_screen.dart:55-60,164`) | Daily | High | Tell loading from empty | **Fixed** |
| 30 | Cardio: sessions | Empty flash; filter cuts (`cardio_screen.dart:131-149`) | Daily | High | Animated list | **Fixed** |
| 31 | Cardio: fitness tiles | Pop (`fitness_snapshot.dart:81,107`) | Daily | High | `StableSlot`, rolling values | **Fixed** |
| 32 | Logger: warm-ups, fatigue card, notes, muted badge, thread bar | Popped in and out | Every workout | Medium | `Reveal` / `SmoothSize` | **Fixed** |
| 33 | Logger: loading, finishing, discarding | Loading → loaded cut; an empty page flashed on discard | Every workout | Medium | Fade with kept size; the last content stays until the page is gone | **Fixed** |
| 34 | Logger: rank row | Un-tick and label snapped; bar refilled from 0 | Every workout | Medium | Moves from its old value | **Fixed** |
| 35 | Exercise thumbnails, everywhere | Popped in when decoded | Every workout | Medium | Fade in; the picture flies to the exercise page | **Fixed** |
| 36 | Home: credits chip | 0 → real number, boost icon popped | Daily | Medium | Coin only until loaded, then rolling digits | **Fixed** |
| 37 | Home: Spotter and speech bubble | Late pop-in, bubble height jumped | Daily | Medium | Reserved place, animated bubble | **Fixed** |
| 38 | Home: notices (away income, shield used) | Popped in and out | Daily | Medium | `Reveal` | **Fixed** |
| 39 | Home: streak, freezes, week dots | Snapped | Daily | Medium | Rolling number, dots swap | **Fixed** |
| 40 | Primary buttons | Enabled state and color snapped | Daily | Medium | Animated opacity and color | **Fixed** |
| 41 | After workout: rank step | Hard cut to the next step (`after_workout_screens.dart:68`) | Weekly | High | Fade-through | **Fixed** |
| 42 | Body map | Colors snap on a new score or mode (`anatomy_graph.dart:131`) | Weekly | High | Blend from the old color | **Fixed** |
| 43 | Trend and rank charts | Redraw from empty (`trend_chart.dart:105`, `rank_evolution.dart:128`) | Weekly | High | Morph from the old line | **Fixed** |
| 44 | Rank evolution card | Skeleton 220 pt; "not enough" ↔ chart cut (`rank_evolution.dart:79-128`) | Weekly | High | `StableSlot`, `Swap` | **Fixed** |
| 45 | Progress: region cards, day rows | Replaced on tap (`progress_screen.dart:259,1030`) | Weekly | High | `PresenceList` | **Fixed** |
| 46 | Weight change banner | Gone in one frame (`weight_change_popup.dart:39`) | Weekly | High | Slides away | **Fixed** |
| 47 | Equip a theme | The whole app recolors in one frame (`app.dart:153`) | Weekly | High | Cross-fade between two pictures of the app | **Fixed** |
| 48 | Store | Owned/equipped tags and sections flip (`store_screen.dart:33-147,415-453`, `store_widgets.dart:119`) | Weekly | High | `Swap`, `SmoothColumn` | **Fixed** |
| 49 | Profile: Store card | Pops in (`store_widgets.dart:422`) | Weekly | High | `StableSlot` | **Fixed** |
| 50 | Library: filter chips, clear icon, count | Pop (`library_screen.dart:101,136-165,232`) | Weekly | Medium | `Reveal`, `RollingText` | **Fixed** |
| 51 | Body map: callout and empty box | Vanish (`anatomy_graph.dart:159,236`) | Weekly | Medium | `Swap` | **Fixed** |
| 52 | Progress: legend, hints, What if, month name, bodyweight card | Snap (`progress_screen.dart:194-253,417-488,574-675,941-1027`) | Weekly | Medium | `Swap`, `RollingText` | **Fixed** |
| 53 | Wallet and rewards | List and balance flash empty (`wallet_screen.dart:42-92`, `rewards_screens.dart:38-182`) | Weekly | Medium | `StableSlot`, `RollingText` | **Fixed** |
| 54 | Inventory | Equip flips (`progression_screens.dart:239-435`) | Weekly | Medium | Sliding mark | **Fixed** |
| 55 | Level road | Claimed state and position snap (`progression_screens.dart:48-150`) | Weekly | Medium | `Swap`, moves from the old value | **Fixed** |
| 56 | Season | Tiers, progress and chest snap (`season_screens.dart:199-663`) | Weekly | Medium | `FollowValue`, `Swap` | **Fixed** |
| 57 | My Card | Content pops (`my_card_screen.dart:214-269`) | Weekly | Medium | `Swap` | **Fixed** |
| 58 | Spotter sheet and outfit | Outfit snaps (`spotter_sheet.dart:47-93`, `mascot_view.dart:144`) | Weekly | Medium | Quick hop into the new outfit | **Fixed** |
| 59 | Profile: level, stats, name, cover, badge | Snap (`profile_screen.dart:149-235,334,581-657`) | Weekly | Medium | `RollingText`, `Swap` | **Fixed** |
| 60 | Cardio details, Engine page and chart | Skeletons of other heights (`cardio_details_screen.dart:35-102`, `engine_screen.dart:27`, `engine_chart.dart:39`) | Weekly | Medium | `StableSlot` | **Fixed** |
| 61 | "Counts toward rank" switch | List re-sorts in one frame (`progress_screen.dart:483-533,690`) | Rare | High | Rows close in one list and open in the other (`PresenceBuilder`) | **Fixed** |
| 62 | Train: reorder, add, delete a routine | Flicks back after a drop; pops (`train_screen.dart:100-133`) | Rare | High | `HeldOrder`, `PresenceItem` | **Fixed** |
| 63 | Routine editor | Exercises, superset links, target sheets (`routine_editor_screen.dart:76-379`) | Rare | High | `HeldOrder`, `PresenceBuilder`, `Reveal` | **Fixed** |
| 64 | Log a past workout | Form → table cut, sets and exercises pop (`log_past_screen.dart:123-369`) | Rare | High | Same rows as the logger | **Fixed** |
| 65 | Session detail | Skeleton flashes on a correction (`session_detail_screen.dart:80,116-244`) | Rare | High | Keep the content, animate the row | **Fixed** |
| 66 | Muscle sheet | Content height jumps (`muscle_sheet.dart:49,158-189`) | Rare | High | `StableSlot`, `Swap` | **Fixed** |
| 67 | Pills and options | Icon and check pop (`controls.dart`, `choices.dart:119-185`) | Weekly | Low | `Swap` | **Fixed** |
| 68 | Stat tiles and tier badges | Values snap (`game_ui.dart:78`, `common.dart:149-202`) | Weekly | Low | `RollingText` | **Fixed** |
| 69 | Exercise page: freeze banner, rank card | Pop (`exercise_detail_screen.dart:122,363-444`) | Rare | Medium | `Reveal`, `Swap` | **Fixed** |
| 70 | Achievements | Badge and date snap (`profile_screen.dart:439-514`) | Rare | Medium | `Swap` | **Fixed** |
| 71 | Custom exercise, imports | Steps cut (`custom_exercise_screen.dart:132`, `liftoff_import_screen.dart:129-200`, `health_import_screen.dart:47-105`) | Rare | Medium | `Swap` | **Fixed** |
| 72 | Theme preview, legendary drive, mythic layer | Cut in (`theme_preview_screen.dart:53-290`, `mythic_effects.dart:19`) | Rare | Medium | Fade | **Fixed** |
| 73 | Settings, appearance, gym equipment, cardio settings | Rows and values pop (`settings_screen.dart:46-391`, `gym_equipment_card.dart:19-383`, `appearance_card.dart:50`) | Rare | Medium | `Reveal`, `Swap` | **Fixed** |
| 74 | Onboarding | Step content cuts (`onboarding_screen.dart:86-170`) | Rare | Medium | Shared axis | **Fixed** |
| 75 | Dialogs that skip the shared one | Different entrance (`settings_screen.dart:281`, `gym_equipment_card.dart:156,300,347`, `cardio_settings_card.dart:85`, `appearance_card.dart:80`, `profile_screen.dart:377`) | Rare | Low | `showAppDialog` | **Fixed** |

## Shared pieces

In `lib/core/ui/` (exported by `ui.dart`), on the motion tokens. All of them can be interrupted, and all stand still under Reduce Motion.

| Piece | What it does |
|---|---|
| `Reveal`, `RevealBox` | Show and hide: size and fade together |
| `Swap` | One state to another in the same place; what leaves goes first |
| `SmoothSize` | A card that changes size |
| `PresenceList`, `SmoothColumn`, `SliverMoveToPlace` | Rows added, removed and moved |
| `PresenceBuilder`, `PresenceItem` | The same for long lists that build their rows lazily |
| `HeldOrder` | A list you reorder by hand keeps the order you dropped until it is saved |
| `KeptPage`, `OnceShown` | A sub-tab that stays as you left it; a page that waits until its tab is in front |
| `AnimatedDecoration` | A border or color that changes without moving what is inside |
| `ThemeFade` | The old look of the whole app dissolves into the new one |
| `Burst`, `Strike` | One impact for every celebration, in three strengths, with the haptic on its frame |
| `ParticleBurst` | One pool of sparks, embers and confetti |
| `EmptyState` | One empty page, with Spotter |
| `RollingText` | Rolling digits of one width |
| `FollowValue`, `AnimatedFill`, `CountUpText(from:)` | Bars and counters that move from their old value |
| `SlidingMarks`, `SlidingMark` | One highlight that slides from item to item |
| `StableSlot` | A placeholder as tall as the content was last time |
| `MorphPlace`, `MorphTransition` | A card that becomes a page, and back |
| `RestFlight` | The ring from a ticked set to the rest timer |
| `fadeInFrame` | Pictures fade in |
| `screenPage` (`router.dart`) | The page every route uses, so it has a transition |

## Animations removed or shortened

- The 900 ms shine over the card at every set
- The bump of the number at every key press, and of the progress text
- The entrance of every set row and of the rest marker
- Bars, rings and counters filling from zero at every visit
- Rank row 1100 → 600 ms, total XP 700 → 400 ms, Ego meter 900 → 600 ms and only on a change
- Keypad first, scroll second: now one move
- Library rows: 400 ms delay per row → 25 ms between the rows on screen at first, nothing while scrolling
- Muscle sheet: 650 → 220 ms after the tap
- "Calculating your results": the forced 1.8 s is gone; the spinner only shows if it really takes longer than 0.4 s
- Streak 4.1 → 2.1 s, Engine rank-up 4.2 → 2.4 s and skippable from the first moment, purchase buttons 1.5 → 0.9 s or one tap
- Charts 750 → 600 ms, heart-rate curve 900 → 600 ms, and only the first time

Everything above stands still under Reduce Motion: you get the end state at once.
