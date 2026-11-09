# Watch wire schema (v2)

Phone: `lib/features/watch/domain/watch_schema.dart`, `watch_mirror.dart`, `data/watch_snapshot_builder.dart`. Watch: `ios/SpotterWatch/Core/Models.swift`, `Wire.swift`.
Schema 2 adds the cardio week (snapshot), cardio results, skips and the cardio live state. Strength payloads are unchanged. Every payload has `schema` (int). A reader accepts its own version and older ones, ignores unknown keys, and refuses a newer `schema`
(the Watch keeps its old snapshot and shows "Update Spotter on the Watch"; the phone drops the payload). Text only, no images.

## Channels
| What | Direction | Mechanism |
|---|---|---|
| Snapshot (latest wins) | phone → Watch | `updateApplicationContext({snapshot: Data(JSON), seq, schema})`; over 100 KB: `transferFile` (metadata `kind: snapshot, seq`) plus a context `{fileSeq}` |
| Finished / discarded workout | Watch → phone | `transferUserInfo({id, json})` (queued by the system), plus `sendMessage` when reachable; kept in the Watch outbox and re-sent at activation / reachability for 3 days. The phone keeps unprocessed items in UserDefaults until Dart merged and acknowledged them |
| Live state | Watch → phone | `HKWorkoutSession.sendToRemoteWorkoutSession(data:)` over the mirrored session; `sendMessage({live})` when there is no mirror |
| Mirror start | Watch → phone | `startMirroringToCompanionDevice()`; the phone's `workoutSessionMirroringStartHandler` attaches. Phone-started workouts are never mirrored and never launch the Watch (`startWatchApp` is not used) |

## Snapshot
```json
{ "schema": 1, "seq": 12, "generatedAt": 1731139200000,
  "settings": {"units": "kg", "haptics": true},
  "strength": {
    "nextRoutineId": 3,
    "routines": [{ "id": 3, "name": "Push A", "order": 0, "day": "optional program day",
      "exercises": [{
        "id": 11,                       // routine_exercise id
        "exerciseId": "Barbell_Bench_Press_-_Medium_Grip", "name": "Bench press",
        "loadType": "barbell|plateBothSides|plateOneSide|stack|dumbbell|kettlebell|bodyweight|assisted|other",
        "grid": {"values": [20, 22.5, ...], "max": 140},   // weights that exist in my gym; Crown steps along them
        "repMin": 6, "repMax": 10, "rest": 120, "rir": 2,
        "superset": 7,                  // optional group id: members alternate
        "headline": "62.5 kg x 8", "rampUp": false,
        "warmups": [{"w": 40, "r": 8}],
        "sets": [{"w": 62.5, "r": 8, "min": 6, "max": 10, "rir": 2}],  // the phone's own plan for the working sets
        "prev": [{"w": 60, "r": 8, "rpe": 8.5}]                         // last session's working sets
      }] }] },
  "cardio": { ... } }                   // schema 2, below; null without a plan
```
`seq` rises by one per push. The Watch ignores a snapshot with a lower `seq` and an older `generatedAt`.
`nextRoutineId` is the phone's "next up" pointer; after a workout the Watch advances its own pointer until a snapshot generated after that workout arrives.

## Strength result (Watch → phone)
```json
{ "schema": 1, "kind": "strength", "uuid": "…", "routineId": 3, "routineName": "Push A",
  "startedAt": ms, "endedAt": ms, "hkWorkoutUuid": "…", "avgHr": 118, "maxHr": 150, "activeKcal": 220,
  "exercises": [{ "routineExerciseId": 11, "exerciseId": "…", "name": "Bench press", "superset": 7,
    "sw": 62.5, "sr": 8, "repMin": 6, "repMax": 10, "rest": 120, "rir": 2,
    "sets": [{ "warmup": false, "w": 62.5, "r": 8, "effort": 2, "drop": false, "at": ms }] }] }
```
`effort` = reps in reserve (0 = failure, 1, 2, 3 = "3 or more", absent = none); the phone stores RPE `10 - effort`.
`uuid` is the idempotency key (stored as `sessions.external_id = "watch:<uuid>"`, `source = "watch"`). A discard is
`{schema, kind: "strength", uuid, discarded: true}`. The phone creates the record, runs XP / PRs / ranks / streak / achievements with **no Health source**
(the Watch already saved the one Traditional Strength Training workout) and keeps `hkWorkoutUuid` in the app setting `watch_link:<uuid>`.

## Live state (Watch → phone, complete every time)
```json
{ "schema": 1, "kind": "strength", "uuid": "…", "seq": 9, "phase": "running|paused|ended|saved|discarded", "title": "Push A",
  "startedAt": ms, "elapsed": 842, "hr": 131,
  "exercise": {"index": 1, "count": 5, "name": "Row", "set": 2, "of": 3},
  "rest": {"endsAt": ms, "total": 120},
  "sets": [{"ex": 0, "warmup": false, "w": 62.5, "r": 8, "effort": 2}] }
```
A lower `seq` of the same `uuid` is ignored. After a disconnect the Watch resends the complete state, so the phone never has a gap.

## Cardio (schema 2)
Snapshot `cardio` (`lib/features/watch/domain/watch_cardio.dart`, `ios/SpotterWatch/Core/CardioModels.swift`): the current Monday-to-Sunday week.
```json
{ "plan": {"title":"5K plan","goal":"Goal: 5K","week":3,"weeks":12,"phase":"Base","done":7,"planned":24,"minutes":210,"weekDone":1,"weekPlanned":3},
  "today": "2026-11-11", "todayKey": "w3-d2", "maxHr": 190, "restingHr": 60,
  "zones": {"run": [{"n":1,"low":100,"high":115}, ...], "bike": [...]},
  "machines": ["treadmill","bike"],
  "readiness": {"band":"yellow","score":58,"at": ms},
  "days": [ {"date":"2026-11-09","weekday":1,
             "status":"planned|done|missed|skipped|moved|rest", "movedTo":"2026-11-12",
             "session": {"key":"w3-d0","title":"Run / walk","type":"runWalk","minutes":34,"hard":false,"modality":"outdoorRun","why":"...",
               "recommended": {"variant":"optimized","why":"Readiness 58 and legs recovering → ..."},
               "variants": [{"id":"planned|optimized|push","label":"...","minutes":34,"loadPct":0,"why":"...","warning":"...","capped":false,"bias":0.5,"recommended":true,
                             "modality":"outdoorRun","type":"runWalk",
                             "blocks":[{"reps":8,"steps":[{"k":"work","s":60,"z":2,"l":"run"},{"k":"recovery","s":120,"z":1,"l":"walk"}]}]}]}} ] }
```
All seven days are always present (`rest` has no session). A `missed` session keeps its variants: it can be started on the Watch ("Still to do"). `bias` > 0 means "aim at the upper part of the zone" on steady and work steps. Zones per machine: the bike's sit lower.

Cardio result (Watch → phone): `{schema, kind:"cardio", uuid, key, modality, variant, startedAt, endedAt, elapsed, skippedSteps, hkWorkoutUuid, rating:"easy|justRight|hard|couldntFinish", hr:[[ms,bpm]…] (one per 5 s), levels:[[sec,level]…]}`.
The phone creates a finished session (source Watch) for the planned session `key` (done on whatever day it was done), computes time in zone, drift and recovery from `hr`, stores the variant, the rating and the Health UUID, and runs the usual XP / adaptation / results flow. Idempotent on `uuid`.
Skip (Watch → phone): `{schema, kind:"cardioSkip", key}`. Discard: `{schema, kind:"cardio", uuid, discarded:true}`.
Cardio live state adds `"cardio": {"name","kind","left","in","total","zone","low","high","next","index","count"}` and `"total"`; `elapsed` is active seconds.
