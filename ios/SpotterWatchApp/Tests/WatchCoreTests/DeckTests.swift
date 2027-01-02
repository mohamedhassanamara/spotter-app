import XCTest
@testable import WatchCore

final class DeckTests: XCTestCase {
  private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

  private func routine(superset: Bool = false) -> Routine {
    func sets(_ r: String, _ n: Int, _ w: Double, rest: Int = 90) -> [WatchSet] {
      (1...n).map { WatchSet(k: "\(r):s\($0)", a: "\(r):s\($0)", w: w, r: 8, min: 6, max: 8, e: 2, rest: rest, over: w * 1.05, short: 5) }
    }
    let a = WatchExercise(k: "r1", a: "r1", x: "Bench", n: "Bench Press", ss: superset ? "1" : nil, grid: [75, 77.5, 80, 82.5, 85], sets: sets("r1", 2, 80, rest: superset ? 0 : 90))
    let b = WatchExercise(k: "r2", a: "r2", x: "Row", n: "Row", ss: superset ? "1" : nil, grid: [50, 55, 60], sets: sets("r2", 2, 60))
    return Routine(id: 7, name: "Upper", exercises: [a, b], order: superset ? ["r1:s1", "r2:s1", "r1:s2", "r2:s2"] : ["r1:s1", "r1:s2", "r2:s1", "r2:s2"])
  }

  /// The iPhone's answer: the same workout under its own ids, with [done] logged.
  private func phone(_ deck: Deck, client: String?, done: [String: Double] = [:], rev: Double, acked: [String]) -> LiveState {
    var s = routine(), n = 100
    for i in s.exercises.indices {
      s.exercises[i].k = "\(i + 1)"
      for j in s.exercises[i].sets.indices {
        n += 1
        s.exercises[i].sets[j].k = "\(n)"
        if let at = done[s.exercises[i].sets[j].a] { s.exercises[i].sets[j].done = true; s.exercises[i].sets[j].at = at }
      }
    }
    let active = WatchSession(name: "Upper", sid: "42", client: client, startedAt: 1, exercises: s.exercises, order: ["101", "102", "103", "104"])
    return LiveState(rev: rev, active: active, acked: acked)
  }

  func testAWorkoutRunsWithoutThePhone() throws {
    var d = Deck()
    d.receive(Plan(next: 7, routines: [routine()]))
    XCTAssertNotNil(d.start(routine(), now: t0))
    XCTAssertEqual(d.session?.nextKey, "r1:s1")
    XCTAssertTrue(d.log("r1:s1", weight: 82.5, reps: 7, effort: 1, now: t0.addingTimeInterval(60)))
    let s = try XCTUnwrap(d.session)
    XCTAssertEqual(s.nextKey, "r1:s2")
    XCTAssertEqual(s.exercises[0].sets[0].w, 82.5)
    XCTAssertEqual(s.exercises[0].sets[0].e, 1)
    XCTAssertEqual(s.restEnd, (t0.timeIntervalSince1970 + 150) * 1000)
    XCTAssertEqual(d.outbox.map { $0.op }, [.start, .log])
    XCTAssertFalse(d.log("r1:s1", weight: 80, reps: 8, effort: 2), "a logged set is not logged again")
  }

  func testThePhoneTakesOverWithoutLosingOrDoublingASet() throws {
    var d = Deck()
    let client = try XCTUnwrap(d.start(routine(), now: t0)?.client)
    d.log("r1:s1", weight: 80, reps: 8, effort: 2, now: t0.addingTimeInterval(60))
    let first = d.outbox.map { $0.id }
    d.log("r1:s2", weight: 80, reps: 7, effort: 1, now: t0.addingTimeInterval(200))
    // The iPhone has carried out the first two commands only.
    d.receive(phone(d, client: client, done: ["r1:s1": (t0.timeIntervalSince1970 + 60) * 1000], rev: 1, acked: first))
    XCTAssertNil(d.local)
    var s = try XCTUnwrap(d.session)
    XCTAssertEqual(s.sid, "42")
    XCTAssertEqual(s.doneCount, 2, "the second set is still shown from the queue, by its shared name")
    XCTAssertEqual(s.nextKey, "103")
    // Sets are called by the iPhone's ids now.
    d.log("103", weight: 60, reps: 8, effort: 2, now: t0.addingTimeInterval(400))
    XCTAssertEqual(d.outbox.last?.set, "103")
    XCTAssertEqual(d.outbox.last?.sid, client)
    d.receive(phone(d, client: client, done: ["r1:s1": 1, "r1:s2": 2, "r2:s1": 3], rev: 2, acked: first + d.outbox.map { $0.id }))
    s = try XCTUnwrap(d.session)
    XCTAssertEqual(s.doneCount, 3)
    XCTAssertTrue(d.outbox.isEmpty)
  }

  func testAnOlderStateArrivingLateIsIgnored() {
    var d = Deck()
    XCTAssertTrue(d.receive(phone(d, client: nil, done: ["r1:s1": 1], rev: 5, acked: [])))
    XCTAssertFalse(d.receive(phone(d, client: nil, rev: 4, acked: [])))
    XCTAssertEqual(d.session?.doneCount, 1)
  }

  func testAStateFromANewerVersionIsRefused() {
    var d = Deck()
    XCTAssertFalse(d.receive(LiveState(v: watchProtocol + 1, rev: 9)))
  }

  func testUndoTakesBackTheLastSetAndItsRest() {
    var d = Deck()
    d.start(routine(), now: t0)
    d.log("r1:s1", weight: 80, reps: 8, effort: 2, now: t0.addingTimeInterval(60))
    XCTAssertEqual(d.undo(), "r1:s1")
    XCTAssertEqual(d.session?.doneCount, 0)
    XCTAssertNil(d.session?.restEnd)
    XCTAssertEqual(d.session?.nextKey, "r1:s1")
    XCTAssertNil(d.undo())
  }

  func testSupersetsAlternateAndRestAfterTheRound() {
    var d = Deck()
    d.start(routine(superset: true), now: t0)
    d.log("r1:s1", weight: 80, reps: 8, effort: 2, now: t0.addingTimeInterval(60))
    XCTAssertNil(d.session?.restEnd)
    XCTAssertEqual(d.session?.nextKey, "r2:s1")
    d.log("r2:s1", weight: 60, reps: 8, effort: 2, now: t0.addingTimeInterval(90))
    XCTAssertNotNil(d.session?.restEnd)
    XCTAssertEqual(d.session?.nextKey, "r1:s2")
  }

  func testRestCanBeMadeLongerShorterAndSkipped() {
    var d = Deck()
    d.start(routine(), now: t0)
    d.log("r1:s1", weight: 80, reps: 8, effort: 2, now: t0)
    let end = t0.timeIntervalSince1970 * 1000
    d.adjustRest(by: 15, now: t0)
    XCTAssertEqual(d.session?.restEnd, end + 105_000)
    XCTAssertEqual(d.session?.restTotal, 105)
    d.adjustRest(by: -15, now: t0.addingTimeInterval(95))
    XCTAssertNil(d.session?.restEnd, "taking off more than is left ends it")
    d.log("r1:s2", weight: 80, reps: 8, effort: 2, now: t0.addingTimeInterval(120))
    d.skipRest()
    XCTAssertNil(d.session?.restEnd)
  }

  func testAnAddedSetHasTheNameThePhoneWillGiveIt() {
    var d = Deck()
    d.start(routine(), now: t0)
    XCTAssertEqual(d.addSet(to: 0), "r1:s3")
    XCTAssertEqual(d.session?.order, ["r1:s1", "r1:s2", "r1:s3", "r2:s1", "r2:s2"])
    XCTAssertTrue(d.log("r1:s3", weight: 80, reps: 6, effort: 0, now: t0))
  }

  func testAYellowDaySwitchesHereAtOnceAndOnlyOpenSetsChange() throws {
    let json = """
    {"name":"Upper","sid":"7","order":["1","2","3"],"exercises":[{"k":"9","a":"r1","x":"b","n":"Raise","grid":[],"last":[],"day":"lighter","sets":[
    {"k":"1","a":"r1:s1","kind":"working","w":10,"r":11,"e":3,"rest":90,"done":true,"at":1,"alt":{"w":10,"r":15,"e":0,"rest":90}},
    {"k":"2","a":"r1:s2","kind":"working","w":10,"r":9,"e":3,"rest":0,"alt":{"w":10,"r":13,"e":0,"rest":90}},
    {"k":"3","a":"r1:d1","kind":"drop","w":7.5,"r":5,"e":2,"rest":90,"half":1}]}]}
    """
    var s = try JSONDecoder().decode(WatchSession.self, from: Data(json.utf8))
    XCTAssertEqual(s.feelsGood, false)
    var c = Command(op: .day, sid: "7")
    c.full = true
    Deck.apply(c, to: &s)
    XCTAssertEqual(s.exercises[0].sets.map { $0.r }, [11, 13], "the done set stays, the drop is gone")
    XCTAssertEqual(s.exercises[0].sets[1].rest, 90)
    XCTAssertEqual(s.exercises[0].sets[1].e, 0)
    XCTAssertEqual(s.order, ["1", "2"])
    XCTAssertEqual(s.feelsGood, true)
    c.full = false
    c.ex = "9"
    Deck.apply(c, to: &s)
    XCTAssertEqual(s.exercises[0].sets[1].r, 9)
    XCTAssertEqual(s.feelsGood, false)
  }

  func testOnlyTheLastEditOfASetIsSent() {
    var d = Deck()
    d.start(routine(), now: t0)
    d.edit("r1:s1", weight: 82.5, reps: 8, effort: 2)
    d.edit("r1:s1", weight: 85, reps: 8, effort: 2)
    XCTAssertEqual(d.outbox.filter { $0.op == .edit }.count, 1)
    XCTAssertEqual(d.session?.exercises[0].sets[0].w, 85)
    d.edit("r1:s1", weight: 85, reps: 8, effort: 2)
    XCTAssertEqual(d.outbox.count, 2, "nothing changed, nothing sent")
  }

  func testFinishEndsItHereAtOnce() {
    var d = Deck()
    d.start(routine(), now: t0)
    d.log("r1:s1", weight: 80, reps: 8, effort: 2, now: t0)
    d.finish(recording: true, now: t0.addingTimeInterval(600))
    XCTAssertNil(d.session)
    XCTAssertEqual(d.outbox.last?.rec, true)
    XCTAssertNil(d.start(routine()).map { _ in 0 }.flatMap { _ in nil as Int? })
  }

  func testTheNextWorkoutCanStartBeforeThePhoneHeardOfTheLast() throws {
    var d = Deck()
    d.start(routine(), now: t0)
    d.log("r1:s1", weight: 80, reps: 8, effort: 2, now: t0)
    d.finish(recording: true, now: t0.addingTimeInterval(600))
    let second = try XCTUnwrap(d.start(routine(), now: t0.addingTimeInterval(9000)))
    XCTAssertEqual(d.session?.client, second.client)
    XCTAssertEqual(d.session?.doneCount, 0)
    // The iPhone has the first one, finished, and not the second yet.
    let firstOnes = Array(d.outbox.prefix(3))
    d.receive(LiveState(rev: 1, last: Ending(sid: "42", client: firstOnes[0].client, outcome: "finished"), acked: firstOnes.map { $0.id }))
    XCTAssertEqual(d.session?.client, second.client)
  }

  func testThePhonesEndingIsFoundByEitherName() {
    var d = Deck()
    d.receive(LiveState(rev: 1, last: Ending(sid: "42", client: "abc", outcome: "discarded")))
    XCTAssertEqual(d.ending(of: "42")?.finished, false)
    XCTAssertNotNil(d.ending(of: "abc"))
    XCTAssertNil(d.ending(of: "43"))
  }

  func testTooHeavyAndShortAsksWhy() {
    let s = routine().exercises[0].sets[0]
    XCTAssertTrue(s.needsReason(weight: 90, reps: 4))
    XCTAssertFalse(s.needsReason(weight: 90, reps: 6))
    XCTAssertFalse(s.needsReason(weight: 80, reps: 3))
  }

  func testTheDeckSurvivesTheDisk() throws {
    var d = Deck()
    d.receive(Plan(next: 7, routines: [routine()]))
    d.start(routine(), now: t0)
    d.log("r1:s1", weight: 80, reps: 8, effort: 2, now: t0)
    let back = try JSONDecoder().decode(Deck.self, from: JSONEncoder().encode(d))
    XCTAssertEqual(back, d)
    XCTAssertEqual(back.session?.doneCount, 1)
  }

  func testEffortScoreIsTheAverageOfTheWorkingSets() {
    var d = Deck()
    d.start(routine(), now: t0)
    XCTAssertNil(WatchSession(name: "", exercises: [], order: []).effortScore)
    d.log("r1:s1", weight: 80, reps: 8, effort: 0, now: t0)
    d.log("r1:s2", weight: 80, reps: 8, effort: 2, now: t0)
    XCTAssertEqual(d.session?.effortScore, 9)
  }

  func testTheCrownMovesAlongTheWeightsThatExist() {
    let g = [20.0, 22.5, 25, 30]
    XCTAssertEqual(WeightGrid.moved(22.5, by: 1, on: g), 25)
    XCTAssertEqual(WeightGrid.moved(23, by: 1, on: g), 25)
    XCTAssertEqual(WeightGrid.moved(23, by: -1, on: g), 22.5)
    XCTAssertEqual(WeightGrid.moved(20, by: -3, on: g), 20)
    XCTAssertEqual(WeightGrid.moved(30, by: 2, on: g), 40)
    XCTAssertEqual(WeightGrid.moved(10, by: 1, on: []), 12.5)
  }

  func testNumbersReadAsOnThePhone() {
    XCTAssertEqual(Show.target(WatchSet(k: "", a: "", w: 82.5, r: 8)), "82.5 kg × 8")
    XCTAssertEqual(Show.target(WatchSet(k: "", a: "", w: 0, r: 12)), "12 reps")
    XCTAssertEqual(Show.target(WatchSet(k: "", a: "", w: -20, r: 8)), "20 kg assist × 8")
    XCTAssertEqual(Show.target(WatchSet(k: "", a: "", kind: .hold, w: 0, r: 30)), "30 s")
    XCTAssertEqual(Show.clock(3725), "1:02:05")
    XCTAssertEqual(Show.clock(65), "1:05")
  }
}

final class HeartTests: XCTestCase {
  private let zones = [100, 120, 140, 160, 180]
  private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

  func testZonesCountTheTimeBetweenReadings() {
    var h = HeartLog()
    for (i, bpm) in [90.0, 110, 110, 150, 150].enumerated() { h.add(bpm, at: t0.addingTimeInterval(Double(i) * 5), zones: zones) }
    XCTAssertEqual(h.zoneSeconds, [10, 0, 5, 0, 0])
    h.add(150, at: t0.addingTimeInterval(300), zones: zones)
    XCTAssertEqual(h.zoneSeconds[2], 5, "a silence counts for nothing")
    XCTAssertEqual(h.highest, 150)
  }

  func testAnOldOrImpossibleReadingIsLeftOut() {
    var h = HeartLog()
    h.add(120, at: t0, zones: [])
    h.add(130, at: t0, zones: [])
    h.add(0, at: t0.addingTimeInterval(5), zones: [])
    XCTAssertEqual(h.samples.count, 1)
  }

  func testTheShortVersionKeepsTheShapeAndTheGaps() {
    var h = HeartLog()
    for i in 0..<120 where i < 40 || i >= 80 { h.add(i < 40 ? 100 : 150, at: t0.addingTimeInterval(Double(i) * 10), zones: []) }
    let s = h.steps(from: t0, to: t0.addingTimeInterval(1200), count: 12)
    XCTAssertEqual(s, [100, 100, 100, 100, 0, 0, 0, 0, 150, 150, 150, 150])
  }

  func testTheSaverIsOnOnlyDuringAWorkout() {
    var s = BatterySaver(wanted: true, lowPower: false, inWorkout: false)
    XCTAssertFalse(s.isOn)
    s.inWorkout = true
    XCTAssertTrue(s.isOn)
    XCTAssertFalse(s.showsGraph)
    s.inWorkout = false
    XCTAssertFalse(s.isOn, "off the moment the workout ends")
    s = BatterySaver(wanted: false, lowPower: true, inWorkout: true)
    XCTAssertTrue(s.isOn, "the Watch's own Low Power Mode counts too")
    s.lowPower = false
    XCTAssertFalse(s.isOn)
    XCTAssertEqual(s.beatEvery, 10)
  }

  func testInCardioEveryReadingGoesToTheIPhone() {
    for saving in [false, true] {
      let s = BatterySaver(wanted: saving, lowPower: false, inWorkout: true)
      XCTAssertTrue(s.beatDue(cardio: true, since: 1, fresh: true), "a new reading goes out at once")
      XCTAssertFalse(s.beatDue(cardio: true, since: 0.2, fresh: true), "readings that come in a bunch do not flood the link")
      XCTAssertFalse(s.beatDue(cardio: true, since: 3, fresh: false))
      XCTAssertTrue(s.beatDue(cardio: true, since: 5, fresh: false), "a sign of life without a reading")
      XCTAssertFalse(s.beatDue(cardio: false, since: 9, fresh: true), "lifting keeps its slow pace")
    }
    XCTAssertTrue(BatterySaver(wanted: false, lowPower: false, inWorkout: true).beatDue(cardio: false, since: 10, fresh: false))
  }
}
