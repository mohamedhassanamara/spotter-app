# Apple Watch app

Standalone watchOS 10+ app (`ios/SpotterWatch`, bundle id `com.hassan.spotter.watchkitapp`, `WKRunsIndependentlyOfCompanionApp`, HealthKit entitlement).

- **Strength:** routines synced from the phone; start, log (Digital Crown, effort chip, ✓, undo, add set / drop, skip, supersets, rest timer) and finish on the Watch; saved to Health as Traditional Strength Training by the Watch; the phone records the sets (source = Watch) and runs XP / PRs / ranks / streak.
- **Mirroring is one-way:** Watch → phone, read only (`startMirroringToCompanionDevice`). A phone-started workout is never mirrored and never launches the Watch; while a Watch workout is running the phone's Start explains instead.
- **Layout:** `Core/` is pure Swift (models, weight grid, strength session state machine, wire payloads, sync state): unit-tested on the Mac with `cd ios/SpotterWatch && swift test`. `App/` is SwiftUI + HealthKit + WatchConnectivity.
- Schema: `docs/WATCH_SCHEMA.md`. After adding or removing a Swift file in `ios/SpotterWatch/{App,Core}` or `ios/Runner`, run `python3 tool/pbx_sync_watch.py`.
- Reliability: every end path goes through `WorkoutController.finalize()` (session ended, builder finished once, state on disk cleared); the session state is written after every set and recovered with `recoverActiveWorkoutSession`; results wait in an outbox and re-send until the phone merged them (idempotent).

## Real-device checklist: strength (Phases 0 to 3)
1. Install: from Xcode run **Runner** on the iPhone, then the **SpotterWatch** scheme on the Watch (or let the iPhone's Watch app install it). Both are signed with team `QJ8YWCRWY5`; the profiles need the Watch UDID (Xcode → Signing & Capabilities, Automatically manage signing).
2. Open Spotter on the Watch once; allow Health access (heart rate, active energy, workouts). The first-run "Start here" card appears.
3. iPhone → Settings → Apple Watch: shows *Installed · reachable now*. Tap **Sync now**: "Synced just now".
4. Watch Home: "Today: <routine>", the other routines, "Synced just now". Open a routine: the exercise list matches the phone.
5. Change a routine's sets or the gym's weights on the phone: within ~10 s the Watch shows it (reopen the routine).
6. **Phone away:** put the iPhone in airplane mode / leave it behind. Start the workout on the Watch: it runs. Log sets with the Crown (weights follow your plate / dumbbell steps), tap the effort chip, ✓. Check the rest haptic when the timer ends.
7. Undo last set, Add drop (−20%), Skip, Add set, previous/next exercise; supersets alternate and rest only after the round.
8. Page 2: Pause / Resume, Lock. Page 3: heart rate, time, calories. Lower your wrist: the Always-On view shows only timer, heart rate and set.
9. **Kill the Watch app mid-set** (swipe it away in the app switcher). Reopen: the workout is still there with every logged set, the timer continues.
10. End → Save workout. The summary shows time, sets, volume, heart rate, calories.
11. **Exactly one Health entry:** Health → Browse → Activity → Workouts: one *Traditional Strength Training* for that time. Fitness app on the Watch/phone shows no lingering workout; the Watch is out of workout mode.
12. Bring the iPhone back (airplane mode off), open Spotter: the workout is merged (history shows it, source Watch), the after-workout flow opens (XP, rank, streak). Open the app a second time: nothing doubles.
13. **Mirroring:** start a workout on the Watch with the iPhone nearby and Spotter closed or in the background: the phone shows the live bar "Live workout from your Watch"; open it: routine, current exercise, sets as logged, rest countdown, heart rate. It has no controls.
14. **Reconnect mid-workout:** during a mirrored workout turn on the iPhone's airplane mode for a minute, log two sets, turn it off: the phone says "Reconnecting…", then shows both sets without waiting for the end.
15. **Kill the phone app mid-mirror,** relaunch it: the live bar returns within a minute (the Watch retries the mirror every 20 s and when the phone is reachable).
16. **Phone-started workout is NOT mirrored:** start a workout on the iPhone: nothing appears on the Watch and the Watch app does not launch. While a Watch workout runs, the phone's Start shows "A workout is running on your Watch".
17. Discard on the Watch (End → Discard): nothing is saved to Health; the phone has no record.
18. Sync freshness: leave the phone closed for 8 days (or change the date): the Watch shows "Your plan is 8 days old…".

## Real-device checklist: cardio
1. Cardio plan on the iPhone with your chosen days. Settings → Apple Watch → Sync now. On the Watch: Cardio shows the plan name, "Today n/m", today's session with ⓘ (steps), View plan (Monday to Sunday with Done / Missed / Skipped / Moved states) and "Still to do".
2. Open today's session: choose the machine, then the intensity option (the recommended one is marked, with its why; Push harder shows its warning on a Red day), Start.
3. Haptics: a different pattern at a step change to run/faster (up) and to walk/slower (down), a click 10 s before a step ends, a stop at the end. Heart rate above or below the range for 10 s buzzes, again at most every 30 s, and once (success) when it is back in range.
4. Machine session (bike, elliptical, stairs): level − / + on the main page; skip step, pause and lock on the second page; time, calories and the phone link on the third.
5. End → Save workout: the Workout is saved to Health with the right type (Running / Cycling / Elliptical / Stair Climbing), the emoji rating appears, then the summary (time in zone, average and max heart rate).
6. On the iPhone: the session is merged (planned session done, results with time in zone and drift, the Watch rating, adaptation), the results screen opens; open the app twice: nothing doubles. Exactly one Health workout.
7. Missed session: leave a session undone past its day; it shows "Still to do" on both devices until Sunday. Start it on the Watch on another day: the planned day reads "Moved to …". Skip one on the Watch: the iPhone shows it skipped.
8. Mirroring: start on the Watch with the iPhone nearby: the live bar shows the session; the live view shows the step, countdown, target range and heart rate (read only).
9. Phone away / reconnect / kill the Watch app mid-session: the session keeps recording, resumes at the right step after a relaunch, and resends its state when the phone is back.
