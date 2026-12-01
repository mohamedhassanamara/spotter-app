# Weight and rep recommendation: the full algorithm

How Spotter decides the weight and reps it shows for each exercise, every input it uses, and the five default routines with the author's prescribed rep ranges and warm-up sets.

Sources (all verified against the code on branch `app-fable-experience`):
`lib/features/coach/domain/suggestion_engine.dart`, `coach_context.dart`, `energy.dart`, `lib/features/readiness/domain/readiness.dart`, `lib/features/recovery/`, `lib/core/domain/{training,gym,equipment}.dart`, `lib/features/program/domain/program.dart`, `assets/programs/min_max_canonical.json`, `assets/programs/my_routines.json`.

---

## 1. Big picture

The engine is **double progression on the weights that physically exist in your gym**, followed by three *softening* layers (readiness, muscle recovery, nutrition) that can only make a day **repeat** and never lower the weight. Every number comes with a written explanation (`why`) listing its stages: `Base → Rule → Readiness → Recovery → Nutrition → Weight`.

Design guarantees:

- The **number of sets is never changed** by any coaching input. It always comes from your routine.
- The **weight is never lowered by readiness, recovery, nutrition or missed reps.** The only ways down are listed in section 6 and each one shows a `↓ from X kg: reason` note. A decrease without a stated rule is a bug (asserted in debug builds and tests).
- Suggestions only land on **weights that exist** (your gym equipment grid plus any weight you have ever logged on that exercise).

One suggestion is produced **per program slot**, so a 4–6 slot and a 1×20 slot of the same exercise each get their own weight, using only history done at that same rep range.

## 2. Inputs

| Input | Where it comes from | Used for |
|---|---|---|
| Rep range (min–max) | Program slot, or your routine override, or Settings default (compound 6–10, isolation 10–15) | The progression target |
| Target sets | Routine row | Copied through unchanged |
| Target RIR (reps in reserve) | Program slot per set (0 = failure); default 2 for ad-hoc | The effort the top of the range must be hit at |
| History | Finished sessions of this exercise **at this rep range** (`logsForRange`); falls back to all logs if never done at that range | The base session |
| Weight grid | Settings → My gym equipment, load type, step, max load, plus every logged working weight | Which weights exist |
| Readiness | HRV, resting HR, sleep vs. your 30-day baseline, plus a training-load penalty | Green/Yellow/Red day |
| Muscle recovery | Fatigue model per muscle | "Fatigued" prime movers |
| Ego freeze | Ego flag on this exercise | The one deliberate drop |
| Form reset | You chose a lighter weight on purpose | Restart progression from that weight |
| Bodyweight | Latest bodyweight, only for bodyweight-loaded lifts (pull-ups, dips, assisted) | Percentages and e1RM use bodyweight + added load |
| Energy | Bodyweight trend and nutrition (Apple Health) | Explanatory notes only |
| Compound flag | Exercise library | Compound vs. isolation defaults, warm-up count |

## 3. Effort and e1RM

- **Effort** is stored as RPE and chosen with a one-tap selector: `F` = RPE 10 (failure), `1` = 9, `2` = 8, `3+` = 7. RIR = 10 − RPE. A set logged without effort is assumed **RPE 9**.
- **Estimated 1RM** (Epley on effective reps): `e1RM = weight × (1 + (reps + RIR) / 30)`, with `RIR = 10 − RPE`. For bodyweight-loaded lifts, `weight` is bodyweight + added load.
- **Working sets** are completed, non-warm-up sets that are not drop sets, myo-reps or static holds. Only working sets drive progression.

## 4. The weight and rep algorithm, step by step

### Step 0. Pick the base session

1. Take finished sessions of this exercise at this slot's rep range that have working sets.
2. If a **form reset** exists, ignore sessions before its date.
3. If there is **no history at all** (and no reset) → go to *Calibration* (4.1).
4. Sessions the coach marked as a "technique day" are skipped as a base (use the last normal session instead). If none exist, all sessions are used.
5. The **last** remaining session is the base. `lastTop` is its heaviest working weight.

### 4.1 Calibration (first time ever)

- Start weight by equipment: barbell **20 kg** (empty bar), dumbbell = **smallest step**, machine/cable = **2 × the increment**, kettlebell **8 kg**, bodyweight/other **0**. It is snapped up onto the grid.
- **Assisted machines** start at about **half of bodyweight** as assistance, snapped down.
- The sets ramp up: add weight each set while form stays clean and stop every set at **RPE 8 (2 reps left)**. Reps shown = bottom of the range.
- The best working set of that session seeds the next suggestion (4.2, seeded branch).

### 4.2 Re-anchoring: after calibration, or when no recent sets exist at this rep range

Take the best set (highest e1RM) of the **last 3 sessions** and solve for the weight that gives `range.min` reps at the target RIR:

```
weight = e1RM / (1 + (range.min + targetRIR) / 30) − bodyweight
reps   = range.min
```

This is the only place a number is *derived* rather than stepped. Because it can come out lower than last time (for example imported 10–12 work reused for a 4–6 slot), it carries the reason "you have no recent sets at this range, so it starts from your best estimated max".

### 4.3 Normal progression (history exists at this range)

Let `maxRpe = 10 − targetRIR`, `failed` = any working set below `range.min`, `allTop` = every working set reached `range.max` at RPE ≤ `maxRpe`, and `minTopReps` = the fewest reps among the sets at the top weight.

| Case | Condition | Weight | Reps |
|---|---|---|---|
| **Failed** | Any working set < `range.min` | Hold `lastTop` | `range.min` |
| **Increase** | All sets at the top of the range at the prescribed effort | Next available weight on the grid | `range.min` |
| **Extend (big jump)** | Top reached, but next weight is more than **+10 %** heavier and `minTopReps < range.max + 2` | Hold `lastTop` | `min(range.max + 3, max(range.max + 1, minTopReps + 1))` (aims for top + 2, up to top + 3) |
| **Heaviest you have** | Top reached, no heavier weight exists | Hold | `min(range.max + 3, minTopReps + 1)` |
| **Machine max** | Top reached at the max load | Hold | `minTopReps + 1`, no cap ("Machine max reached: progress with reps or switch variation") |
| **Within range** | Otherwise | Hold `lastTop` | `min(range.max, minTopReps + 1)` (beat last time on one set) |

Notes on the rules:

- **Going to failure is never a failed set.** Only missing the *bottom* of the range counts as failed. The *top* only counts when hit at the prescribed effort (for RIR 0, any set that reaches the top reps; for RIR 2, RPE ≤ 8).
- **Missing reps never lowers the weight.** It holds and retries. After **3 sessions in a row below the range at the same weight**, a lighter option (5 % less on the effective load, snapped down, at least one step) is *offered*. It is never applied automatically.
- **Big-jump test:** `jump = (nextWeight − lastTop) / max(1, lastTop + bodyweight)`. Anything above 0.10 makes you earn extra reps first. This is the author's fallback rule ("if adding weight drops you below the range, keep the weight and extend the range slightly, e.g. 6–8 → 6–10").
- **Form-reset hint:** if the last session was one grid step below the best of the 3 sessions before it *and* hit the top of the range, the app suggests using "Form reset" so progression restarts from that lighter weight. It never applies it.

The author's rule behind all of this: *"Once you can perform all working sets at the top of the rep range, increase the load next session."*

### Step 5. Ego freeze (the one deliberate way down)

If an ego flag is active for this exercise, progression is frozen for its duration:

```
frozen = snapDown((baseWeight + bodyweight) × 0.95 − bodyweight)
weight = min(weight, frozen);  reps = range.min;  kind = egoFreeze
```

An **ego set** is: override of the suggestion **and** reps below the bottom of the range (too heavy). Going to failure inside the range is never ego lifting. A **good override** (heavier than the suggestion by more than 5 %, still inside the range, at the prescribed effort) counts as disciplined and is never flagged.

### Step 6. Readiness (never lowers the weight)

**Daily readiness score (0–100)** from three metrics compared with your own 30-day baseline (mean and standard deviation):

| Metric | Weight | Direction |
|---|---|---|
| HRV | 0.4 | higher is better |
| Resting heart rate | 0.3 | lower is better (z inverted) |
| Sleep | 0.3 | longer is better; under 6 h adds an extra −1.0 z per missing hour |

`combinedZ` = weighted mean of the available z-scores, clamped to [−2, 2]. A metric needs at least 3 baseline samples. Score = `60 + z × 30` for z ≤ 0 and `60 + z × 20` for z > 0, rounded and clamped to 0–100, so a normal day is **60**.

| Band | Score |
|---|---|
| Green | ≥ 55 |
| Yellow | 40–54 |
| Red | < 40 |

- **Calibration:** with fewer than **14 days** of data the day is treated as Green (neutral score 60). Missing data is also neutral.
- **Training-load modifier:** if a prime-mover muscle group's working sets in the last 7 days exceed **1.5×** its weekly average over the 28 days before that, the exercise's readiness gets **−10**.

**Effect:** if the day is not Green, or a prime mover is **Fatigued** (see below), the suggestion becomes **Repeat**: last session's top weight and its best reps at that weight (clamped to `range.min … range.max + 3`), all sets. An "increase" becomes "add reps". The weight is never lowered for readiness.

### Step 7. Muscle recovery

Each working set adds fatigue to the muscles it hits, scaled by effort (failure 1.0, 1 left 0.85, 2 left 0.7, 3+ left 0.5; drop/myo/hold = 0.5; unknown effort counts as failure). Fatigue decays exponentially with a half-life of **48 h** for large muscles (quads, hamstrings, glutes, lats…) and **30 h** for small ones. Recovery percentage bands: **Ready ≥ 90 %**, **Recovering ≥ 60 %**, **Fatigued < 60 %**. Only a muscle that received at least half a set's contribution counts as "hit". If a **prime mover** of the exercise is Fatigued, the same "Repeat" rule as Step 6 applies.

### Step 8. Nutrition and bodyweight trend (explanatory, modest)

| Signal | Rule | Effect |
|---|---|---|
| Bodyweight trend | Slope over 28 days, needs ≥ 4 weigh-ins over ≥ 14 days. Below −0.2 kg/week = losing, above +0.2 = gaining | Note only |
| Deficit | Losing ≥ 0.25 kg/week, or 7-day intake ≤ 85 % of the 28-day average (needs ≥ 4 logged days in 7 and ≥ 10 in 28) | Note: stalls are expected, missed reps hold the weight and nothing is lowered |
| Protein | 7-day protein under **1.6 g/kg** | One-line note, loads unchanged |

Nutrition never adds or cuts load.

### Step 9. Snap to the grid

```
weight = max(weight, minLoad)            // 0 kg, or −bodyweight for assisted
if weight exists on the grid: use it
else: snapDown(weight)                    // the next lighter weight you have
if below minLoad: snapUp(minLoad)
```

Grid per load type (smallest plate default 2.5 kg):

| Load type | Available weights |
|---|---|
| Plate-loaded, one side | multiples of the smallest plate (2.5 kg) |
| Plate-loaded both sides, barbell | steps of a pair of plates (5 kg); barbell starts at the 20 kg bar |
| Stack / cable | from 5 kg in 5 kg steps (default; per-exercise override) |
| Dumbbell | your dumbbell list (default 2.5–50 kg in 2.5 kg steps) |
| Assisted machine | 0 and negative stack positions (assistance) |
| Bodyweight | 0 and added load in 2.5 kg steps |
| Max load | A cap per exercise: nothing above it |

Every weight you have logged on an exercise also counts as available, unless you set that exercise's load type or stack by hand.

### Step 10. The decrease rule

If the final weight is below `lastTop` (and the rep range matched), one of these reasons must be shown: calibration seeding, no recent sets at this range, ego freeze, max load below last weight, or "that weight isn't available in your gym".

### Output

`Today: 60 kg × 6, 2 sets, stop at 0 reps in reserve`, or `Repeat: …` when readiness or recovery held the day. Also returned: kind (calibration, seeded, increase, addReps, egoFreeze), band, form-reset hint, max-reached flag, down note and the optional lighter option.

### Quick worked example

Chest press, slot 4–6 reps, RIR 0, one-side plate machine (2.5 kg steps), last session 57.5 kg × 6, 6 (both at failure), readiness Green:
`allTop` is true and the next available weight is 60 kg, a 4.3 % jump (under 10 %). Result: **60 kg × 4, 2 sets**.

- Same session but readiness Yellow: **Repeat 57.5 kg × 6**, the weight is not lowered.
- Same session but last time was 57.5 kg × 5, 4: within the range, so **57.5 kg × 5** (beat last time on one set).
- A 20 kg → 25 kg stack jump (+25 %) would instead say "extend to 8–9 reps at 20 kg first" before moving up.

## 5. Warm-up recommendation

Warm-ups come from the **author's percentage pyramid** applied to today's suggested working weight of the slot's first working set. They are skipped on calibration days (no known working weight).

### 5.1 How many warm-up sets

Each slot has a range `min–max` (see the routine tables). The count used is:

```
count = max   if (it is the first exercise of the day) or (the exercise is a compound)
        min   otherwise (isolation work: get to the work sets fast)
```

A count of 0 means no warm-up sets. Counts above 4 use the 4-set pyramid.

### 5.2 The pyramid (percent of today's working weight)

| Warm-up sets | Set 1 | Set 2 | Set 3 | Set 4 |
|---|---|---|---|---|
| 1 | 60 % × 6–10 | | | |
| 2 | 50 % × 6–10 | 70 % × 4–6 | | |
| 3 | 45 % × 6–10 | 65 % × 4–6 | 85 % × 3–4 | |
| 4 | 45 % × 6–10 | 60 % × 4–6 | 75 % × 3–5 | 85 % × 2–4 |

- The reps are **prefilled at the low end** of each range (for example 6, then 4, then 3).
- Weight = `max(increment, roundToIncrement(workingWeight × pct))`, then snapped to the weights that exist in your gym (never below one increment when the working weight is loaded; bodyweight exercises stay at 0).
- Effort: light and not fatiguing. Rest between warm-up sets: **0–60 s**. Warm-ups never count for e1RM, ranks, PRs or progression.
- Example: working weight 100 kg, 3 warm-up sets: 45 kg × 6, 65 kg × 4, 85 kg × 3.

### 5.3 General warm-up (before the session)

5–10 min of light cardio (treadmill, stairmaster, elliptical, bike), then optionally: arm swings and arm circles (10 per side), front-to-back and side-to-side leg swings (10 per side), cable external rotation (15 per side). Tip from the author: do the dynamic stretches during the warm-up sets of the first exercise to save time.

## 6. Every way the weight can go down

| Reason | Applies when |
|---|---|
| Ego freeze | An ego flag is active: 5 % below the frozen base weight until it expires |
| Calibration seeding | First session after calibration: weight comes from e1RM |
| No recent sets at this range | History exists only at other rep ranges: weight re-derived from the best e1RM of the last 3 sessions |
| Max load | The exercise's max load is below the last weight |
| Weight not available | The exact target does not exist on your grid and the next lighter one is used |
| Your choice | The "lighter option" after 3 sessions below range, or a Form reset: only if you pick it |

Readiness, recovery, nutrition and missed reps **never** lower the weight.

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
| Compound rep range | 6–10 |
| Isolation rep range | 10–15 |
| Default RIR | 2 |
| Default rest, compound / isolation | 150 s / 90 s |
| Smallest plate | 2.5 kg |
| Bar weight | 20 kg |
| Default stack | starts at 5 kg, 5 kg steps |
| Dumbbells | 2.5–50 kg in 2.5 kg steps |

An exercise that is not in a routine is planned as 3 sets at the suggestion for the default range, with no warm-ups.

## 9. Constants at a glance

| Constant | Value |
|---|---|
| Failure reduction (lighter option) | 5 % |
| Ego freeze reduction | 5 % |
| Calibration stop effort | RPE 8 |
| Big jump threshold | 10 % |
| Extended reps before a big jump | top + 2 (up to top + 3) |
| Sessions below range before a lighter option | 3 |
| Default RPE if not logged | 9 |
| Readiness bands | Green ≥ 55, Yellow ≥ 40, Red < 40 (neutral 60) |
| Readiness calibration | 14 days; baseline window 30 days |
| Training-load penalty | −10 when last 7 days > 1.5× weekly average |
| Recovery bands | Ready ≥ 90 %, Recovering ≥ 60 %, Fatigued < 60 % |
| Recovery half-life | 48 h large muscles, 30 h small |
| Deficit | ≤ −0.25 kg/week or intake ≤ 85 % of average |
| Low protein | < 1.6 g/kg |
