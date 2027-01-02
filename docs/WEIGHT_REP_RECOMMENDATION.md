# Weight and rep recommendation: the full algorithm (engine v2)

How Spotter decides the weight and reps it shows for each working set of an exercise, every input it uses, and the five default routines with the author's prescribed rep ranges and warm-up sets.

Sources (verified against the code on branch `engine-v2`):
`lib/features/coach/domain/{suggestion_engine,deload,energy}.dart`, `coach_context.dart`, `lib/core/domain/{training,gym,plates,history,equipment,load_types}.dart`, `lib/features/readiness/domain/readiness.dart`, `lib/features/recovery/domain/recovery.dart`, `lib/features/program/domain/program.dart`, `assets/programs/*.json`. Measured with `tool/engine_backtest.dart` (reports in `docs/engine/`).

---

## 1. Big picture

**Double progression driven by set 1, on the weights that physically exist in your gym, with a target for every working set**, followed by softening layers: a Yellow or Red day asks for **less weight but never less work** (4.5), muscle recovery can make a day **repeat**, nutrition only explains. Every number has a written `why` with stages: `Base → Band → Rule → Overshoot → Sets → Equipment → Readiness → Recovery → Nutrition → Weight`.

Guarantees:

- The **number of sets is never changed** by any coaching input (it comes from the routine).
- The **weight is never lowered by recovery, nutrition or missed reps**, and on a Yellow or Red day only with at least the work of last time (4.5). Every decrease shows `↓ from X kg: reason` and is asserted in debug builds and tests. Documented reasons: a lighter day, ego freeze, calibration seeding, no sets at this slot yet (re-anchor), max load, weight not available, a deload week you accepted, and your own choices.
- Only **weights that exist** are suggested (gym grid + weights you logged), for every set.

One suggestion per **program slot**: a 4–6 slot and a 1×20 slot of the same exercise are separate and use only their own history.

## 2. Inputs

| Input | Source | Used for |
|---|---|---|
| Rep range, target sets | Program slot / routine override / Settings default (compound 6–10, isolation 10–15) | Targets; sets copied unchanged |
| Effort per set | Program slot per set (`F/2`, `F/1/1`, `1/2`; 0 = failure); default 2 ad-hoc | Each set's effort |
| History | Finished sessions of this exercise **at this slot** (2.1) | Base session |
| Weight grid | Settings → My gym equipment (plates, stack + add-ons, dumbbells), per-exercise overrides, logged weights | Which weights exist |
| Load model | Same settings (section 6) | Plate loadouts and whether changing weight is easy |
| Readiness, recovery | HRV/RHR/sleep; fatigue model | Lighter days, Repeat days |
| Ego freeze, form reset | Ego flags; your choice | The deliberate drop / restart |
| Deload week | You accept a suggestion | Section 4.8 |
| Bodyweight | Latest, for bodyweight-loaded lifts | e1RM and percentages |
| Energy | Bodyweight trend, nutrition | Notes; deficit shortens the lighter option |

### 2.1 Which sets belong to a slot

Each set carries the range it was prescribed (by position when created: the program's per-set prescription, or the Liftoff note scheme `2*6-8/20`) and belongs to the slot with that range. A set of a Liftoff import **without** a note scheme has no range of its own (the row only records what was observed); it is assigned **by its reps** to the slot when its reps are closer than 50 % (`RepRange.distanceTo`) and no other slot fits better. Before engine v2 such sets matched no slot, so history was ignored (42 % of replayed suggestions re-anchored) and a 20-rep set could seed the 4–6 slot.

## 3. Effort and e1RM

- Effort is stored as RPE (`F` 10, `1` 9, `2` 8, `3+` 7); RIR = 10 − RPE.
- **A set logged without effort counts at its slot's prescribed effort** (failure for an F slot, RPE 8 for 2 left). Only a set outside a program slot defaults to RPE 9.
- `e1RM = weight × (1 + (reps + RIR) / 30)` (bodyweight added for bodyweight-loaded lifts). `repsAt(e1RM, weight, RIR) = ⌊(e1RM / weight − 1) × 30 − RIR⌋`, at least 1.
- Working sets: completed, not warm-up, not drop / myo / hold.

## 4. The algorithm, step by step

### 4.0 Base session and rep band

Base = last normal session at this slot (technique days and deload sessions are skipped; a form reset ignores older sessions). No history at all → calibration (4.1). **Progression reads set 1's weight** (`lastTop`): a lighter later set you chose is not a regression.

**Rep band for single-number slots**: 10 → 9–11, 20 → 18–22, 30 → 27–33, "10 per leg" → 9–11 (±10 %, rounded). Below the band = failed, top of the band = increase. The UI shows `20 (18–22)`. Ranges (4–6) are used as they are.

### 4.1 Calibration (first time ever)

Start weight by equipment (bar 20 kg, smallest dumbbell, 2 × step on machines, kettlebell 8 kg, assisted ≈ half bodyweight as assistance), ramp up each set, stop at RPE 8. The best set seeds the next suggestion.

### 4.2 Re-anchoring (no history at this slot, or after calibration)

Best set (highest e1RM) of the last 3 sessions → `weight = e1RM / (1 + (min + RIR) / 30) − bodyweight`. Corrections, only here:

- slot of **15+ reps**: ×0.9 (Epley overstates high-rep maxes);
- the same exercise already done **earlier in the workout**: another ×0.9 (15+ slots).

### 4.3 Progression (history exists at this slot)

Let `set1` be the base session's first working set, `later` the others, `min/max` the (band) range.

| Case | Condition | Set 1 target |
|---|---|---|
| **Failed** | set 1 below `min` (only set 1 can fail), except the allowance after an increase below | Hold weight, aim `min` |
| **Increase** | set 1 ≥ `max` at its prescribed effort **and** every later set ≥ `min − 1` at **its own** prescribed effort | Next weight; set 1 aims for the **e1RM estimate there**, clamped to the range (`min(min, est)` up to `min(max, est)`), never above what set 1's e1RM supports |
| **Overshoot fast-track** | Increase, and set 1 beat `max` by ≥ 3 reps or reached it with ≥ 2 more in reserve than prescribed | Weight from e1RM (`min` reps at set 1's effort), capped at **+15 % or 3 grid steps**, never below the next step |
| **Big jump → hold + one drop set** | Increase, next weight > +10 %, **not ready** (below) | **Hold** the weight; set 1 aims `reps + 1` (above the top allowed up to top + 6); **one suggested drop** after the slot's **last** working set (4.9). The logger shows "Ready for 40 kg: 22 / 25 effective reps" |
| **Big jump, earned** | effective reps ≥ required reps (or set 1 at the cap, top + 6) | Next weight; set 1 aims for the e1RM estimate there (never the slot's nominal number); no drops |
| **Big jump, cap note** | required reps > top + 6 + 0.3 × a drop's reps at that point | Hold as above, with a plain note: add-on plates (1.25 / 2.5 kg magnet, fractional plates) or a smaller step; at the cap the jump is taken anyway |
| **First session after an increase: not Failed** | set 1 down to **2** under `min` on the first session at the new weight | Not Failed: hold, set 1 aims `reps + 1` |
| **Within range** | otherwise (incl. set 1 at the top but a later set > 1 rep under the bottom) | Hold; set 1 aims `reps + 1`. With a big jump next, still the hold phase: one drop after the last set and the "Ready for" line (never moves up from here) |
| **Heaviest you have / machine max** | top reached, no heavier weight | Hold, add reps (cap top + 6; none at max load) |

**Big-jump readiness (a heuristic, constants in `SuggestionEngine`).**
- *Required reps* = the reps at the current weight whose e1RM (Epley) supports the bottom of the range / band at the next weight:
  `ceil(30 × (next × (1 + (min + rir)/30) / current − 1) − rir)`. Chest Press ×20 (band 18–22), 35 → 40 kg: 40 × 1.6 = 64 → 30 × (64/35 − 1)
  = 24.9 → **25**.
- *Effective reps* = set 1's reps last time + **0.3** × the reps of the drop set after it. The drop only counts at **70–85 %** of the top
  set's load (effective loads, so bodyweight counts), taken to failure (RPE 9.5+ or logged without effort). A drop with no range of its
  own belongs to the slot of the working set above it (so the drop after a 1×20 set counts for the ×20 slot).
- Ready when effective ≥ required: the next session moves up. 22 + 0.3 × 10 = 25 ≥ 25 → 40 kg, set 1 aims for **15** (35 × 22 → e1RM
  60.7 → 15.5 at 40), down to 16 is "expected, not Failed" on that first session.
- Before (logger v3, first round) the jump was taken at once with a drop after every set, and set 1 aimed at the slot's nominal number:
  35 × 22 asked for **40 × 20**, which 35 × 22 at failure does not support (about 15–16 reps).

**The ×20 bug (Chest Press, 35 × 22 → "35 × 28"), engine v2.** Why chain: (1) 35 → 40 kg is +14 %, a big jump; (2) the old extension
aimed at the slot's *nominal* 20 reps at 40 kg (`aim = slot.min`), not the band's bottom 18 (what counts as made): 30 × (40 × (1 + 20/30)
/ 35 − 1) = 27.1 → 28; (3) its cap, top + 6, was measured from the band top (22 + 6 = 28). Logger v3 removed the extension and took the
jump (40 × 20, itself unrealistic, see above). Now: hold 35 for 23 (beat 22) with one drop, then 40 × 15 once earned (regression tests:
`engine_v2_test.dart`, "×20 slot: 35 × 22 → hold 35 + drop").

**Realistic targets (property, tested).** Whenever a suggestion moves to a new weight, set 1's rep target never exceeds the reps the
base session's set-1 e1RM supports at that weight (`engine_v2_test.dart`, "realistic targets (property)"). Because the target can then
sit under the range even after a step of 10 % or less (50 × 6 on 4–6 → 55 kg: the e1RM says 2), the first-session allowance (2 under is
not Failed) applies after any increase, not only a big jump.

A later set judged "at its own prescribed effort": taken harder than prescribed, it counts for the reps that lighter effort would have given. Going to failure is never a failed set; missing reps never lowers the weight. After **3** sessions in a row with set 1 below the range at one weight (**2** in a detected deficit) a lighter option (−5 %) is *offered*, never applied.

### 4.4 A target for every set

Each later set aims from **its own last performance** at its own prescribed effort (mixed slots F/2, F/1/1, 1/2 each get their own): set 1 aims to beat its reps; set *k* shows a band `[est, est + 1]` (or just `est` after a weight rise), `est` = `repsAt` of that set's e1RM at today's weight and its effort, never above set 1's band after an increase. A set expected under the range is marked `fatigue expected`. A later set keeps the weight it had last time (a lighter set you chose, a ramp); only a set that was at set 1's weight moves with it.

**Per-set weights, only when cheap.** After an increase, a set that was at set 1's weight would fall out of the range at the new weight but stays in it at last time's weight: it is suggested at the old weight **only if the change is easy** (4.6/6): a pin move, another pair of dumbbells, or only adding / removing ≤ 2 plates per side. Otherwise every set uses the new weight ("Equipment: … going back is awkward").

### 4.5 Lighter days (Yellow, Red) and Repeat (recovery)

`lib/features/coach/domain/lighter_day.dart`. **Work** = weight × reps over the working sets (bodyweight included). A lighter day asks for about 3 % more work than last time, with more reps in reserve.

- **Yellow:** the first set as last time; the other sets about 6.5 % lighter (2–12 %) with more reps, at least 1 left. A slot that comes later in the same exercise is lighter from its first set. After **2 lighter sessions in a row** a Yellow day repeats last time's weights.
- **Red:** every set about 10 % lighter (5–12 %) with more reps, 2 left (1 where the work can't be reached otherwise).
- **The next weight down is over 12 % away, or the work can't be reached:** the weight stays, the set ends earlier (2 left on Yellow, 3 on Red) and a **drop** (about 25 % lighter) finishes the work: on the last set on Yellow, on every set on Red. Never on a heavy barbell lift or one that is not taken to failure: those take a bigger step down (up to 20 %). With **no lighter weight** (pull-ups) the set is split by a 20 s pause.
- **Red 3 days in a row:** lighter, without asking for more than last time. Deload week, ego freeze and re-anchored targets go first.
- **Progress:** each lighter set stores last time's set (`fullWeight`, `fullReps`, `fullRir`). A session whose first set was lighter is no base for the next weight; after a Yellow day the first set counts and the lighter ones stand for what they were. Lighter sets count for volume, not for ranks or records. Lifting last time's weight anyway is a normal set: no override, no ego points, no bonus.

Otherwise (the exercise is Fatigued on a Green day and recovery gates, or no lighter plan is possible) the suggestion is a **Repeat: each set as you actually did it last time** (its own weight and reps), never the best reps on every set. On **Red** days it also offers *stopping 1 rep before failure*, same weight. Seeded (re-anchored) targets are not repeated.

### 4.6 Ego freeze, readiness, recovery, nutrition

- **Ego freeze:** an active flag caps every set at 95 % of the frozen base weight (the one deliberate drop besides a deload).
- **Readiness (0–100):** HRV 0.4, resting HR 0.3, sleep 0.3 against your 30-day baseline; Green ≥ 55, Yellow 40–54, Red < 40; neutral 60 with < 14 days of data; −10 when a prime mover's last-7-day volume > 1.5× its 4-week average.
- **Recovery decision (from the backtest):** if "Fatigued" forced a Repeat on more than 20 % of the suggestions of any routine day it becomes information only (a badge and the why text). The backtest (`BACKTEST_AFTER.md`) found 0 % on every routine day, so **it stays a gate**, but counts only the exercise's **prime mover directly and its other primary muscles (synergists) at 0.5**: the exercise is Fatigued when their weighted recovery is under 60 %. Fatigue: half-life 48 h large / 30 h small muscles; Ready ≥ 90 %, Recovering ≥ 60 %, Fatigued < 60 %.
- **Nutrition:** notes only; a deficit (≤ −0.25 kg/week or intake ≤ 85 %) explains stalls and shortens the lighter option; protein < 1.6 g/kg is a note.

### 4.7 Snap and the decrease rule

Every set weight is snapped to the grid (exact weight if it exists, else the next lighter; never below the minimum load). A set below what that set did last time (set 1 vs `lastTop`) must show one of the documented reasons.

### 4.8 Deload (suggested, never forced)

`DeloadAdvisor` *suggests* (Home card: accept / not now) when **3+ exercises stall or regress in the same week** (set 1 not heavier, not more reps, best e1RM not higher) or **readiness is Red for 3 days in a row**; quiet for 21 days after an acceptance or dismissal. An accepted week (7 days): every set at about **87.5 %** of last time (snapped to your grid), **3 reps before failure**, kind `plateauDeload`, flagged as a technique day so it is **not a base for progression**; the decrease note says "deload week you accepted".

### 4.9 Suggested drop sets

A suggested drop is a normal drop row (`setType 'drop'`, technique `suggested_drop`) taken **to failure with no rest** after its set.
It is labeled **Suggested drop** and dimmed until ticked, removable by swipe, and pruned at Finish when ignored. Ignoring one never
counts against you (no discipline, ego or XP effect). Like every drop set it counts for **volume only**, never for e1RM, ranks or PRs.
Never on warm-ups.

- **Big jump hold (planned by the engine).** While holding before a big jump: **one** drop after the slot's **last** working set
  (not after every set), about **20 %** lighter and always inside the 70–85 % window that earns readiness credit, on an easy change
  from the plates actually loaded (only removing plates, a pin or dumbbell change; nearest 20 % among the easy ones). To failure, no
  rest. "Aim N+": last time's drop reps when the drop weight is the same, otherwise from the e1RM of the set before it. It disappears
  once the jump is earned. Never on a Repeat, a deload or an ego freeze.
- **Missed minimum (added by the logger).** As soon as a working set is logged under `min` (or the band), a drop goes directly under it:
  **20–25 % lighter**, an easy change preferred (an easy change up to 7 points outside the window beats a swap inside it), rep target
  from the set's e1RM at the drop weight minus the reps already done ("aim 8+"; 50 × 3 → 40 × 8+). It carries the "target changed"
  marker: "missed the range: drop set to finish the job". The Failed rule for the next session is unchanged.
- **Safety.** Never on slots where failure is forbidden (Hack Squat and its Pendulum stand-in, Smith Machine Bench Press, any program
  slot with `rir0_attempt_failure: false`): the logger shows "Rest 2–3 min and repeat the weight instead" there.

## 5. Warm-ups

From the author's percentage pyramid applied to today's working weight (skipped on calibration days). Count = max of the slot's range for the first exercise of the day or a compound, else min.

| Warm-up sets | Set 1 | Set 2 | Set 3 | Set 4 |
|---|---|---|---|---|
| 1 | 60 % × 6–10 | | | |
| 2 | 50 % × 6–10 | 70 % × 4–6 | | |
| 3 | 45 % × 6–10 | 65 % × 4–6 | 85 % × 3–4 | |
| 4 | 45 % × 6–10 | 60 % × 4–6 | 75 % × 3–5 | 85 % × 2–4 |

Reps are prefilled at the low end. **Plate-loaded equipment** (barbell, Smith, plate machines, belts): the weights form an **add-only plate path** from the first warm-up to the working loadout (each set only adds plates to the previous one; the working weight's plates are taken in the order, and in the decomposition, that lands closest to the pyramid; a machine needs at least one plate, a barbell may start empty). Each warm-up row shows its plate change (`Load 15 each side`, `+5 each side`). **Stacks, cables, dumbbells** snap to the nearest weight that exists. Warm-ups never count for e1RM, ranks, PRs or progression.

General warm-up: 5–10 min light cardio, then optional arm swings/circles, leg swings, cable external rotation.

## 6. Equipment model

Settings → My gym equipment (and the exercise menu → Weight steps…):

| Load type | How weights are made | Change between sets |
|---|---|---|
| **Stack / cable** | Fixed stack steps (per-exercise override) plus optional **add-on weights** (e.g. 1.25, 2.5 kg): any stack position + any combination of add-ons | Always easy (move the pin) |
| **Plate-loaded, one side** | Plates on one horn; base/sled weight (default not counted: "How to log" convention) | Plates: easy / awkward |
| **Plate-loaded, two sides / Smith** | Plates both sides (half of each plate count per side); Smith bar kept for reference, counted only if you say so | Plates |
| **Barbell** | Bar (20 kg, included in the number) + plates both sides | Plates |
| **Dumbbells** | Your dumbbell list | Always easy |
| **Assisted / bodyweight** | Assistance stack (pin = easy, add-ons too) or added plates on a belt | Pin easy; belt plates |

**Plate inventory** (gym-wide, editable): 20, 15, 10, 5, 2.5, 1.25 kg with counts; default 10/8/8/8/6 and **0 of 1.25 kg** (this gym's smallest plate is 2.5 kg, so the grid is unchanged until fractional plates are added; settings saved before the inventory keep their smallest plate). The grid stops at what the plates can load.

**Plate math (`plates.dart`).** `Loadout` = plates per side / on the horn. `loadoutFor(weight)` is the fewest plates (heaviest first on ties) within the counts. **Transition from the current loadout to a weight:** *easy* when it only **adds** plates (going up) or only **removes** plates (going down) with at most **2 plates per side**; *awkward* otherwise (take some off and put others on, or more than 2) — it then picks the loadout that moves the fewest plates. The logger tracks the loadout set by set from the weights as logged and shows `Load 20 + 5 each side`, `+5 each side`, `remove 2.5 each side`.

## 6b. Every way the weight can go down

| Reason | Applies when |
|---|---|
| Ego freeze | Active flag: 5 % below the frozen base |
| Calibration seeding | First session after calibration |
| No sets at this slot | History only at other ranges: re-derived from e1RM (with the high-rep and same-workout corrections) |
| Max load / weight not available | Cap below last weight / exact weight not on the grid |
| Deload week | You accepted it: ≈ 87.5 %, 3 reps before failure |
| Yellow or Red day | Less weight, at least the work of last time (4.5) |
| Your choice | Lighter option, form reset, a lighter set you log yourself |

Recovery, nutrition and missed reps **never** lower the weight.

## 7. The author's program and the five default routines

Program: **Jeff Nippard, Min-Max Phase 2: Peak Physique (5x/week)**. The app uses one fixed template, the **canonical week (week 5)**, with no intro or deload easing. Week layout: **Mon Upper, Tue Lower, Wed Rest, Thu Push, Fri Pull, Sat Arms, Sun Rest**.

How to read the tables:

- **Rep range** is the author's recommended range. A single number (20) means that many reps.
- **RIR per set**: `F` = to failure (0 left), `1` / `2` = reps in reserve. Phase 2 takes the **first** working set to failure on most exercises.
- **Warm-up sets** is the author's min–max (see 5.1 for which one is used).
- **Your exercise in the app** is what your routine uses in place of the author's exercise (a substitution or swap from the author's list). Your routine inherits that slot's prescription.
- Several rows can be the same exercise: a heavy slot and a 1×20 high-rep slot. They are progressed separately.
- RIR 0 means "attempt the last rep and fail it", except **Hack Squat and Smith Machine Bench Press**, where it means no reps left but do not attempt and fail the rep (safety).
- Rest between exercises: 60–120 s. Rest between warm-up sets: 0–60 s.
- Supersets (S1, S2, S3) alternate between the pair with the printed rest.

### Upper

| # | Author's exercise | Your exercise in the app | Working sets | Rep range | RIR per set | Warm-up sets | Rest |
|---|---|---|---|---|---|---|---|
| 1 | Machine Chest Press | Chest Press | 2 | 4-6 | F/F | 2–3 | 2-3 min |
| 2 | Machine Chest Press | Chest Press | 1 | 20 | F | 0 | 2-3 min |
| 3 | Machine Lat Pullover | Straight Arm Pulldown | 1 | 8-10 | F | 1–2 | 1-2 min |
| 4 | Machine Lat Pullover | Straight Arm Pulldown | 1 | 20 | F | 0 | 1-2 min |
| 5 | Pec Deck | Machine Chest Fly | 2 | 10-12 | F/F | 0–1 | 1-2 min |
| 6 | Chest-Supported T-Bar Row | Chest Supported T-Bar Row | 2 | 6-8 | F/F | 1–2 | 2-3 min |
| 7 | Incline DB Y-Raise | Dumbbell Incline Y Raise | 3 | 10-12 | F/F/F | 0–1 | 1-2 min |

### Lower

| # | Author's exercise | Your exercise in the app | Working sets | Rep range | RIR per set | Warm-up sets | Rest |
|---|---|---|---|---|---|---|---|
| 1 | Seated Leg Curl | Lying Leg Curl | 3 | 6-8 | F/F/F | 1–2 | 1-2 min |
| 2 | Hack Squat | Pendulum Squat | 2 | 4-6 | F/2 | 2–3 | 2-4 min |
| 3 | Leg Extension | Leg Extension | 2 | 6-8 | F/F | 0–1 | 1-2 min |
| 4 | Leg Extension | Leg Extension | 1 | 20 | F | 0 | 1-2 min |
| 5 | DB Walking Lunge | Walking Lunge | 1 | 10 per leg | F | 0–1 | 1-2 min |
| 6 | Standing Calf Raise | Sled Press Calf Raise | 3 | 10-12 | F/F/F | 0–1 | 1-2 min |
| 7 | Glute Kickback | Back Extension | 1 | 30 | F | 0–1 | 1-2 min |

### Push

| # | Author's exercise | Your exercise in the app | Working sets | Rep range | RIR per set | Warm-up sets | Rest |
|---|---|---|---|---|---|---|---|
| 1 | Machine Shoulder Press | Seated Smith Machine Shoulder Press | 2 | 4-6 | F/1 | 2–3 | 2-3 min |
| 2 | DB Bench Press | Smith Machine Bench Press | 1 | 10 | F | 2–3 | 2-3 min |
| 3 | DB Bench Press | Smith Machine Bench Press | 1 | 20 | F | 0 | 2-3 min |
| 4 | Single-Leg Leg Extension | Single Leg Extension | 1 | 20 | F | 0–1 | 1-2 min |
| 5 | Machine Lateral Raise | Standing Machine Lateral Raise | 1 | 10 | F | 0–1 | 1-2 min |
| 6 | Machine Lateral Raise | Standing Machine Lateral Raise | 1 | 20 | F | 0 | 1-2 min |
| 7 | Cable Flye | High-to-Low Cable Fly | 2 | 10-12 | F/F | 0–1 | 1-2 min |

### Pull

| # | Author's exercise | Your exercise in the app | Working sets | Rep range | RIR per set | Warm-up sets | Rest |
|---|---|---|---|---|---|---|---|
| 1 | Pull-Up (Wide Grip) | Assisted Pull-Ups | 3 | 4-6 | F/1/1 | 1–2 | 2-3 min |
| 2 | Stiff-Leg Deadlift | Stiff-Leg Deadlift | 2 | 6-8 | 1/2 | 2–3 | 2-3 min |
| 3 | Close-Grip Lat Pulldown | Close-Grip Lat Pulldown | 1 | 10 | F | 1–2 | 2-3 min |
| 4 | Close-Grip Lat Pulldown | Close-Grip Lat Pulldown | 1 | 20 | F | 0 | 2-3 min |
| 5 | Chest-Supported Machine Row | Dumbbell Row | 2 | 4-6 | F/F | 1–2 | 2-3 min |
| 6 | 1-Arm Reverse Pec Deck | Machine Single-Arm Reverse Fly | 1 | 20 | F | 0–1 | 1-2 min |
| 7 | 1-Arm Reverse Pec Deck | Machine Single-Arm Reverse Fly | 1 | 10 | F | 0 | 1-2 min |
| 8 | Cable Crunch | Decline Crunch | 2 | 6-8 | F/F | 0–1 | 1-2 min |

### Arms

| # | Author's exercise | Your exercise in the app | Working sets | Rep range | RIR per set | Warm-up sets | Rest |
|---|---|---|---|---|---|---|---|
| 1 | EZ-Bar Cheat Curl (S1) | EZ Bar Curl | 2 | 4-6 | F/F | 1 | straight to partner |
| 2 | EZ-Bar Skull Crusher (S1) | Cable Overhead Triceps Extension | 2 | 6-8 | F/F | 1 | 30-60 sec |
| 3 | Preacher Hammer Curl (S2) | Preacher Hammer Curl | 2 | 6-8 | F/F | 0–1 | straight to partner |
| 4 | Triceps Pressdown (S2) | Triceps Pushdown | 2 | 4-6 | F/F | 0–1 | 30-60 sec |
| 5 | DB Wrist Curl (S3) | Cable Wrist Curl | 2 | 10-12 | F/F | 0–1 | straight to partner |
| 6 | DB Wrist Extension (S3) | Cable Reverse Wrist Curl | 2 | 10-12 | F/F | 0–1 | 30-60 sec |
| 7 | Single-Arm Machine Lateral Raise | Cable Lateral Raise | 1 | 20 | F | 0–1 | 1-2 min |
| 8 | Single-Arm Machine Lateral Raise | Cable Lateral Raise | 1 | 10 | F | 0 | 1-2 min |
## 8. Defaults you can change

| Setting | Default |
|---|---|
| Compound / isolation rep range | 6–10 / 10–15 |
| Default RIR | 2 |
| Default rest | 150 s / 90 s |
| Plates | 20×10, 15×8, 10×8, 5×8, 2.5×6, 1.25×0 |
| Bar / Smith bar | 20 kg / 15 kg |
| Default stack | starts at 5 kg, 5 kg steps, no add-ons |
| Dumbbells | 2.5–50 kg in 2.5 kg steps |

An exercise that is not in a routine is planned as 3 sets at the suggestion for the default range, with no warm-ups.

## 9. Constants at a glance

| Constant | Value |
|---|---|
| Single-number band | ±10 %, rounded (20 → 18–22) |
| Later-set slack for an increase | 1 rep under the bottom, at its own effort |
| Big jump threshold | +10 % → hold + one drop set until earned |
| Big-jump readiness | effective = set 1 + **0.3** × drop reps (drop at **70–85 %** of the top load, to failure) ≥ required = Epley reps at the current weight for the bottom of the range at the next |
| Expected short | first session after an increase: down to 2 under the range is not Failed |
| Suggested drop (missed minimum) | 20–25 % lighter, easy change preferred (7-point slack), to failure, aim from e1RM |
| Suggested drop (big-jump hold) | one, after the last working set; about 20 % lighter inside 70–85 %, easy change; aim = last time's drop reps (same weight) or from the e1RM |
| Rep cap (heaviest weight you have; holding before a big jump) | top + 6 reps |
| Overshoot | top + 3 reps, or 2 more in reserve; cap +15 % or 3 grid steps |
| Easy plate change | add-only or remove-only, ≤ 2 plates per side |
| Lighter option after | 3 sessions (2 in a deficit), −5 % |
| Ego freeze reduction | 5 % |
| Re-anchor corrections | ×0.9 for 15+ reps, ×0.9 again if done earlier in the workout |
| Calibration stop effort | RPE 8 |
| Unlogged effort | the slot's prescribed effort; RPE 9 outside a program slot |
| Readiness bands | Green ≥ 55, Yellow ≥ 40, Red < 40 (neutral 60); 14 days to calibrate |
| Training-load penalty | −10 above 1.5× the weekly average |
| Recovery | Ready ≥ 90 %, Recovering ≥ 60 %, Fatigued < 60 %; half-life 48 / 30 h; synergist weight 0.5; gate stays if ≤ 20 % of any day |
| Deload | 87.5 %, 3 reps before failure, 7 days; suggested at 3+ stalled exercises in a week or 3 Red days; 21 days quiet |
| Deficit | ≤ −0.25 kg/week or intake ≤ 85 % |
| Low protein | < 1.6 g/kg |
