# Apple Watch, Wear OS and widgets

The iPhone owns the workout. The Watch shows it, changes it and records it; it never keeps a second version of its own.

## The link
| Direction | What | How |
|---|---|---|
| iPhone → Watch | `live`: the running workout, rest, what was applied (`acked`), the last result; `plan`: the routines as they would start now | zlib-packed JSON in the application context (the newest replaces the older), and as a message when the Watch app is open |
| Watch → iPhone | one command per tap: `start`, `log`, `unlog`, `edit`, `addSet`, `day`, `rest`, `skipRest`, `finish`, `discard`, `recording`, `record`, `setting`, and for cardio `cardioStart`, `cardioPause`, `cardioResume`, `cardioSkip`, `cardioFinish`, `cardioDiscard` | a message when reachable, otherwise a queued transfer. All unconfirmed commands are sent again until the iPhone confirms them |
| Watch → phone (Wear OS only) | a press on the music page: toggle, next, previous, louder, quieter | message `/spotter/media`, never repeated |
| Watch → iPhone | the heart rate of the moment: every reading in cardio (also in battery saver), every 10 s while lifting | messages only; lost ones do not matter |

- A command is applied once (its id is remembered) and in order (`seq`), with the time of the tap: a set logged while the iPhone was away
  gets its real time.
- Sets of a workout started on the Watch are named `r{routine exercise}:{w|s|d|m|h}{n}` until the iPhone has given them ids.
- The plan is the result of the real "Start" in a database transaction that is rolled back, so both show the same weights.
- On a Yellow or Red day every open set that can change carries its other plan (`alt`), and an exercise says which one it follows (`day`). `I feel good` is
  on the controls page (whole workout) and on top of the exercise list (this exercise). The change shows at once; the phone then sends the real sets.
- A workout with logged sets is never replaced by one started on the other device: the newer one waits.

Code: `lib/features/watch`, `ios/Runner/WatchBridge.swift`, `ios/SpotterWatchApp` (`Core` has no UI and is tested by `swift test` there).

## Cardio
The same link carries cardio sessions. `live.cardio` is the running session (`CardioRun`: steps, start, pauses, skips), `plan.cardio` what can be
started here: today's session with its ways to do it, what is still open this week, easy ones, and the machines.

- Cardio has its own card with Start under the next workout, every day: the session that is due, on a day without one the next (`early`), else an easy
  30 minutes. Only once today's session is done is it just a row.
- `days` is the week to look at (`Week plan`), done and coming; a tap opens a session with its Start on any day, a race only from its day on.
- Where a session stands is worked out from the clock on each device, so both turn over on the same second and nothing is sent per second.
- Its id starts with `c-`; that is how `recording`, `record` and the heart-rate messages find it.
- Heart-rate ranges are sent for running; the machine's offset is taken off on the watch, so the machine can be changed without the phone.
- A pause belongs to the session, and the recording follows it. When the system pauses the recording, the session is paused.
- `RunCoach` decides what is felt: three taps and a buzz at every new part, "ease off" or "pick it up" after 15 s outside the range, never in the
  first minute of a part or in parts under two minutes, because the heart answers late.
- It is recorded as its own type with distance. A session started on the phone wakes the watch with that type.
- **One permission question.** The phone asks for everything both need. Asked separately, a second sheet right after the first never
  answers on iOS, and the Watch would open the question again on the phone.

## Apple Health: exactly one workout
The Watch records with `HKWorkoutSession`, so the workout has heart rate, energy and the rings, like the built-in app's. When it recorded, it
saves and the iPhone does not. When it reports that it could not save, or is silent for 12 hours, the iPhone saves a plain one.
After a crash the Watch takes its session up again and deletes partial copies.
Average, highest, energy, zones and a small graph are kept in the setting `heart:<session id>`; deleting the workout deletes it.

## Battery saver
**No app can switch the system's Low Power Mode**; `isLowPowerModeEnabled` can only be read. Spotter has its own saver: no live graph, fewer
screen updates and fewer messages (cardio still sends every reading). It is on exactly while a workout runs and either the setting or the system's Low Power Mode asks for it.
It is computed, never stored, so it cannot stay on by mistake.

## Widgets
`lib/features/widgets/data/widget_sync.dart` writes one JSON and two pictures (emblem, Spotter) to the app group, only when they changed.
Links use the `spotter://app/…` scheme and are opened by the app itself, over the tabs.

## Wear OS
`android/wear` is the same app for Android watches, in Kotlin with Compose. The phone's side in Dart, the commands and their rules are the
ones above; `core` has no UI and is the twin of the Swift `Core` (`./gradlew :wear:testDebugUnitTest`).

| | Apple Watch | Wear OS |
|---|---|---|
| Carrier | application context, messages, queued transfers | Wearable Data Layer: items `/spotter/live`, `/spotter/plan`, `/spotter/commands`; messages `/spotter/hello`, `/spotter/beat`, `/spotter/media` |
| Music page | the system's `NowPlayingView` | our own buttons, sent like the ones on a headset, to the phone or to the watch itself |
| Phone app closed | iOS wakes the app | `WearLinkService` starts Dart without a screen (`watchMain` in `lib/main.dart`). Opening the app stops it first: only one of the two may have the database |
| Recording | `HKWorkoutSession` | Health Services in a foreground service, a wake lock during cardio so every part is felt on its second; taken up again when the app was closed or crashed |
| Health record | saved by the Watch | Health Connect does not exist on watches: the watch sends every reading, the phone writes session with its type, sets, heart rate, calories and distance under fixed ids, so sending twice changes nothing |
| Watch face | complications | tile with Start, two complications |

- The phone needs "Save heart rate to Health Connect" allowed (Settings → Watch). Without it a plain workout is saved.
- Both apps must have the same application id and be **signed with the same key**, or Android does not let them talk.
- The version is the phone's; the code is 30,000,000 + build, so both fit in one Play listing.
- Battery Saver cannot be switched by an app here either, and there is no public Water Lock.

### Testing on emulators
Emulators can only be paired with a Google account. Debug builds can use a plain socket instead (`DebugWire`, only in `src/debug`):

    adb -s <watch> shell settings put global spotter_wire 1
    adb -s <phone> shell settings put global spotter_wire 1
    adb -s <watch> forward tcp:47601 tcp:47601
    adb -s <phone> shell cmd deviceidle whitelist +com.hassan.spotter     # else Android cuts the socket in the background
    adb -s <phone> shell settings put global cached_apps_freezer disabled
    adb -s <watch> shell am broadcast -a whs.USE_SYNTHETIC_PROVIDERS com.google.android.wearable.healthservices   # made-up pulse

Start the watch app first. The phone app closed: `am force-stop`, then `am start-service -n com.hassan.spotter/.WearLinkService`.

## Building
`tool/ios/add_targets.rb` adds the targets and files to the Xcode project (safe to run again; run it after adding a Swift file).
A simulator build needs a device: `flutter -d <simulator> build ios --simulator --debug`.

## Only a real Watch can show
Heart rate from the sensor, haptics, Always-On, Water Lock, real battery use, the watch-face complications in daily use, and signing.
On Wear OS also: the real link through Google Play services, the watch opening by itself when a workout starts on the phone, and the system's
Battery Saver (the emulator has none).
