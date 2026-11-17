# Experience plan

What I chose to do from the audit (`AUDIT.md`), in the order I did it, with the reason for each choice, and what I left out on
purpose. The rule for every item: it must be visible or felt in the first minute of use, it must not change what the app does,
and it must cost nothing in frames.

## Principles

1. **Adopt before inventing.** The design system exists; the first job is to make every screen use it.
2. **Fix at the lowest level that reaches the most screens.** One theme line that gives 107 rows a pressed state beats
   107 edits.
3. **Motion explains.** An animation is kept only if it answers "where did this come from", "what just changed" or "this
   mattered". Decoration that loops is out (nothing in this work loops, except one halo that means "ready").
4. **The repeated action gets the most care.** A set is ticked ~20 times per workout; a rank-up happens once a week.
5. **One-shot and finite.** Entrances play once, celebrations end, and Reduce Motion turns each one into its end state.

## What I did, by impact

### A. Foundation (reaches every screen)
| Change | Why |
|---|---|
| A **haptic vocabulary** (`Haptics`: select, tap, success, milestone + patterns) replacing 19 ad-hoc calls, with a lint test | A set, a tab and a rank-up must not feel the same; a test keeps it that way |
| `Pressable`: the press **always shows** (held 90 ms) and **springs back** | A quick tap used to show nothing at all |
| A pressed highlight for every raw `InkWell` / `ListTile` (one theme value) | Audit #3: 107 dead rows, fixed in one place |
| One-shot "delight" widgets: `SExpand`, `PopIn`, `FadeUp`, `Burst`, `Shine`, `Bump`, `DrawIn`, `TurnChevron` | The vocabulary every later change is written in |
| Loading → content **cross-fade**; empty and error states with an entrance and a tinted chip | Audit #4 and #7 |
| App bars cast a soft shadow once content scrolls under them | Audit #6: depth, with no new color |
| `BigButton` on `Pressable`; `confirm` / prompts on the app's dialog transition | Audit #5: the same thing reacts the same way |
| New motion tokens (`press`, `emphasized`) and a directional drift on tab switches | The motion language stays in one file |

### B. The core loop
| Change | Why |
|---|---|
| Ticking a set: the check pops in on the spring, a small **burst** leaves the button, **light sweeps the row**, a `success` haptic | The moment the workout is made of |
| The last set of an exercise: a two-beat haptic, the count bumps and turns mint, the check pops onto the exercise strip | Finishing an exercise is a different event from doing a set |
| The **keypad rises and sinks**; each keystroke bumps its digit | The biggest layout jump of the screen |
| Collapse, details, sets added / deleted / hidden: animated height; a new set fades up | No more snapping |
| Swipe rows: follow the finger, **spring back with its velocity**, a tick at the point of no return, the check grows with the pull | A swipe should feel like moving something |
| The workout **rises from the bottom** and sinks back; the after-workout screens **fade through** | The motion now matches the model (a bar at the bottom, a sequence at the end) |

### C. The moments
| Change | Why |
|---|---|
| Rank-up in four beats: the **old badge charges** (rising ticks), a flash, the **new badge lands** (heavy beat) with a burst, light sweeps it | "From → to" is the whole point of a rank-up |
| Rank sequence: rows top-aligned and rising in, Skip where it belongs, a burst and a shine on a new division, Continue fades in without moving anything | Two layout defects, plus the reward |
| Summary: the seal pops with a burst, volume and records count up, the level-up pill arrives with its own burst, each record card gets a pass of light | The first screen after the work is done |

### D. The rest of the app
| Change | Why |
|---|---|
| Home: the cards arrive in a stagger, the XP ring fills, the XP counts | Audit #4 |
| Train and the body map: the app's `SSegmented` (sliding thumb); segments fade through | Audit #5 |
| "+ Routine" / "+ Custom" lifted clear of the tab bar | A layout bug |
| Body map: lights up head to toe, **cross-fades between modes**, the tapped muscle's outline lands with a pulse, the callout pops out | "Interactions that feel physical" |
| Region cards expand; sparklines draw themselves; the calendar slides between months; lists enter in a stagger | Audit #4 |

### E. Three "Fable ideas" (unasked)
1. **Pick it up**: press and hold a rank badge to tilt it in 3D under a highlight; it springs back.
2. **Feel the rest end**: the last three seconds of a rest tick under the thumb, and the clock throws a ring when it ends.
3. **The workout's thread**: one thin line under the logger's header for the whole session, and a Finish button that
   breathes when every set is done.

## What I deliberately left out

| Left out | Why |
|---|---|
| Sound | Optional in the brief; done badly it cheapens the app, done well it needs designed samples and a device to judge them on. Not a one-session job. |
| Container transforms (card → page) | The `animations` package's `OpenContainer` needs the destination built inside the card, which fights go_router's routes; a half-working transform is worse than the shared-axis push that is there. |
| Collapsing large titles and parallax | The app bars are short and the hero cards are not images; it would be motion for its own sake (principle 3). |
| A continuously animated rest ring | The 500 ms tick already moves the ring less than a pixel per step. A per-frame ticker would keep the display pipeline awake for the whole rest, for nothing visible. |
| Redesigning Home, Profile or Settings layouts | Home was put back to its original layout at your request; layout is identity, this pass is feel. |
| Onboarding, Cardio, the debug screens | Seen once, or secondary; they get the foundation changes for free. |
| New packages | Nothing needed one. `flutter_animate` and `animations` were already there. |
| Anything that needs a behavior change | Listed in the report as suggestions with the exact change. |
