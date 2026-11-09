import XCTest
@testable import WatchCore

private let t0 = Date(timeIntervalSince1970: 1_731_139_200)
private let zones = (1...5).map { ZoneSpec(n: $0, low: 100 + ($0 - 1) * 15, high: 100 + $0 * 15) } // Z1 100–115, Z2 115–130, Z3 130–145 …

private func variant(bias: Double? = nil) -> VariantSpec {
  VariantSpec(id: "planned", label: "Planned", minutes: 14, bias: bias, modality: "treadmill", type: "runWalk", blocks: [
    BlockSpec(steps: [StepSpec(k: "warmup", s: 120, z: 1, l: "easy warm-up")]),
    BlockSpec(reps: 2, steps: [StepSpec(k: "work", s: 60, z: 2, l: "run"), StepSpec(k: "recovery", s: 90, z: 1, l: "walk")]),
    BlockSpec(steps: [StepSpec(k: "cooldown", s: 120, z: 1, l: "easy cool-down")]),
  ])
}
private func session(bias: Double? = nil) -> CardioSession {
  let spec = CardioSessionSpec(key: "w3-d2", title: "Run / walk", minutes: 14, variants: [variant(bias: bias)])
  return CardioSession(session: spec, variant: variant(bias: bias), modality: "treadmill", zones: zones, uuid: "u", now: t0)
}

final class CardioEngineTests: XCTestCase {
  func testBlocksExpandAndStepsGetTheirBpmRanges() {
    let s = session()
    XCTAssertEqual(s.steps.count, 6, "warm-up, 2 × (run, walk), cool-down")
    XCTAssertEqual(s.totalSeconds, 120 + 2 * 150 + 120)
    XCTAssertEqual(s.steps[1].low, 115); XCTAssertEqual(s.steps[1].high, 130)
    XCTAssertEqual(s.steps[0].low, 100)
  }

  func testPushingHarderOnSteadyAndWorkStepsAimsAtTheUpperHalfOfTheZone() {
    let s = session(bias: 0.5)
    XCTAssertEqual(s.steps[1].low, 123, "Z2 115–130, upper half from 122.5")
    XCTAssertEqual(s.steps[0].low, 100, "warm-up is not pushed")
  }

  func testPositionFollowsActiveTimeAndSkipJumpsToTheNextStep() {
    var s = session()
    var p = s.position(active: 0)
    XCTAssertEqual(p.step.label, "easy warm-up"); XCTAssertEqual(p.secondsLeft, 120)
    p = s.position(active: 130)
    XCTAssertEqual(p.step.label, "run"); XCTAssertEqual(p.secondsIn, 10); XCTAssertEqual(p.next?.label, "walk")
    XCTAssertEqual(s.skipStep(active: 130), 50)
    XCTAssertEqual(s.position(active: 130).step.label, "walk")
    XCTAssertEqual(s.skippedSteps, 1)
    XCTAssertTrue(s.position(active: 10_000).finished)
  }

  func testEventsAreStepChangesHeadsUpsAndTheEndEachExactlyOnceAcrossSplitIntervals() {
    let s = session()
    let all = s.events(from: -1, to: s.totalSeconds)
    XCTAssertEqual(all.filter { if case .stepStart = $0 { return true } else { return false } }.count, 5)
    XCTAssertEqual(all.last, .finished)
    XCTAssertTrue(all.contains(.headsUp(index: 0)), "10 s before the warm-up ends")
    XCTAssertFalse(all.contains(.headsUp(index: 5)), "no heads-up before the very end")
    let split = s.events(from: -1, to: 200) + s.events(from: 200, to: s.totalSeconds)
    XCTAssertEqual(split, all)
    if case .stepStart(_, let feel) = all[1] { XCTAssertEqual(feel, .push, "run feels like push") } else { XCTFail("first change") }
    XCTAssertTrue(all.contains(.stepStart(index: 2, feel: .ease)), "walk feels like ease")
  }

  func testAPausedWatchDoesNotAdvanceTheSession() {
    let s = session()
    XCTAssertEqual(s.position(active: 50), s.position(active: 50), "active time is what counts")
    XCTAssertTrue(s.events(from: 50, to: 50).isEmpty)
  }

  func testLevelMarksAreRecorded() {
    var s = session()
    s.setLevel(6, active: 30); s.setLevel(7, active: 200)
    XCTAssertEqual(s.levelMarks, [[30, 6], [200, 7]])
    XCTAssertEqual(s.level, 7)
  }

  func testTheWholeSessionSurvivesACrash() throws {
    var s = session()
    s.skipStep(active: 10)
    let back = try JSONDecoder().decode(CardioSession.self, from: try JSONEncoder().encode(s))
    XCTAssertEqual(back, s)
  }
}

final class ZoneAlertTests: XCTestCase {
  func testOutOfRangeForTenSecondsBuzzesThenAtMostEveryThirtyAndOnceWhenBack() {
    var e = ZoneAlertEngine()
    XCTAssertNil(e.evaluate(stepIndex: 1, low: 115, high: 130, bpm: 140, now: 0))
    XCTAssertNil(e.evaluate(stepIndex: 1, low: 115, high: 130, bpm: 141, now: 9))
    XCTAssertEqual(e.evaluate(stepIndex: 1, low: 115, high: 130, bpm: 141, now: 10), .zoneHigh)
    XCTAssertNil(e.evaluate(stepIndex: 1, low: 115, high: 130, bpm: 141, now: 25), "not again within 30 s")
    XCTAssertEqual(e.evaluate(stepIndex: 1, low: 115, high: 130, bpm: 141, now: 41), .zoneHigh)
    XCTAssertEqual(e.evaluate(stepIndex: 1, low: 115, high: 130, bpm: 125, now: 50), .backInRange)
    XCTAssertNil(e.evaluate(stepIndex: 1, low: 115, high: 130, bpm: 125, now: 55), "back in range is said once")
  }

  func testTooLowAndABriefDipNeverBuzz() {
    var e = ZoneAlertEngine()
    XCTAssertNil(e.evaluate(stepIndex: 0, low: 115, high: 130, bpm: 100, now: 0))
    XCTAssertNil(e.evaluate(stepIndex: 0, low: 115, high: 130, bpm: 120, now: 5), "back before ten seconds: silence")
    XCTAssertNil(e.evaluate(stepIndex: 0, low: 115, high: 130, bpm: 100, now: 6))
    XCTAssertEqual(e.evaluate(stepIndex: 0, low: 115, high: 130, bpm: 100, now: 16), .zoneLow)
  }

  func testANewStepStartsFreshAndEffortStepsAndMissingReadingsStaySilent() {
    var e = ZoneAlertEngine()
    _ = e.evaluate(stepIndex: 0, low: 115, high: 130, bpm: 150, now: 0)
    XCTAssertNil(e.evaluate(stepIndex: 1, low: 100, high: 115, bpm: 150, now: 5), "the step changed: the clock restarts")
    XCTAssertNil(e.evaluate(stepIndex: 2, low: nil, high: nil, bpm: 190, now: 100), "effort steps have no alerts")
    XCTAssertNil(e.evaluate(stepIndex: 3, low: 115, high: 130, bpm: nil, now: 200), "no reading, no alert")
  }
}

final class CardioSnapshotTests: XCTestCase {
  func testTheWeekDecodesWithStatusesVariantsAndTheRecommendation() throws {
    let json = #"""
    {"schema":2,"seq":3,"generatedAt":1731139200000,"strength":{},
     "cardio":{"plan":{"title":"5K plan","goal":"Goal: 5K","week":3,"weeks":12,"phase":"Base","done":7,"planned":24,"minutes":210,"weekDone":1,"weekPlanned":3},
      "today":"2026-11-11","todayKey":"w3-d2","maxHr":190,"restingHr":60,"zones":{"run":[{"n":1,"low":100,"high":115}],"bike":[{"n":1,"low":95,"high":110}]},"machines":["treadmill","bike"],
      "readiness":{"band":"yellow","score":58,"at":1731139200000},
      "days":[{"date":"2026-11-09","weekday":1,"status":"missed","session":{"key":"w3-d0","title":"Easy","minutes":30,"variants":[{"id":"planned","label":"Planned","minutes":30,"blocks":[]}]}},
              {"date":"2026-11-10","weekday":2,"status":"rest"},
              {"date":"2026-11-11","weekday":3,"status":"planned","session":{"key":"w3-d2","title":"Run / walk","minutes":30,"recommended":{"variant":"optimized","why":"Readiness 58"},
                "variants":[{"id":"planned","label":"Planned","minutes":30,"blocks":[]},{"id":"optimized","label":"Optimized for today","minutes":28,"why":"Readiness 58","blocks":[]}]}}]}}
    """#
    let s = try Snapshot.decode(Data(json.utf8))
    let c = try XCTUnwrap(s.cardio)
    XCTAssertEqual(c.plan.week, 3)
    XCTAssertEqual(c.stillToDo.map { $0.session?.key }, ["w3-d0"])
    XCTAssertEqual(c.todaySession?.session?.recommendedVariant?.id, "optimized")
    XCTAssertEqual(c.zones(for: "bike").first?.low, 95)
    XCTAssertEqual(c.zones(for: "treadmill").first?.low, 100)
    XCTAssertEqual(c.days.count, 3)
    XCTAssertEqual(c.readiness?.band, "yellow")
  }

  func testAnOlderStrengthOnlySnapshotStillDecodes() throws {
    let s = try Snapshot.decode(Data(#"{"schema":1,"strength":{}}"#.utf8))
    XCTAssertNil(s.cardio)
  }

  func testTheCardioResultCarriesTheVariantRatingAndThinnedHeartRate() throws {
    var s = session()
    s.setLevel(5, active: 20)
    let hr = (0..<100).map { (at: t0.addingTimeInterval(Double($0)), bpm: 140.0) }
    let json = Wire.cardioResultJSON(s, endedAt: t0.addingTimeInterval(600), elapsed: 600, hkWorkoutUuid: "hk", rating: "justRight", hr: hr)
    let j = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    XCTAssertEqual(j["kind"] as? String, "cardio")
    XCTAssertEqual(j["key"] as? String, "w3-d2")
    XCTAssertEqual(j["variant"] as? String, "planned")
    XCTAssertEqual(j["rating"] as? String, "justRight")
    XCTAssertEqual((j["hr"] as? [[Double]])?.count, 20, "one sample every 5 s")
    XCTAssertEqual((j["levels"] as? [[Double]])?.first, [20, 5])
    XCTAssertEqual(Wire.cardioSkipJSON(key: "w3-d0").contains("cardioSkip"), true)
  }
}
