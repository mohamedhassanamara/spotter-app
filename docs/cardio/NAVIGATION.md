# Navigation map (cardio)

Bottom tabs: **Home · Train · Cardio · Progress · Profile** (the Library is a segment inside Train).

```
Home ─ Cardio card ─────────────────────────────► Cardio tab
Train ─ [Routines | Library]
Cardio tab (/cardio)            Today · This week · Engine · My plan
 ├─ Get started / Edit goal ──► /cardio/setup (questionnaire, 6 steps)  ── Create ──► back to /cardio (tabs visible; the
 │                                                                         explainer opens once on the first visit)
 ├─ ⓘ ────────────────────────► /cardio/guide (How your plan works, 3 cards) ── Got it / ✕ ──► /cardio
 ├─ Full plan ────────────────► /cardio/plan (phases, this week open, others collapsed)  ── back ──► /cardio
 ├─ Engine card ──────────────► /cardio/engine (orb, numbers, history chart, ladder)     ── back ──► /cardio
 └─ Start ────────────────────► /cardio/prep (machine, how hard, guidance) ─ Start ─► /cardio/session (live)
                                   └─ End / See results ─► /cardio/result/:id (rating, what happens next, XP)
                                        ├─ Engine rank-up ─► /cardio/rank-up ─ Continue ─► result
                                        └─ Done ───────────► /cardio
Settings (from Home / Profile) ─ Cardio plan ──► go(/cardio) · Edit questionnaire ──► go(/cardio/setup)
Profile ─ Strength + Engine card ──► go(/cardio/engine)
Debug: Engine forms, Leg-day prediction check.
```
Every route is a push onto the Cardio branch or a root-level full-screen route that ends with `go('/cardio')`: no dead ends (covered by `cardio_nav_flow_test`, `cardio_phase2_flow_test`).
