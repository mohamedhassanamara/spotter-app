# Apple Watch and widgets

The iPhone owns the workout. The Watch shows it, changes it and records it; it never keeps a second version of its own.

## The link
| Direction | What | How |
|---|---|---|
| iPhone → Watch | `live`: the running workout, rest, what was applied (`acked`), the last result; `plan`: the routines as they would start now | zlib-packed JSON in the application context (the newest replaces the older), and as a message when the Watch app is open |
| Watch → iPhone | one command per tap: `start`, `log`, `unlog`, `edit`, `addSet`, `rest`, `skipRest`, `finish`, `discard`, `recording`, `record`, `setting` | a message when reachable, otherwise a queued transfer. All unconfirmed commands are sent again until the iPhone confirms them |
| Watch → iPhone | the heart rate of the moment | messages only; lost ones do not matter |

- A command is applied once (its id is remembered) and in order (`seq`), with the time of the tap: a set logged while the iPhone was away
  gets its real time.
- Sets of a workout started on the Watch are named `r{routine exercise}:{w|s|d|m|h}{n}` until the iPhone has given them ids.
- The plan is the result of the real "Start" in a database transaction that is rolled back, so both show the same weights.
- A workout with logged sets is never replaced by one started on the other device: the newer one waits.

Code: `lib/features/watch`, `ios/Runner/WatchBridge.swift`, `ios/SpotterWatchApp` (`Core` has no UI and is tested by `swift test` there).

## Apple Health: exactly one workout
The Watch records with `HKWorkoutSession`, so the workout has heart rate, energy and the rings, like the built-in app's. When it recorded, it
saves and the iPhone does not. When it reports that it could not save, or is silent for 12 hours, the iPhone saves a plain one.
After a crash the Watch takes its session up again and deletes partial copies.
Average, highest, energy, zones and a small graph are kept in the setting `heart:<session id>`; deleting the workout deletes it.

## Battery saver
**No app can switch the system's Low Power Mode**; `isLowPowerModeEnabled` can only be read. Spotter has its own saver: no live graph, fewer
screen updates and fewer messages. It is on exactly while a workout runs and either the setting or the system's Low Power Mode asks for it.
It is computed, never stored, so it cannot stay on by mistake.

## Widgets
`lib/features/widgets/data/widget_sync.dart` writes one JSON and two pictures (emblem, Spotter) to the app group, only when they changed.
Links use the `spotter://app/…` scheme and are opened by the app itself, over the tabs.

## Building
`tool/ios/add_targets.rb` adds the targets and files to the Xcode project (safe to run again; run it after adding a Swift file).
A simulator build needs a device: `flutter -d <simulator> build ios --simulator --debug`.

## Only a real Watch can show
Heart rate from the sensor, haptics, Always-On, Water Lock, real battery use, the watch-face complications in daily use, and signing.
