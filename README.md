<div align="center">

<img src="website/public/icon.png" width="96" alt="Spotter icon">

# Spotter

**A strength-training app that tells you what to lift, calls out your ego, and turns honest reps into ranks.**

iPhone · Android · Apple Watch · Wear OS

[Website](https://mohamedhassanamara.github.io/spotter-app/) · [Highlights](#engineering-highlights) · [Architecture](#architecture) · [Testing](#testing) · [Run it](#run-it)

![Flutter](https://img.shields.io/badge/Flutter-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-0175C2?logo=dart&logoColor=white)
![Swift](https://img.shields.io/badge/Swift-F05138?logo=swift&logoColor=white)
![Kotlin](https://img.shields.io/badge/Kotlin-7F52FF?logo=kotlin&logoColor=white)
![SQLite](https://img.shields.io/badge/SQLite-003B57?logo=sqlite&logoColor=white)

<img src="website/public/shots/home-aurora.webp" width="24%" alt="Home: rank, readiness and the next workout">
<img src="website/public/shots/logger.webp" width="24%" alt="Workout logger with a suggestion for every set">
<img src="website/public/shots/ranks.webp" width="24%" alt="Rank ladder from Iron to Immortal">
<img src="website/public/shots/engine.webp" width="24%" alt="Engine: the cardio rank from VO2 max">

</div>

## What it is

Most gym apps are notebooks. Spotter is a training partner: before every set it suggests a weight and reps from your history, your recovery
and the plates your gym really has, and it explains why. Lift too heavy to show off and the **Ego Meter** notices. Train honestly and you
climb nine ranks, scored against your bodyweight.

Everything runs on the device. There is no account, no backend and no tracking.

| | |
|---|---|
| **Coach** | A target for every working set, with the reasoning shown step by step |
| **Ranks** | 20 muscles, 6 regions, nine tiers from Iron to Immortal, each with its own emblem |
| **Ego Meter** | Spots ego lifting, costs XP, and is worked off with clean sessions |
| **Cardio plans** | A plan for a 3K to a marathon or for health, built from your answers and your days; run on the watch by heart rate, followed live on the phone, adjusted every week, with a report of what went well, what did not and what comes |
| **Engine** | A cardio rank from VO2 max, with heart-rate zones, drift and recovery per session |
| **Readiness** | HRV, resting heart rate and sleep from Apple Health or Health Connect |
| **Watches** | The whole workout on the wrist, in sync both ways, also with the phone out of reach; music controls one swipe away |
| **Reward loop** | XP, streaks, achievements, seasons, and a store paid for with training, never money |
| **Library** | 1,168 exercises with animations, muscle maps and search that knows gym nicknames |

<div align="center">
<img src="website/public/engine/spark.webp" width="12%" alt="Spark">
<img src="website/public/engine/ember.webp" width="12%" alt="Ember">
<img src="website/public/engine/flame.webp" width="12%" alt="Flame">
<img src="website/public/engine/blaze.webp" width="12%" alt="Blaze">
<img src="website/public/engine/inferno.webp" width="12%" alt="Inferno">
<img src="website/public/engine/nova.webp" width="12%" alt="Nova">
<img src="website/public/engine/supernova.webp" width="12%" alt="Supernova">

<sub>The seven Engine forms. They are drawn live by a fragment shader; these pictures come from the app's own painter.</sub>
</div>

## Engineering highlights

**An explainable coach, not a black box.** The [suggestion engine](docs/WEIGHT_REP_RECOMMENDATION.md) is pure, deterministic Dart. It only
suggests weights that exist in your gym, never lowers a weight without saying why, and was tuned with a
[backtest](docs/engine) that replays real training history against each version.

**One workout, two devices, no duplicates.** Phone and watch both work alone and agree later. Every tap on the watch is a command with an id,
an order and the time it happened; the phone applies each one once. The Swift and Kotlin watch apps speak the same protocol.
[How the link works](docs/WATCH.md)

**Four native surfaces around one Flutter core.** SwiftUI for Apple Watch, Compose for Wear OS, WidgetKit for the home and lock screen, and a
Live Activity for the rest timer, plus bridges to HealthKit and Health Connect.

**Art made of code.** Rank emblems, achievement badges, the mascot and its outfits are drawn by painters; the Engine, the streak flame and
shockwaves are GLSL shaders. The website's artwork is rendered from the same code, so the two never drift apart.

**User data comes first.** 18 database versions, each with a migration, and a JSON export so people can take their history with them.

## Architecture

```mermaid
flowchart LR
  subgraph Phone["Phone app · Flutter"]
    UI["Presentation<br/>screens, painters, shaders"] --> P["Riverpod providers"]
    P --> Data["Data<br/>repositories, sync"]
    P --> Domain["Domain<br/>coach, ranks, readiness, XP"]
    Data --> Domain
    Data --> DB[("SQLite · drift")]
  end
  Data <--> Health["HealthKit<br/>Health Connect"]
  Data <-->|commands and state| Watch["Apple Watch · SwiftUI<br/>Wear OS · Compose"]
  Data --> W["Widgets<br/>Live Activity"]
```

Each feature in `lib/features` has `domain`, `data` and `presentation` folders. The rules live in `domain`, apart from UI and database code, so they
can be tested with plain numbers. The database is the single source of truth, and screens listen to it.

| Layer | Built with |
|---|---|
| App | Flutter, Dart, Riverpod 3, go_router, drift (SQLite) |
| iOS | Swift, SwiftUI, HealthKit, WatchConnectivity, WidgetKit, ActivityKit |
| Android | Kotlin, Compose for Wear OS, Health Connect, Health Services, Wearable Data Layer |
| Graphics | CustomPainter, GLSL fragment shaders |
| Website | Next.js, TypeScript, GSAP, published with GitHub Actions |

About 69,000 lines of hand-written Dart, plus the native apps.

```
lib/core          theme, database, health, shared UI
lib/features      coach, workout, ranks, cardio, readiness, watch, store, …
ios/              Runner, SpotterWatchApp, widgets, Live Activity
android/          app, wear (Wear OS)
test/             unit, widget and picture tests
integration_test/ flows with real taps on a simulator
website/          landing page
tool/             data builders, backtest, demo app, website art
```

## Testing

| What | How many |
|---|---|
| Unit and widget tests | 1,262 |
| Picture (golden) tests | 19 |
| Simulator flows with real taps | 71 files |
| Watch cores | 21 in Swift, 24 in Kotlin |

They cover the coach's numbers, database migrations, the watch protocol (messages repeated or late, phone out of reach) and whole
workouts tapped through on a simulator.

## Status

Version 1.1.0, before its first public release. The watch apps have been tested on simulators and emulators; checks on real watches
come next.

## Run it

You need Flutter (stable, Dart 3.12 or later), and Xcode for iPhone or Android Studio for Android.

```sh
git clone https://github.com/mohamedhassanamara/spotter-app.git
cd spotter-app
flutter pub get
flutter run -t tool/demo/main_demo.dart   # with ten weeks of made-up training in it
```

Use a simulator for the demo: it shares its app id with the real app. `flutter run` starts the real app, empty. Signing, tests, the debug menu
and the data files are explained in [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md).

## Read more

- [Decisions](docs/DECISIONS.md): what was chosen, and why
- [The coach's algorithm](docs/WEIGHT_REP_RECOMMENDATION.md)
- [Watch apps and widgets](docs/WATCH.md)
- [Design system](docs/DESIGN.md)
- [Development guide](docs/DEVELOPMENT.md)

## Credits

- Exercise pictures: drawn for Spotter with [its own tool](tool/exercise_media/README.md).
- Parts of the exercise data: [hasaneyldrm/exercises-dataset](https://github.com/hasaneyldrm/exercises-dataset), MIT License © 2026 Hasan Emir Yıldırım.
- Body figure paths: [react-native-body-highlighter](https://github.com/HichamELBSI/react-native-body-highlighter) by ELABBASSI Hicham, MIT License.
- Fonts: [Oxanium](https://fonts.google.com/specimen/Oxanium) and [Barlow](https://fonts.google.com/specimen/Barlow), SIL Open Font License.
- All third-party assets: [LICENSES.md](LICENSES.md)
