# Library v2 naming rules

Every library name has the form **Equipment + Movement + Variant**, in title case. Examples: `Dumbbell Incline Bench Press`,
`Machine Seated Hip Abduction`, `Smith Machine Squat`, `EZ-Bar Curl`. Bodyweight exercises carry no equipment word
(`Pull-Up`, `Chest Dip`).

The rules are implemented as `nameExercise(datasetName, equipment)` in `lib/features/library/domain/v2/library_naming.dart`
and tested in `test/library_v2/library_rules_test.dart`. Every library build applies them
(`test/tool/library_v2_build_test.dart`). A name fixed in Settings → Debug → Library review (exported to
`tool/library/overrides.json`) replaces the generated name. Nothing else does.

## 1. Equipment word (from the dataset's equipment field)

| Dataset equipment | Label | Also removed from the movement |
|---|---|---|
| leverage machine | **Machine** | lever, leverage, machine |
| smith machine | **Smith Machine** | smith |
| sled machine | **Sled** | sled |
| ez barbell | **EZ-Bar** | ez bar, e-z bar, ez-barbell, sz-bar |
| barbell, olympic barbell | Barbell | |
| trap bar | Trap Bar | |
| dumbbell | Dumbbell | dumbbells |
| cable | Cable | |
| kettlebell | Kettlebell | kettlebells |
| band, resistance band | Band | |
| medicine ball, stability ball, bosu ball | Medicine Ball, Stability Ball, BOSU Ball | exercise ball, swiss ball |
| weighted | Weighted | |
| roller, wheel roller | Foam Roller, Ab Wheel | |
| hammer, tire | Sledgehammer, Tire | |
| body weight, assisted, rope | *(none)* | bodyweight |

The equipment word always comes first, and only once: every synonym is removed from the movement, including "on a bench
with a barbell" phrasings. There are two exceptions:

- **Assisted machines** (`assisted pull-up` on a lever machine) are named by the movement alone: `Assisted Pull-Up`.
- **Machine leg curls** read the way gyms label them: `Seated Leg Curl (Machine)`, `Lying Leg Curl (Machine)`. They are
  not named `Machine Seated Leg Curl`. The list is `suffixForms`.

A name that is only the equipment (`sledgehammer`) stays as it is.

## 2. Presentation markers removed

`v. 2`, `v. 3`, `(male)`, `(female)`, `(back pov)` and `(side pov)` mark the same movement filmed another way. They are
removed from the name. When the plain entry also exists, dedupe merges them into it and keeps the plain entry's GIF
(preference order: plain, male, female, v. 2, v. 3, back, side). Their original names stay as search aliases.

## 3. Consistent spellings

| Written in the dataset | Becomes |
|---|---|
| tricep, triceps / bicep, biceps | Triceps / Biceps |
| pull up, pullup, pull-ups | Pull-Up (also Chin-Up, Push-Up, Sit-Up, Step-Up, Muscle-Up) |
| pull down, pulldowns / push down, press down | Pulldown / Pushdown |
| lateral pulldown | Lat Pulldown |
| rdl | Romanian Deadlift |
| stiff leg, stiff-legged | Stiff-Leg |
| one arm, single arm, 1 arm, one hand | Single-Arm (and Single-Leg) |
| alternate | Alternating |
| close grip, wide grip, reverse grip … | Close-Grip, Wide-Grip, Reverse-Grip … |
| fly, flye, flyes, flys | Fly |
| skullcrusher, skull crushers | Skull Crusher |
| bent over, straight leg | Bent-Over, Straight-Leg |
| t bar, v bar, v up, sz-bar | T-Bar, V-Bar, V-Up, EZ-Bar |
| plurals (squats, curls, rows, raises, dips …) | singular |
| (with rope), (rope attachment) | (Rope) |
| typos: revers, peacher; mojibake `в°` | reverse, preacher; ° |

## 4. Title case

Every word is capitalised except the small words (with, on, of, and, to, the, a, an, in, at, for, or, into, onto, from,
vs), also inside hyphenated words (`High-to-Low`). Acronyms keep their form: EZ-Bar, JM, BOSU, TRX, T-Bar, V-Bar, V-Up,
L-Sit, and the letters Y, T, W, I, X.

## 5. Aliases (search)

An entry is found by its name and by these aliases:

- the dataset's original name, and the names of the duplicates merged into it;
- for my exercises: the old library name, the names in my routines, the Liftoff names that map to it, and the program
  (Min-Max) names and substitutions.

The app also adds the names my sessions and routines were logged under (`buildAliases`). Search keeps the hyphen and
plural normalisation: "pullup", "pull up" and "pull-ups" all find `Pull-Up`.

## 6. Names in history

Set values never change. A session row that was logged under its own name (`display_name`, e.g. every Liftoff import)
keeps that name. A row moved to another id by the migration keeps the old exercise's name. Rows without their own name
show the exercise's current (v2) name.
