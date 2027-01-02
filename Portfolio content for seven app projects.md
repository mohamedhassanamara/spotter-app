# Portfolio content for seven app projects

1 Jan 2027 · @Mohamed Hassen

Everything here was checked against the latest code in each public repository and against its live site. All seven repositories are public and all seven sites open. I didn’t run the apps or their tests, so test results, accuracy and backtest figures come from the repositories’ own test files and reports.

## Fix these before recruiters look

- **Forkcast still gives two nutrient counts.** The README and `docs/REPORT.md` say 26 vitamins and minerals. The code and the site say 24, and the code tracks 21 of them against daily targets.
- **Spotter still gives two theme counts.** One heading on the site says “Fifteen looks”, while the code and the rest of the site have 16. The README also says 18 database versions, and the code has 21.
- **Pocket Pixels still describes itself as 20 games in one place.** That line is in `pubspec.yaml`, and the code has 48. Its site is live now.
- **Holdfast and Keeplight have no medical backing.** Holdfast’s README says that no clinician has reviewed its content. Keeplight’s says that it is not a medical treatment and has not been tested in a clinical study. Nothing below suggests otherwise.
- **Apogee’s laptop connection is not encrypted.** The README and the site both say this openly. Expect the question in an interview.
- **Testing on real phones is thin.** The project notes for Pocket Pixels and Keeplight record no run on a physical phone, Spotter’s watch apps were tested only on simulators and emulators, Apogee’s Android version was checked on one emulator, and Sluice still has an open checklist for real phones.
- **None of the seven is in an app store yet.** All seven sites now say that the apps are coming to iPhone and Android. Nothing below claims users, downloads or ratings.
- **Only Forkcast has AI models that you worked on.** They are Meta’s open image encoder and, on Android, two open PaddleOCR models for Arabic labels. You converted them and built them into the app but did not train them. Forkcast and Sluice also read text with ready-made tools from Apple and Google, and the other five apps use rules and statistics. Say it that way in an interview.
- **Some commits name Claude as co-author.** There are 14 in Forkcast, 5 in Keeplight and 2 in Sluice. Be ready to explain how you worked with it.

## Spotter

### Resume bullets

- Built a local-first strength and cardio tracker for iOS and Android with Flutter, Riverpod and Drift (SQLite), with an offline library of 1,168 exercises and native companion apps in SwiftUI for Apple Watch and Kotlin Compose for Wear OS.
- Designed a deterministic coaching engine that explains every suggested weight, then replayed 634 suggestions from 124 logged sessions; the new version cut the average gap between suggested and lifted first-set weight from 25.7% to 16.7%.
- Built a Swift and Metal command-line tool that turns structured exercise descriptions into pictures, and used it to make 1,206 three-step animations that the app shows offline.
- Engineered phone and watch sync with ordered commands and duplicate detection over WatchConnectivity and the Wearable Data Layer, and shipped 21 database schema versions with stepwise migrations and a data export saved before upgrading.

*Best fit: bullets 1, 3 and 4 for mobile roles, 2 for data roles.*

### Portfolio content

**Title**

Spotter

**One-liner**

Strength and cardio tracker that explains every weight it suggests, on phone and wrist.

**Summary**

It is hard to trust a training app that suggests a weight without saying why. Spotter runs a rule-based coaching engine on the device, keeps its data in a local SQLite database, and syncs with native Apple Watch and Wear OS apps. In a replay of 634 suggestions from the developer’s own training log, the current engine cut the average first-set weight gap from 25.7% to 16.7%.

**Key architecture highlights**

- Pure Dart coaching engine with double progression, estimated one-rep max, a 1 to 10 cardio effort score from heart-rate zones, and a written reason for each suggestion
- Watch commands carry an id, a sequence number and a tap time, so late or repeated messages are applied once and in order
- Drift database with 21 schema versions, stepwise migrations and an automatic JSON export before upgrading

**Tech stack tags**

Flutter, Dart, Riverpod, Drift, SQLite, SwiftUI, WatchConnectivity, Kotlin, Compose for Wear OS, HealthKit, Health Connect

**Links**

- GitHub: https://github.com/mohamedhassanamara/spotter-app
- Live: https://mohamedhassanamara.github.io/spotter-app/

### Thumbnail concept

- **Subject:** a smartwatch with a mint progress ring, beside a row of rising weight bars
- **Layout:** title on the left third, artwork on the right two thirds, wide empty margins
- **Palette:** near-black navy #090B10, graphite #171B24, mint #7EF29A, white #F7F8F8
- **Typography:** a tight, semi-bold sans serif such as Inter
- **Text overlay:** Spotter

**Gemini prompt**

```text
Create a 16:9 dark-mode thumbnail for a software portfolio, in the restrained style of a modern developer-tool landing page. Background: near-black navy (#090B10) with a very soft mint glow behind the artwork on the right. On the right two thirds, show a sleek generic smartwatch with a rounded square face, seen slightly from the side, its screen showing one thick mint-green (#7EF29A) progress ring around a simple dumbbell icon. Behind it, seven vertical rounded bars in graphite grey rise from left to right like increasing training weights; only the last and tallest bar is mint green. Materials are matte with thin, faint light edges and soft studio lighting. On the left third, place the single word "Spotter" in large, tightly spaced, semi-bold white sans-serif letters, vertically centred, with generous empty space around it. No other text, no numbers, no logos, no brand names, no people. Crisp, minimal, high contrast, 16:9 aspect ratio.
```

### Where the facts come from

`pubspec.yaml`, `lib/features/coach/domain/suggestion_engine.dart`, `docs/engine/BACKTEST_AFTER.md`, `tool/exercise_media`, `lib/features/watch/data/watch_sync.dart`, `docs/WATCH.md`, `lib/core/db/database.dart` and the live site. The effort score is in lib/features/cardio/domain/effort\_score.dart. The README and the site give 1,168 exercises for the app. The library file holds 1,206 entries, 36 of them hidden. The earlier bullet about cleaning 1,324 raw entries is gone, because that code and its report are no longer in the repository. The replay covers one person’s history, so describe it as a backtest on your own log. The README says the watch apps have been tested only on simulators and emulators.

## Pocket Pixels

### Resume bullets

- Built 48 offline retro mini-games in one Flutter app for iOS and Android with Riverpod, Flame and CustomPainter, all behind one shared game contract and registry.
- Engineered seeded level generation that gives 32 games 200 levels each, with automated tests that check 250 levels per game for validity, uniqueness and repeatability.
- Modelled the odds of 8 virtual-chip casino games at a 90% to 97% return, and checked the exact maths against simulations of at least 100,000 rounds per game.
- Wrote a small sound synthesiser in Dart that generates every effect as 16-bit audio in memory, so the app ships with no audio files.

*Best fit: bullets 1 and 4 for mobile roles, 2 and 3 for roles that value simulation and testing. There is no AI or data engineering work here.*

### Portfolio content

**Title**

Pocket Pixels

**One-liner**

Forty-eight offline retro mini-games in one Flutter app, with no ads or accounts.

**Summary**

Pocket Pixels puts 48 short pixel-art games in one app that works without a connection, an account or ads. Every game plugs into the same contract, and seeded generators build repeatable levels that automated tests check for validity. The result is six categories of eight games, including 32 games with 200 levels each, eight adventures with 30 hand-made stages each, and a daily challenge.

**Key architecture highlights**

- One game contract and registry, so a new game needs its own folder and one line of code
- Seeded level generators, including a Crate Push generator that searches backwards from the solution and so knows the fewest moves
- Pixel art stored as text grids with a 16-colour palette, drawn on a 180 by 320 canvas at whole-pixel scale

**Tech stack tags**

Flutter, Dart, Riverpod, Flame, CustomPainter, go\_router, shared\_preferences

**Links**

- GitHub: https://github.com/mohamedhassanamara/pocket-pixels
- Live: https://mohamedhassanamara.github.io/pocket-pixels/

### Thumbnail concept

- **Subject:** a neat grid of small glowing pixel-art tiles, eight across and six down, one colour per row
- **Layout:** title on the left, the grid in a thin rounded frame on the right
- **Palette:** near-black #0B0B12, teal #4FB8B0, orange #F08A3C, lilac #A98BD8, green #6CC24A, yellow #F6D25A, red #E04A4A
- **Typography:** a clean sans serif, so the pixels stay in the artwork only
- **Text overlay:** Pocket Pixels

**Gemini prompt**

```text
Create a 16:9 dark-mode thumbnail for a software portfolio, in the restrained style of a modern developer-tool landing page. Background: near-black (#0B0B12) with a very faint warm glow on the right. On the right half, inside a thin, softly lit rounded frame, show a precise grid of small rounded square tiles, eight columns by six rows. Each tile holds a different simple, original, symmetrical pixel-art creature or object made of large square pixels. Each row uses one colour, from top to bottom: teal (#4FB8B0), orange (#F08A3C), lilac (#A98BD8), green (#6CC24A), yellow (#F6D25A) and red (#E04A4A), with a dark tint of the same colour behind each creature. All designs must be invented and must not resemble any known game character. On the left, place the words "Pocket Pixels" in large, tightly spaced, semi-bold white sans-serif letters, vertically centred, with generous empty space around them. No other text, no numbers, no logos, no people. Flat, sharp edges, perfectly aligned grid, high contrast, 16:9 aspect ratio.
```

### Where the facts come from

`lib/games/game_registry.dart`, `lib/core/difficulty.dart`, `test/depth/depth_check.dart` and the 32 tests that use it, `lib/games/crate_push/crate_push_generator.dart`, `lib/core/audio/synth.dart`, `lib/core/pixel/palette.dart`, the casino tests, the README and the live site. The project log says that nobody has played the new levels by hand and that the app hasn’t been checked on a physical phone or on Android.

## Forkcast

### Resume bullets

- Built a nutrition tracker for iPhone and Android with Flutter, Riverpod and Drift (SQLite) that keeps all data on the device, with full-text food search and native home screen widgets in WidgetKit and Kotlin.
- Developed a Python pipeline that merges two USDA datasets, SR Legacy and FNDDS, into a local database of 807 foods with 38 nutrient fields each, keeping unknown values as null instead of zero.
- Implemented an adaptive energy model that estimates daily calorie needs from a 21-day window of intake and smoothed weight trend, with confidence scoring, limits on daily and weekly change, and a minimum calorie floor.
- Added food recognition from photos that runs entirely on the phone: converted Meta’s PE-Core-S image encoder to an 8-bit, 25.6 MB LiteRT model and matched photos against 969 foods, with the right dish in the first five results for 89% of 276 Food-101 test photos.

*Best fit: bullet 1 for mobile roles, 2 and 3 for data roles, 4 for AI engineering roles. You converted, indexed and tested an existing model, so don’t say that you trained one.*

### Portfolio content

**Title**

Forkcast

**One-liner**

Private nutrition tracker whose calorie target adapts to your real weight trend.

**Summary**

Fixed calorie targets ignore how a person’s weight really responds. Forkcast compares logged food with a smoothed weight trend, updates its estimate of daily energy use, and keeps everything in a local SQLite database that syncs both ways with Apple Health or Health Connect. Meals can come from 807 USDA foods, a photo or a nutrition label read on the phone, a custom recipe, or an AI assistant’s reply that the user pastes and reviews.

**Key architecture highlights**

- Pure Dart engine for weight trend, energy use and calorie targets, with the same result for the same data every time
- Standard-library Python script that builds the food database from public USDA files, with units and sources recorded
- Photo search in a background isolate: the model turns each picture into 512 numbers and compares them with stored vectors, so the photo never leaves the phone

**Tech stack tags**

Flutter, Dart, Riverpod, Drift, SQLite FTS5, LiteRT, Apple Vision, ML Kit, PaddleOCR, HealthKit, Health Connect, WidgetKit, Swift, Kotlin, Python

**Links**

- GitHub: https://github.com/mohamedhassanamara/forkcast
- Live: https://mohamedhassanamara.github.io/forkcast/

### Thumbnail concept

- **Subject:** two rows of glass jars filled to different levels, above one smooth falling trend line
- **Layout:** title on the left, jars and line in a thin frame on the right
- **Palette:** warm black #0F0B09, burnt orange #F2763A, amber #F7B25C, coral #E9573F, leaf green #9CC46A
- **Typography:** a tight, semi-bold sans serif such as Inter
- **Text overlay:** Forkcast

**Gemini prompt**

```text
Create a 16:9 dark-mode thumbnail for a software portfolio, in the restrained style of a modern developer-tool landing page. Background: warm near-black (#0F0B09) with a very soft burnt-orange glow on the right. On the right half, show two tidy rows of five small glass jars with simple lids, each filled to a different level with a smooth, softly glowing liquid in burnt orange (#F2763A), amber (#F7B25C), coral (#E9573F) or leaf green (#9CC46A). Below the jars, draw one smooth burnt-orange line that slopes gently down from left to right through a scatter of small, faint grey dots, ending in a bright round point. Glass is dark and minimal with thin light edges and soft studio lighting. On the left, place the single word "Forkcast" in large, tightly spaced, semi-bold white sans-serif letters, vertically centred, with generous empty space around it. No other text, no numbers, no axis labels, no logos, no people. Clean, calm, high contrast, 16:9 aspect ratio.
```

### Where the facts come from

`tool/build_food_db.py`, `assets/db/foods.json`, `assets/db/SOURCES.md`, `tool/build_photo_index.py`, `assets/ml/SOURCES.md`, `lib/domain/label/label_parser.dart`, `lib/domain/nutrients/catalog.dart`, `lib/domain/engine/tdee.dart`, `lib/domain/engine/targets.dart`, `lib/data/services/health_sync_service.dart`, `ios/ForkcastWidgets`, `docs/REPORT.md` and the live site. The photo figures are the repository’s own check: the right dish came first for 68% of the 276 Food-101 photos and in the first five for 89%, and 82% and 98% for 178 photos of fruit and vegetables. The model can’t judge weight, so the user sets the portion. On Android, ML Kit reads Latin labels and two converted PaddleOCR models read Arabic ones. The repository’s own check of those two covers 79 values: 54 right, 17 not found and 8 wrong, all 8 marked for the user to check. The site calls it a personal project and says that it isn’t medical advice.

## Holdfast

### Resume bullets

- Built a fully offline guided training app for iOS and Android with Flutter, Riverpod and Drift, where every state change is a pure function that can be tested without the interface.
- Secured personal data with an encrypted SQLite database, a random 256-bit key held in the device’s secure storage, a biometric lock, and password-protected exports using Argon2id and AES-256-GCM.
- Designed a rule-based 12-week plan engine with a cap of three strength sessions a day and automatic stops for pain, then tested it by simulating 26 weeks for 6 user profiles.
- Wrote a custom 3D figure renderer with inverse kinematics on Flutter’s canvas that demonstrates all 17 exercises, then compiled the same drawing code for the project’s website.

*Best fit: all four for mobile roles, 2 for security-minded teams, 3 for testing and simulation. There is no AI or data engineering work here.*

### Portfolio content

**Title**

Holdfast

**One-liner**

Private, encrypted pelvic floor training app with an adaptive 12-week plan.

**Summary**

Pelvic floor training is personal, so Holdfast works without an account, a server or tracking. A rule-based engine adapts a 12-week plan to each session, and an encrypted SQLite database keeps the history on the phone. The working app covers 17 exercises for iOS and Android, and a 26-week simulation checks its safety rules.

**Key architecture highlights**

- One immutable app state, changed only by pure functions and then saved to the database
- SQLite encrypted with SQLite3MultipleCiphers, with the key in the iOS Keychain or Android secure storage
- Safety rules inside the engine itself: screening, a daily session cap and a stop when something hurts

**Tech stack tags**

Flutter, Dart, Riverpod, Drift, SQLite3MultipleCiphers, Argon2id, AES-256-GCM, CustomPainter

**Links**

- GitHub: https://github.com/mohamedhassanamara/holdfast
- Live: https://mohamedhassanamara.github.io/holdfast/

### Thumbnail concept

- **Subject:** a calm breathing ring under water, framed by golden kelp
- **Layout:** title on the left, the underwater scene in a rounded frame on the right
- **Palette:** green-black #07100F, deep teal #12564F, aqua #4FD1B5, kelp gold #D49A38
- **Typography:** a tight, semi-bold sans serif such as Inter
- **Text overlay:** Holdfast

**Gemini prompt**

```text
Create a 16:9 dark-mode thumbnail for a software portfolio, in the restrained style of a modern developer-tool landing page. Background: green-tinted near-black (#07100F). On the right half, inside a large rounded frame with a thin light edge, show a calm underwater scene: deep teal water (#12564F) that darkens towards the bottom, a few very soft light rays from above, and tall strands of golden kelp (#D49A38) with simple leaf shapes rising on both sides. In the middle floats a large, clean progress ring in glowing aqua (#4FD1B5), about two thirds complete, with a soft solid aqua circle at its centre, like a breathing guide. Add a few tiny outlined bubbles. Stylised, flat and geometric with gentle depth, not photorealistic. On the left, place the single word "Holdfast" in large, tightly spaced, semi-bold white sans-serif letters, vertically centred, with generous empty space around it. No other text, no numbers, no logos, no people, no bodies, no medical symbols. Quiet, private mood, high contrast, 16:9 aspect ratio.
```

### Where the facts come from

`lib/core/db/open.dart`, `lib/core/services/backup_file.dart`, `lib/features/plan/domain/plan_engine.dart`, `test/simulation/simulation_test.dart`, `lib/features/demo/presentation/`, `assets/content/exercises.json`, `tool/website/build.sh`, the README and the live site. The app also has an optional track for quitting porn, which has grown to 54 lessons. The repository and site show it, but the copy above and the card leave it out, so add it only if you want to talk about it.

## Apogee

### Resume bullets

- Built a planner for iPhone and Android with Flutter, Riverpod and Drift that runs its own HTTP and WebSocket server, so any laptop on the same network can open a full desktop workspace with no cloud and no account.
- Developed the desktop dashboard in React 19 and TypeScript, with seven workspaces, optimistic updates and an offline queue, and gave every command a unique id so that a retry never applies the same change twice.
- Protected the local connection with six-digit pairing approved on the phone, hashed session tokens, host and origin checks, a strict content security policy and rate limits.
- Defined 38 data types in one schema that generates the Dart classes, database tables and TypeScript types, and integrated widgets, alarms and screen time on both systems through native Swift and Kotlin.

*Best fit: all four for mobile and full-stack roles, 4 for data modelling. The app has no AI model. It can read a plan that a person pastes from an assistant.*

### Portfolio content

**Title**

Apogee

**One-liner**

Life planner on your phone that serves its own desktop workspace to your laptop.

**Summary**

Planning a week on a phone screen is cramped, and most desktop tools need a cloud account. Apogee keeps tasks, habits, sleep, focus, goals and 12-week seasons on an iPhone or Android phone, and the phone itself serves a React workspace to any laptop on the same network. The working app pairs with a six-digit code, sends changes live, and queues edits when the phone is away.

**Key architecture highlights**

- On-device `shelf` server with a documented REST API and live updates over WebSocket
- One schema file generates the Dart entities, Drift tables and TypeScript types
- Every change is a command that can be undone where it makes sense, and safely repeated after a lost connection

**Tech stack tags**

Flutter, Dart, Riverpod, Drift, shelf, WebSocket, React, TypeScript, TanStack Query, SwiftUI, Kotlin, Playwright

**Links**

- GitHub: https://github.com/mohamedhassanamara/apogee
- Live: https://mohamedhassanamara.github.io/apogee/

### Thumbnail concept

- **Subject:** a phone sending a dotted signal to a laptop with a week plan, under a small space station
- **Layout:** title on the left, the scene above a planet’s curve on the right
- **Palette:** space navy #090C15, slate blue #2C3B5F, sky blue #7CC4FF, orange #FF9A4D
- **Typography:** a tight, semi-bold sans serif such as Inter
- **Text overlay:** Apogee

**Gemini prompt**

```text
Create a 16:9 dark-mode thumbnail for a software portfolio, in the restrained style of a modern developer-tool landing page. Background: very dark space navy (#090C15) with a faint sky-blue glow on the right. On the right half, show a generic smartphone standing next to an open generic laptop on the gentle blue curve of a planet's horizon. A fine dotted sky-blue (#7CC4FF) arc connects the phone to the laptop. The laptop screen shows an abstract week planner: five columns of small rounded blocks in sky blue, orange (#FF9A4D), soft violet and mint, with no text. The phone screen shows one orange progress ring and four short plain lines. Above them floats a small, friendly, original space station made of seven rounded modules with two slim solar panels, among a few tiny stars. Stylised, geometric and clean, with thin light edges and soft lighting. On the left, place the single word "Apogee" in large, tightly spaced, semi-bold white sans-serif letters, vertically centred, with generous empty space around it. No other text, no numbers, no logos, no brand names, no people. Minimal, high contrast, 16:9 aspect ratio.
```

### Where the facts come from

`docs/API.md`, `lib/server/mission_server.dart`, `lib/server/security.dart`, `web_dashboard/package.json`, `web_dashboard/src/api/store.ts`, `schema/schema.json`, `tool/gen_schema.dart`, `ios/ApogeeWidgets`, `ios/Runner/Native`, the README and the live site. The Screen Time features need the full version of the app, which requires a paid Apple developer account. Real alarms need iOS 26. The Android version has four home screen widgets, a wake alarm, and screen time measured from the phone’s own usage data. Closing apps and the Apple Health import work only on the iPhone.

## Keeplight

### Resume bullets

- Built an offline quit-smoking app for iPhone and Android with Flutter, Provider and SQLite, plus Swift widgets, an App Intent for Siri and the Action button, and a Kotlin quick settings tile that open help in one tap.
- Designed a craving forecast in plain Dart that waits for 10 logged cravings over at least 7 days, then finds risky two-hour windows with rules a user can check by counting.
- Modelled progress so that one slip never erases it: smoke-free days can’t go down, while a separate score gives cigarettes smoked close together more weight and lets that extra fade over 28 days.
- Created a three-minute guided session with 15 activities, timing breathing, light, vibration and recorded voice from one clock, and drew the whole coast scene in code with CustomPainter.

*Best fit: bullets 1 and 4 for mobile roles, 2 and 3 for roles that value clear rules and testing. The app has no AI model. Its guide voice was generated beforehand with the open Kokoro-82M model, which is not in the app.*

### Portfolio content

**Title**

Keeplight

**One-liner**

Offline quit-smoking app that guides each craving through three calm minutes.

**Summary**

One cigarette can feel like losing all progress, so Keeplight never takes a smoke-free day away. It opens a three-minute guide from a widget, Siri or a quick settings tile, learns from the user’s own log when cravings tend to come, and keeps everything in a local SQLite database. The Flutter app for iPhone and Android works without an account, a server or network calls.

**Key architecture highlights**

- Every rule for days, money, forecasts, reminders and the game is plain Dart in one folder, so it can be tested without the interface
- Three database versions with stepwise migrations, and a restore that checks the backup first and changes nothing if the file is damaged
- A reminder planner that schedules at most 50 notifications, below the iOS limit of 64, and respects quiet hours

**Tech stack tags**

Flutter, Dart, Provider, go\_router, SQLite, CustomPainter, SwiftUI, WidgetKit, App Intents, Kotlin

**Links**

- GitHub: https://github.com/mohamedhassanamara/keeplight
- Live: https://mohamedhassanamara.github.io/keeplight/

### Thumbnail concept

- **Subject:** a small lighthouse with a warm beam crossing a night sea, with lanterns along the shore
- **Layout:** title on the left, the coast in a rounded frame on the right
- **Palette:** night navy #0B1523, deep blue #16304A, lamp amber #FFC55C, sea teal #3E8E93
- **Typography:** a soft, semi-bold sans serif such as Readex Pro, which the app uses
- **Text overlay:** Keeplight

**Gemini prompt**

```text
Create a 16:9 dark-mode thumbnail for a software portfolio, in the restrained style of a modern developer-tool landing page. Background: night navy (#0B1523) with a very soft amber glow on the right. On the right half, inside a large rounded frame with a thin light edge, show a calm coast at night: a simple white lighthouse on a dark rocky point, its lamp glowing warm amber (#FFC55C) and sending one wide, soft beam across a deep blue sea (#16304A). Dark storm clouds are drifting away at the far edge, and a pale moon is showing. Along the curved shore stands a row of small glowing amber lanterns, reflected in gentle teal (#3E8E93) waves. Stylised, flat and geometric with gentle depth, not photorealistic. On the left, place the single word "Keeplight" in large, tightly spaced, semi-bold white sans-serif letters, vertically centred, with generous empty space around it. No other text, no numbers, no logos, no people, no cigarettes, no smoke, no medical symbols. Quiet, hopeful mood, high contrast, 16:9 aspect ratio.
```

### Where the facts come from

`lib/domain/standing.dart`, `lib/domain/share.dart`, `lib/domain/forecast.dart`, `lib/domain/reminder_plan.dart`, `lib/domain/sos.dart`, `lib/domain/types.dart`, `lib/db/database.dart`, `lib/services/backup.dart`, `lib/features/coast/coast.dart`, `ios/KeeplightWidgets`, `ios/Shared/OpenSOS.swift`, the Android file `Sos.kt`, `docs/next/REPORT.md`, `docs/next/HEALTH_SOURCES.md`, the README and the live site. The app’s health statements cite NHS and WHO pages. The report says that Siri, the Action button and vibration have not been tried on a real phone yet, so check them before you demo them.

## Sluice

### Resume bullets

- Built a budgeting app for iPhone and Android with Flutter, Riverpod and Drift that divides each salary by the user’s own rules and shows how much is safe to spend today, with native widgets in WidgetKit and Kotlin.
- Engineered a double-entry ledger in pure Dart that stores money as whole units with no rounding loss in 20 currencies, with property tests over 4,000 random salary plans and 40 random histories of edits and undos.
- Wrote a rule-based parser for bank messages in English, French and Arabic that separates payments from balances and fees, ignores declined payments and one-time codes, and marks unclear amounts for review.
- Secured financial data with an encrypted SQLite database, a key protected by the iOS Keychain or the Android Keystore, and password-protected backups using Argon2id and AES-256-GCM, with no server and no network calls.

*Best fit: bullets 1 and 4 for mobile roles, 2 and 3 for data roles, because they show data integrity and parsing of messy text. The app has no AI model of its own. Apple Vision and, on Android, Google’s ML Kit read the text on receipts.*

### Portfolio content

**Title**

Sluice

**One-liner**

Private budget app that tells you what you can spend today.

**Summary**

A bank balance doesn’t show how much of it is already promised to rent and bills. Sluice divides each salary by the user’s own rules, turns what is left into one daily amount until payday, and can record purchases from Apple Wallet or Google Wallet, bank messages and receipts. Everything stays on the phone in an encrypted ledger, and the app is in testing now.

**Key architecture highlights**

- Every action is a pure function that turns the current ledger into a set of changes, so undo is simply the opposite set
- Payments caught by App Intents on iPhone or a notification listener on Android wait in a shared queue, and only the app opens the database, checks for duplicates and asks the user to confirm
- The whole ledger is held in memory, with a test that loads 10,000 entries and must open in under a second

**Tech stack tags**

Flutter, Dart, Riverpod, Drift, SQLite3MultipleCiphers, Swift, App Intents, WidgetKit, Kotlin, Apple Vision, ML Kit, Argon2id, AES-256-GCM

**Links**

- GitHub: https://github.com/mohamedhassanamara/sluice
- Live: https://mohamedhassanamara.github.io/sluice/

### Thumbnail concept

- **Subject:** a small sluice gate letting bright water flow into three basins at different levels
- **Layout:** title on the left, the channel and basins in a thin frame on the right
- **Palette:** deep green-black #06110F, water teal #0B7A76, light water #5FD0C5, gold #F5B52E
- **Typography:** a confident, semi-bold grotesque such as Bricolage Grotesque, which the site uses
- **Text overlay:** Sluice

**Gemini prompt**

```text
Create a 16:9 dark-mode thumbnail for a software portfolio, in the restrained style of a modern developer-tool landing page. Background: deep green-black (#06110F) with a very soft teal glow on the right. On the right half, show a clean, geometric side view of a small water channel: bright teal water (#0B7A76, with lighter #5FD0C5 highlights) flows from the top, passes under a simple gold (#F5B52E) sluice gate that is half open, and splits into three rounded glass basins standing side by side. Each basin is filled to a different level. One small gold coin shape floats in the last basin. Stylised and flat with gentle depth, thin light edges and soft lighting, not photorealistic. On the left, place the single word "Sluice" in large, tightly spaced, semi-bold white sans-serif letters, vertically centred, with generous empty space around it. No other text, no numbers, no currency symbols, no logos, no people. Calm, precise, high contrast, 16:9 aspect ratio.
```

### Where the facts come from

`lib/domain/money.dart`, `lib/domain/book.dart`, `lib/data/database.dart`, `lib/data/backup.dart`, `test/ledger_test.dart`, `test/money_core_test.dart`, `test/bank_parser_test.dart`, `test/database_test.dart`, `test/scenarios_test.dart`, `ios/Runner/SluiceIntents.swift`, `ios/SluiceWidgets`, `docs/DECISIONS.md`, the README and the live site. The app is in English only, although it reads bank messages in three languages. Automatic capture depends on automations that the user sets up in Apple’s Shortcuts app, or on access to payment notifications on Android. Backups leave out receipt photos, and Android doesn’t read receipts in Arabic.
