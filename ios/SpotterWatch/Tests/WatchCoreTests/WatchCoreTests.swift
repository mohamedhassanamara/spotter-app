import XCTest
@testable import WatchCore

final class PlanSteppingTests: XCTestCase {
  let plan = SessionPlan(id: "s1", title: "Intervals", activity: .running, indoor: true, steps: [
    PlanStep(seconds: 300, kind: .warmup, label: "warm-up", zone: 1, hrLow: 100, hrHigh: 120),
    PlanStep(seconds: 60, kind: .work, label: "hard", zone: 4, hrLow: 150, hrHigh: 170),
    PlanStep(seconds: 90, kind: .recovery, label: "easy", zone: 2, hrLow: 110, hrHigh: 130),
    PlanStep(seconds: 60, kind: .work, label: "hard", zone: 4, hrLow: 150, hrHigh: 170),
    PlanStep(seconds: 120, kind: .cooldown, label: "cool-down", zone: 1, hrLow: 90, hrHigh: 110),
  ])

  func testTotal() { XCTAssertEqual(plan.totalSeconds, 630) }

  func testPositionInsideSteps() {
    let p0 = PlanStepper.position(plan, elapsed: 0)!
    XCTAssertEqual(p0.index, 0)
    XCTAssertEqual(p0.secondsLeft, 300)
    XCTAssertEqual(p0.next?.label, "hard")
    let p1 = PlanStepper.position(plan, elapsed: 330)!
    XCTAssertEqual(p1.index, 1)
    XCTAssertEqual(p1.secondsIn, 30)
    XCTAssertEqual(p1.secondsLeft, 30)
    XCTAssertEqual(p1.totalLeft, 300)
  }

  func testBoundaryBelongsToTheNextStep() {
    XCTAssertEqual(PlanStepper.position(plan, elapsed: 300)!.index, 1)
    XCTAssertEqual(PlanStepper.position(plan, elapsed: 299.9)!.index, 0)
    XCTAssertEqual(PlanStepper.position(plan, elapsed: 450)!.index, 3)
  }

  func testPastTheEndStaysOnTheLastStepFinished() {
    let p = PlanStepper.position(plan, elapsed: 9999)!
    XCTAssertTrue(p.finished)
    XCTAssertEqual(p.index, 4)
    XCTAssertEqual(p.totalLeft, 0)
    XCTAssertNil(p.next)
  }

  func testNegativeElapsedIsTheStart() { XCTAssertEqual(PlanStepper.position(plan, elapsed: -5)!.index, 0) }

  func testEmptyPlan() { XCTAssertNil(PlanStepper.position(SessionPlan(id: "x", title: "", activity: .walking, indoor: false, steps: []), elapsed: 3)) }

  func testStepStartsInAnInterval() {
    XCTAssertEqual(PlanStepper.stepStarts(plan, from: 0, to: 299), [])
    XCTAssertEqual(PlanStepper.stepStarts(plan, from: 299, to: 300), [1])
    XCTAssertEqual(PlanStepper.stepStarts(plan, from: 0, to: 700), [1, 2, 3, 4])
    XCTAssertEqual(PlanStepper.stepStarts(plan, from: 300, to: 359), [], "(from, to]: a start exactly at `from` was already signalled")
    XCTAssertEqual(PlanStepper.stepStarts(plan, from: 300, to: 360), [2], "and one exactly at `to` is included")
  }

  func testRangeOnlyWhenItCanAlert() {
    XCTAssertEqual(plan.steps[1].range, 150...170)
    XCTAssertNil(PlanStep(seconds: 20, kind: .work, label: "sprint", zone: 5, byEffort: true, hrLow: 170, hrHigh: 190).range)
    XCTAssertNil(PlanStep(seconds: 20, kind: .work, label: "x", hrLow: 150, hrHigh: 150).range)
    XCTAssertNil(PlanStep(seconds: 20, kind: .work, label: "x").range)
  }
}

final class ZoneAlertTests: XCTestCase {
  let easy = PlanStep(seconds: 600, kind: .work, label: "easy", zone: 2, hrLow: 120, hrHigh: 140)

  /// Feeds one reading per second from [from] to [to].
  func run(_ e: inout ZoneAlertEngine, index: Int = 0, step: PlanStep? = nil, bpm: Double?, from: Double, to: Double) -> [(Double, ZoneEvent)] {
    var out: [(Double, ZoneEvent)] = []
    var t = from
    while t <= to {
      if let ev = e.evaluate(stepIndex: index, step: step ?? easy, bpm: bpm, now: t) { out.append((t, ev)) }
      t += 1
    }
    return out
  }

  func testNothingInsideTheRange() {
    var e = ZoneAlertEngine()
    XCTAssertTrue(run(&e, bpm: 130, from: 0, to: 120).isEmpty)
  }

  func testNothingDuringTheGraceAfterAStepStart() {
    var e = ZoneAlertEngine()
    XCTAssertTrue(run(&e, bpm: 170, from: 0, to: 14).isEmpty, "grace: the heart rate is still catching up")
  }

  func testTooHighFiresAfterTheHoldThenRepeats() {
    var e = ZoneAlertEngine()
    let ev = run(&e, bpm: 160, from: 0, to: 100)
    // grace 15 s, then 10 s outside: the first alert at t = 25; repeats every 30 s.
    XCTAssertEqual(ev.map { $0.0 }, [25, 55, 85])
    XCTAssertTrue(ev.allSatisfy { $0.1 == .tooHigh })
  }

  func testTooLow() {
    var e = ZoneAlertEngine()
    XCTAssertEqual(run(&e, bpm: 100, from: 0, to: 40).map { $0.1 }, [.tooLow])
  }

  func testAShortExcursionDoesNotAlert() {
    var e = ZoneAlertEngine()
    _ = run(&e, bpm: 130, from: 0, to: 20)
    XCTAssertTrue(run(&e, bpm: 150, from: 21, to: 28).isEmpty, "8 s out is under the 10 s hold")
    XCTAssertTrue(run(&e, bpm: 130, from: 29, to: 60).isEmpty, "and coming back without an alert says nothing")
  }

  func testBackInRangeOnlyAfterAnAlertAndOnlyOnce() {
    var e = ZoneAlertEngine()
    _ = run(&e, bpm: 160, from: 0, to: 30)
    let back = run(&e, bpm: 130, from: 31, to: 80)
    XCTAssertEqual(back.map { $0.1 }, [.backInRange])
    XCTAssertEqual(back.first?.0, 34, "after 3 s inside")
  }

  func testAStepChangeResetsTheEngine() {
    var e = ZoneAlertEngine()
    _ = run(&e, index: 0, bpm: 160, from: 0, to: 30)
    let hard = PlanStep(seconds: 60, kind: .work, label: "hard", zone: 4, hrLow: 150, hrHigh: 170)
    XCTAssertTrue(run(&e, index: 1, step: hard, bpm: 130, from: 31, to: 45).isEmpty, "new step: grace, and no stale 'back in range'")
    XCTAssertEqual(run(&e, index: 1, step: hard, bpm: 130, from: 46, to: 60).map { $0.1 }, [.tooLow], "130 is below the new 150–170 range")
  }

  func testEffortStepsAndMissingReadingsNeverAlert() {
    var e = ZoneAlertEngine()
    let sprint = PlanStep(seconds: 20, kind: .work, label: "sprint", zone: 5, byEffort: true, hrLow: 170, hrHigh: 190)
    XCTAssertTrue(run(&e, step: sprint, bpm: 90, from: 0, to: 100).isEmpty)
    var e2 = ZoneAlertEngine()
    XCTAssertTrue(run(&e2, bpm: nil, from: 0, to: 100).isEmpty)
  }
}

final class WireTests: XCTestCase {
  func testStateRoundTrip() {
    let s = WatchState(sid: "s1", phase: .running, elapsed: 42.5, stepIndex: 2, hr: 141, hrAtMs: 1000, avgHr: 138, sentAtMs: 1200, seq: 7)
    let dict = Wire.encode(s)!
    XCTAssertEqual(dict["phase"] as? String, "running")
    XCTAssertEqual(Wire.decode(WatchState.self, from: dict), s)
  }

  func testPlanRoundTripAndForeignJson() {
    let plan = SessionPlan(id: "p", title: "t", activity: .stairs, indoor: true, steps: [PlanStep(seconds: 60, kind: .recovery, label: "easy", zone: 2, hrLow: 110, hrHigh: 130)])
    XCTAssertEqual(Wire.decode(SessionPlan.self, from: Wire.encode(plan)!), plan)
    let fromDart: [String: Any] = ["id": "d", "title": "x", "activity": "cycling", "indoor": false,
                                   "steps": [["seconds": 30, "kind": "warmup", "label": "w", "zone": 1, "byEffort": false]]]
    XCTAssertEqual(Wire.decode(SessionPlan.self, from: fromDart)?.steps.first?.kind, .warmup)
    XCTAssertNil(Wire.decode(SessionPlan.self, from: ["nonsense": 1]))
  }
}
