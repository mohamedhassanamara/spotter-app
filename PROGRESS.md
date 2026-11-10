# Progress: cardio analysis, Engine rank and Health imports

Active codebase: **Flutter** (`lib/`). Design decisions, formulas and sources: `docs/DECISIONS.md` ("Cardio: analysis, rank and imports").

The adaptive cardio plan (questionnaire, generator, weeks, intensity options, machine picker, Watch/WorkoutKit scheduling, level learning, re-plans, cardio Live Activity) was removed on branch `app-without-cardio-feat`. The complete feature is preserved, untouched, on branch `app-with-cardio-feat`.

- [x] Health reads (native bridge), max HR, Karvonen zones (time in zone only), VO2 norms, VO2 max fix + diagnostics
- [x] Fitness snapshot: VO2 max, resting HR, HRV, HR recovery with ratings, Zone 2 hours this month
- [x] Engine rank (VO2 max only): orb, history chart, ladder, peak, quiet drops, rank-up moment, Hybrid Athlete
- [x] Import from Health: last 30 days, any type but strength, idempotent by HKWorkout UUID, Ignore / Restore, gentle suggestion card
- [x] Session analysis (zones, drift, recovery, load), score and label, personal bests, feedback from the bundled library, details page
- [x] Streak: each calendar day once, one shared source; duplicate-XP guard; launch recompute; duplicate audit (Settings)
- [x] Migration v14 with automatic JSON backup
- Dropped by decision: AI coach notes. No LLM or API calls anywhere.
