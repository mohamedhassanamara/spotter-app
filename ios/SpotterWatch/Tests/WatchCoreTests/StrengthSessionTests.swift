import XCTest
@testable import WatchCore

private let t0 = Date(timeIntervalSince1970: 1_731_139_200)
private func at(_ s: Double) -> Date { t0.addingTimeInterval(s) }

private func exercise(_ id: Int, _ name: String, superset: Int? = nil, warmups: [SetSpec] = [], sets: Int = 3, rest: Int = 90, grid: [Double] = [20, 22.5, 25, 27.5, 30, 32.5, 35, 40]) -> ExerciseSpec {
  ExerciseSpec(id: id, exerciseId: "ex\(id)", name: name, loadType: "barbell", grid: GridSpec(values: grid), repMin: 6, repMax: 10, rest: rest, rir: 2, superset: superset,
               warmups: warmups, sets: (0..<sets).map { _ in SetSpec(w: 30, r: 8, min: 6, max: 10, rir: 2) },
               prev: [PrevSet(w: 27.5, r: 8, rpe: 8), PrevSet(w: 27.5, r: 7)])
}

private func routine(_ ex: [ExerciseSpec]) -> RoutineSpec { RoutineSpec(id: 3, name: "Push A", exercises: ex) }

final class StrengthSessionTests: XCTestCase {
  func testStartsOnTheFirstSetPrefilledFromThePrescription() {
    let s = StrengthSession(routine: routine([exercise(1, "Bench")]), now: t0)
    XCTAssertEqual(s.cursor, SetPosition(ex: 0, set: 0))
    XCTAssertEqual(s.draftWeight, 30)
    XCTAssertEqual(s.draftReps, 8)
    XCTAssertEqual(s.draftEffort, 2)
    XCTAssertEqual(s.setNumber, 1)
    XCTAssertEqual(s.setsTotal, 3)
    XCTAssertEqual(s.prevForCurrent?.w, 27.5)
  }

  func testCrownMovesTheFocusedFieldAndWeightFollowsTheGymsWeights() {
    var s = StrengthSession(routine: routine([exercise(1, "Bench")]), now: t0)
    s.adjust(by: 1)
    XCTAssertEqual(s.draftWeight, 32.5)
    s.adjust(by: -3)
    XCTAssertEqual(s.draftWeight, 25)
    s.adjust(by: 99)
    XCTAssertEqual(s.draftWeight, 40, "clamped to the heaviest weight that exists")
    s.toggleFocus()
    s.adjust(by: 2)
    XCTAssertEqual(s.draftReps, 10)
    s.adjust(by: -50)
    XCTAssertEqual(s.draftReps, 0)
  }

  func testEffortChipCyclesFThenOneTwoThreePlus() {
    var s = StrengthSession(routine: routine([exercise(1, "Bench")]), now: t0)
    XCTAssertEqual(s.draftEffort, 2)
    s.cycleEffort(); XCTAssertEqual(s.draftEffort, 3)
    s.cycleEffort(); XCTAssertEqual(s.draftEffort, 0)
    s.cycleEffort(); XCTAssertEqual(s.draftEffort, 1)
  }

  func testCompletingASetLogsItStartsTheRestAndMovesOn() {
    var s = StrengthSession(routine: routine([exercise(1, "Bench", rest: 120)]), now: t0)
    s.adjust(by: 1)
    let l = s.complete(now: at(10))
    XCTAssertEqual(l?.weight, 32.5)
    XCTAssertEqual(l?.effort, 2)
    XCTAssertEqual(s.cursor.set, 1)
    XCTAssertEqual(s.rest?.total, 120)
    XCTAssertEqual(s.rest?.endsAt, at(130))
    XCTAssertEqual(s.workingSetCount, 1)
    XCTAssertEqual(s.draftWeight, 30, "the next set starts from its own prescription")
    XCTAssertFalse(s.clearRestIfOver(now: at(100)))
    XCTAssertTrue(s.clearRestIfOver(now: at(131)))
    XCTAssertNil(s.rest)
  }

  func testWarmUpsAreCompactRowsWithAShortRestAndNoEffort() {
    var s = StrengthSession(routine: routine([exercise(1, "Bench", warmups: [SetSpec(w: 20, r: 10), SetSpec(w: 25, r: 5)])]), now: t0)
    XCTAssertTrue(s.currentSet.warmup)
    XCTAssertNil(s.draftEffort)
    s.cycleEffort()
    XCTAssertNil(s.draftEffort)
    let l = s.complete(now: at(5))
    XCTAssertTrue(l!.warmup)
    XCTAssertEqual(s.rest?.total, 30)
    XCTAssertEqual(s.workingSetCount, 0)
    XCTAssertEqual(s.setNumber, 1, "warm-ups are not counted in 'Set n/m'")
  }

  func testSupersetMembersAlternateAndTheRestComesAfterTheRound() {
    var s = StrengthSession(routine: routine([exercise(1, "Curl", superset: 7, sets: 2), exercise(2, "Pushdown", superset: 7, sets: 2), exercise(3, "Row", sets: 1)]), now: t0)
    s.complete(now: at(1))
    XCTAssertEqual(s.cursor, SetPosition(ex: 1, set: 0), "on to the partner")
    XCTAssertNil(s.rest, "no rest in the middle of a round")
    s.complete(now: at(2))
    XCTAssertEqual(s.cursor, SetPosition(ex: 0, set: 1))
    XCTAssertNotNil(s.rest, "the round is over: rest")
    s.complete(now: at(3))
    s.complete(now: at(4))
    XCTAssertEqual(s.cursor.ex, 2, "then the next exercise")
  }

  func testUndoRestoresTheSetAndItsNumbers() {
    var s = StrengthSession(routine: routine([exercise(1, "Bench")]), now: t0)
    s.adjust(by: 2)
    s.complete(now: at(1))
    XCTAssertTrue(s.canUndo)
    XCTAssertTrue(s.undoLast())
    XCTAssertEqual(s.cursor.set, 0)
    XCTAssertEqual(s.draftWeight, 35)
    XCTAssertEqual(s.workingSetCount, 0)
    XCTAssertNil(s.rest)
    XCTAssertFalse(s.undoLast(), "nothing more to take back")
  }

  func testSkipDoesNotLogAndAddSetAppendsOne() {
    var s = StrengthSession(routine: routine([exercise(1, "Bench", sets: 2)]), now: t0)
    s.skipSet()
    XCTAssertEqual(s.cursor.set, 1)
    XCTAssertEqual(s.workingSetCount, 0)
    s.complete(now: at(1))
    XCTAssertTrue(s.isFinished)
    s.addSet()
    XCTAssertFalse(s.isFinished)
    XCTAssertEqual(s.setsTotal, 3)
    XCTAssertEqual(s.draftWeight, 30)
  }

  func testAddDropInsertsALighterSetOnTheGridAfterTheLastLoggedOne() {
    var s = StrengthSession(routine: routine([exercise(1, "Bench", sets: 1)]), now: t0)
    s.complete(now: at(1))
    s.addDrop()
    XCTAssertTrue(s.currentSet.drop)
    XCTAssertEqual(s.draftWeight, 22.5, "30 kg minus 20% is 24, the heaviest weight at or under it is 22.5")
    XCTAssertEqual(s.draftReps, 8)
    let l = s.complete(now: at(2))
    XCTAssertTrue(l!.drop)
    XCTAssertNil(s.rest, "drops follow at once")
    XCTAssertEqual(s.setsTotal, 1, "a drop is not a numbered set")
  }

  func testNavigatingBetweenExercises() {
    var s = StrengthSession(routine: routine([exercise(1, "A"), exercise(2, "B")]), now: t0)
    s.nextExercise()
    XCTAssertEqual(s.cursor.ex, 1)
    s.previousExercise()
    XCTAssertEqual(s.cursor.ex, 0)
  }

  func testTheWholeStateSurvivesACrash() throws {
    var s = StrengthSession(routine: routine([exercise(1, "Bench")]), now: t0)
    s.adjust(by: 1)
    s.complete(now: at(1))
    let back = try JSONDecoder().decode(StrengthSession.self, from: try JSONEncoder().encode(s))
    XCTAssertEqual(back, s)
    XCTAssertEqual(back.cursor.set, 1)
    XCTAssertEqual(back.loggedSets.count, 1)
    var again = back
    XCTAssertTrue(again.undoLast(), "undo still works after recovery")
  }

  func testResultPayloadCarriesWhatWasLogged() throws {
    var s = StrengthSession(routine: routine([exercise(1, "Bench", warmups: [SetSpec(w: 20, r: 10)], sets: 2)]), uuid: "u-1", now: t0)
    s.complete(now: at(1))
    s.complete(now: at(100))
    let json = Wire.resultJSON(s, endedAt: at(2000), hkWorkoutUuid: "hk-1", avgHr: 120, maxHr: 150, activeKcal: 200)
    let j = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    XCTAssertEqual(j["kind"] as? String, "strength")
    XCTAssertEqual(j["uuid"] as? String, "u-1")
    XCTAssertEqual(j["hkWorkoutUuid"] as? String, "hk-1")
    XCTAssertEqual(j["schema"] as? Int, watchSchema)
    let ex = try XCTUnwrap((j["exercises"] as? [[String: Any]])?.first)
    XCTAssertEqual(ex["exerciseId"] as? String, "ex1")
    XCTAssertEqual((ex["sets"] as? [[String: Any]])?.count, 2, "the warm-up and the first working set; the rest was not done")
    XCTAssertEqual(ex["sw"] as? Double, 30)
  }

  func testLivePayloadIsCompleteEveryTime() throws {
    var s = StrengthSession(routine: routine([exercise(1, "Bench"), exercise(2, "Row")]), uuid: "u-2", now: t0)
    s.complete(now: at(5))
    let json = Wire.liveJSON(s, phase: "running", elapsed: 42, hr: 133, seq: 9, now: at(6))
    let j = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    XCTAssertEqual(j["seq"] as? Int, 9)
    XCTAssertEqual(j["hr"] as? Double, 133)
    XCTAssertEqual((j["sets"] as? [[String: Any]])?.count, 1)
    XCTAssertNotNil(j["rest"], "the rest countdown is mirrored")
    XCTAssertEqual((j["exercise"] as? [String: Any])?["name"] as? String, "Bench")
  }
}

final class SnapshotTests: XCTestCase {
  func testDecodesAForgivingSnapshotAndIgnoresUnknownKeys() throws {
    let json = #"{"schema":1,"seq":4,"generatedAt":1731139200000,"future":{"x":1},"strength":{"nextRoutineId":3,"routines":[{"id":3,"name":"Push A","order":0,"exercises":[{"id":1,"exerciseId":"e","name":"Bench"}]}]}}"#
    let s = try Snapshot.decode(Data(json.utf8))
    XCTAssertEqual(s.seq, 4)
    XCTAssertEqual(s.nextRoutine?.name, "Push A")
    XCTAssertEqual(s.nextRoutine?.exercises.first?.rest, 90, "defaults for what was not sent")
    XCTAssertEqual(s.settings.units, "kg")
  }

  func testANewerSchemaIsRefusedSoTheOldSnapshotStaysInUse() {
    XCTAssertThrowsError(try Snapshot.decode(Data(#"{"schema":99,"strength":{}}"#.utf8))) { XCTAssertEqual($0 as? Snapshot.DecodeError, .newerSchema(99)) }
    XCTAssertThrowsError(try Snapshot.decode(Data("nope".utf8)))
  }

  func testSyncLabelsAndNotices() {
    let now = t0.addingTimeInterval(10 * 86400)
    XCTAssertEqual(SyncState.label(snapshotAt: nil, now: now), "Not synced yet")
    XCTAssertEqual(SyncState.label(snapshotAt: now.addingTimeInterval(-7200), now: now), "Synced 2 h ago")
    XCTAssertEqual(SyncState.notice(snapshotAt: now.addingTimeInterval(-3600), now: now), .none)
    XCTAssertEqual(SyncState.notice(snapshotAt: now.addingTimeInterval(-8 * 86400), now: now), .planOld(days: 8))
    XCTAssertEqual(SyncState.notice(snapshotAt: now.addingTimeInterval(-3600), recommendationAt: now.addingTimeInterval(-30 * 3600), now: now), .recommendationOld(hours: 30))
    XCTAssertNotNil(SyncState.text(.planOld(days: 8)))
  }

  func testWeightGridSnapsMovesAndDrops() {
    let g = WeightGrid(values: [10, 12.5, 15, 20, 25])
    XCTAssertEqual(g.snap(13), 12.5)
    XCTAssertEqual(g.moved(12.5, by: 2), 20)
    XCTAssertEqual(g.moved(12.5, by: -9), 10)
    XCTAssertEqual(g.dropped(25), 20)
    XCTAssertEqual(WeightGrid(values: [10, 20, 30], max: 20).values, [10, 20])
  }
}
