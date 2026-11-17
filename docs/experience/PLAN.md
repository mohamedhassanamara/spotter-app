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

### F. Second round: the design itself (after your feedback)
You looked at the first round and said the app could still be improved a lot in design and UX. That was fair: round one made
the app *move* well on surfaces that were still flat and, in places, awkwardly laid out. Round two is about how it looks at rest.

| Change | Why |
|---|---|
| **Card depth**: every card catches a little light along its top and has a hairline edge; an accent (a tier color, mint, XP purple) tints the edge and can wash in from a corner | The cards were rectangles of one flat color on a flat page: no layering. The old `accent` / `glow` parameters were still passed by 20 call sites and ignored; they mean something again |
| **Home: a "Next workout" card** (label, routine name, its exercises as a strip of thumbnails, the one mint button) | The main action of the app was a bare button with a line of grey text under it |
| **Train**: the two secondary actions as one quiet list card; routine cards with a thumbnail strip, a tidy preview and a full-width tinted Start | Five loud mint buttons, a loosely wrapped preview, a drag handle where the eye starts |
| **Recovery card**: one band per line with a color bar, muscles in a quieter tone | A paragraph of white text |
| **Lifts cards**: the best e1RM as a number next to its sparkline | The line wrapped mid-number ("91.9 / kg") |
| **List rows everywhere**: the subtitle is a quieter second line | In Settings and every sheet, title and subtitle had the same weight and color |
| Profile's Streak and This-week cards share one height; the tab cross-fade overlaps (no empty moment) | Misaligned cards; a blink between tabs |

### G. Third round: the charts (after your second feedback)
You were satisfied with round two except for the charts, "lacking a lot". They were three separate `fl_chart` configurations (a
wire on tinted blocks, outlined range buttons, a tooltip that only tapped). I replaced them with **one hand-drawn chart**
(`TrendChart`) used by the rank evolution, the exercise e1RM and the Engine history:

| Change | Why |
|---|---|
| A smooth line that never overshoots its points, with a glow and an area that fades to the axis | A 3 pt white polyline reads as a wire, not as progress |
| With tier bands, **the line takes the color of the tier it is crossing**; each band is a quiet tint with a boundary line and its name | The bands and the line were unrelated; now the chart *is* the ladder |
| It **draws itself** when it appears and when the range or series changes | Charts were the most static thing on screens that now move |
| **Scrubbing**: drag across the chart and the selection follows the finger, one haptic tick per point; the tooltip glides with it; a guide line drops to the axis | Tap-only charts make you aim at 3 pt dots |
| A headline for each chart: the current value and a pill with the change over the range shown ("+8.6 kg since 21 Sep", "+201 RR") | The chart made you work out the story yourself |
| The app's segmented control for the range | Five outlined boxes |
| Sparklines: a soft curve, a fill, a brighter end with a halo; Lifts cards put the number next to the line | A zig-zag |
| Cardio heart-rate graph: zone bands as tints, the line colored by the zone it is in, drawn in; zone bars use the app's bar | Flat blocks and a white line; Material progress bars |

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
