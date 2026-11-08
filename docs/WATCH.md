# Apple Watch: the Spotter Watch app

## How it works
- **Watch app** (`ios/SpotterWatch`, watchOS 10+, bundle `com.hassan.spotter.watchkitapp`): an `HKWorkoutSession` + `HKLiveWorkoutBuilder` with the activity type of the machine
  (outdoor/indoor run, indoor cycling, stair climbing, elliptical). It saves the workout to Health **once** (a single "finish requested" flag guards End on the Watch, End on the phone and the system ending the session).
  It shows the current step, the step timer, the target range and the live heart rate; it buzzes at step changes and, quietly, when the heart rate stays outside the range (10 s before the first alert, no faster than every 30 s, a 15 s grace after each step change).
- **Phone → Watch:** tapping Start sends the plan (WatchConnectivity application context) and calls `HKHealthStore.startWatchApp(with:)`; the Watch app launches and starts the session by itself.
- **Watch → phone:** the Watch **mirrors** its workout session to the phone (HealthKit mirroring, iOS 17 / watchOS 10). Elapsed time, step and heart rate arrive about once a second; WatchConnectivity messages are the fallback channel. The session screen shows how old the reading is, and "delayed N s" when messages are slow.
- **Connection states** (`lib/features/cardio/domain/watch_link.dart`): connecting → live → reconnecting → lost. Reconnecting retries after 1, 2, 4, 8, 15, 30, 30, 30 s, immediately when the Watch becomes reachable, and on the "Reconnect" button.
  The session screen card and the live workout bar show the state. While connecting (the Watch never answered) there is also "Continue on phone only".
- **The Watch never stops because the phone is away.** When the link returns, the phone takes the Watch's elapsed time (`watch_resync.dart`). If the phone app was killed, on the next launch it asks the Watch for a snapshot and the mirror and rebuilds the live session from the stored record.
- **Ending:** End on either device ends both. From the phone: the Watch ends and saves, the phone waits up to 8 s for "saved", then runs the after-workout flow reading the data (the live-streamed readings are the fallback if Health has not got them yet). From the Watch: the phone notices and runs the same flow.
- **WorkoutKit** (scheduling into the Watch's Workout app) is only the fallback when the Spotter Watch app is not installed. `workoutkit_ledger.dart` / `workoutkit_manager.dart`: never scheduled twice for the same session and day; removed when the session finishes or is cancelled; stale ones (another day, or a session already done) removed at every launch.

## Build and signing (checked on this Mac)
- Xcode 27.2 with the watchOS 27.2 SDK; team `QJ8YWCRWY5` (paid; the `com.hassan.spotter` profile already has HealthKit). The Watch target uses automatic signing: the first build for the phone creates the profile for `com.hassan.spotter.watchkitapp` (HealthKit is in its entitlements). Xcode must be signed in to the account (it is: the profiles are there).
- The Watch app is embedded in the iOS app ("Embed Watch Content"), so installing Spotter on the iPhone installs it on the paired Watch. Versions are shared with the phone (`FLUTTER_BUILD_NAME/NUMBER`): they must match for the install.
- **Flutter needs a device id for builds that include a companion app:** `flutter build ios --simulator -d <simulator id>` (and `flutter test integration_test/... -d <id>` as before).
- Compiled and checked here: Watch target for the watchOS simulator SDK and the watchOS device SDK; the iOS app with the Watch app embedded (versions and `WKCompanionAppBundleIdentifier` verified in the built bundle).

## Limitations found
- **Not run on a Watch.** This Mac has the watchOS SDK but no watchOS simulator runtime, and your iPhone and Watch were offline. The Watch's HealthKit session, mirroring and WatchConnectivity code is compiled and its pure logic is unit-tested (plan stepping, zone alerts, wire messages: `cd ios/SpotterWatch && swift test`, 18 tests), but the runtime behaviour is exactly what the checklist below verifies.
- Mirroring and `startWatchApp` need the Watch awake and reasonably close; a locked or sleeping Watch can take a few seconds (the phone says "Waiting for Watch…"). The first launch of the Watch app asks for Health permission on the Watch: do it once before relying on auto-start.
- If the phone app was killed and the Watch is unreachable for the first 6 s after reopening, the live screen is not rebuilt at that launch (the Watch keeps recording and saves normally; the phone tries again at the next launch).
- WorkoutKit workouts scheduled by earlier versions are not in the ledger, so they are not removed automatically: delete those once by hand in the Watch's Workout app.

## Real-device checklist
Setup: iPhone and Watch paired, both unlocked, Developer Mode on both. Run `flutter run -d <iPhone>` (or install from Xcode). Open Spotter once on the Watch and allow Health access. Cardio → pick a session → turn "Apple Watch" on: it should say "Spotter Watch app found".

1. **Auto-start:** tap Start on the phone. The Watch app opens by itself within a few seconds and the timer runs; the phone shows "Watch live". The Workout app on the Watch shows nothing scheduled.
2. **Live heart rate on the phone:** the BPM on the session screen follows the Watch within ~2 s ("from your Watch · 1 s ago"); the zone hint changes when you go above/below the range; the Watch buzzes (down = ease off, up = faster) after ~10 s outside the range, and once when you are back.
3. **Plan on the Watch:** the step name, the countdown, "Target 138–151" and "Next:" match the phone at every step change, with a haptic.
4. **Disconnect (Bluetooth):** turn Bluetooth off on the phone for a minute. The phone card says "Reconnecting to Watch…" (live bar: "Reconnecting…"), the Watch keeps counting and shows the phone as unreachable. Turn Bluetooth on: the card returns to "Watch live" within seconds and the phone's time jumps to the Watch's time.
5. **Disconnect (airplane mode):** same with airplane mode on the phone for 2+ minutes (the card may reach "Watch connection lost"). After turning it off, tap Reconnect if it does not come back alone: time and step resync.
6. **Phone app killed:** swipe Spotter away mid-session, wait 30 s, reopen it. Within ~6 s the live bar is back with the right time and step; the session continues; End still works.
7. **End from the Watch:** End → "End and save" on the Watch. The phone opens the after-workout flow with the heart-rate data; Health has **one** workout.
8. **End from the phone:** End session → End and save. The Watch ends too ("Session saved"); the results show the data; Health has **one** workout (open Health → Workouts: no duplicate).
9. **Discard:** End → Discard on the phone: the Watch ends without saving; no workout in Health.
10. **Watch not available:** Start with the Watch locked in a drawer or Bluetooth off: the card says "Waiting for Watch…" with Retry and "Phone only"; "Phone only" lets the session run on the phone alone (and stores it as a phone session).
11. **Fallback:** delete the Spotter app from the Watch (phone Watch app → remove), then Start: the old WorkoutKit path schedules the session (the switch says it goes to the Workout app).
12. **No leftovers:** after finishing or discarding in step 11, open the Workout app on the Watch: Spotter's scheduled workout is gone. Schedule one and do not run it; next day, open Spotter once: it is removed. Starting the same session twice schedules only one.
