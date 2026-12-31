import XCTest
@testable import WatchCore

final class CardioTests: XCTestCase {
  private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
  private func t(_ s: Double) -> Date { t0.addingTimeInterval(s) }

  private let steps = [
    RunStep(k: "warmup", s: 60, z: 1, n: "Warm up", lo: 125, hi: 138), RunStep(k: "work", s: 180, z: 2, n: "Run", lo: 138, hi: 151),
    RunStep(k: "recovery", s: 60, z: 1, n: "Walk", lo: 125, hi: 138), RunStep(k: "cooldown", s: 60, z: 1, n: "Cool down", lo: 125, hi: 138),
  ]
  private func machine(_ id: String, run: Bool, offset: Int = 0) -> Machine { Machine(id: id, label: id, activity: run ? "running" : "cycling", indoor: true, offset: offset, plan: !run, run: run) }
  private var plan: CardioPlan {
    let o = RunOption(id: "planned", label: "As planned", title: "Easy walk-run", machineTitle: "Easy intervals", steps: steps)
    return CardioPlan(title: "10K", week: nil, doneToday: false, date: "2027-01-15",
                      sessions: [PlannedCardio(key: "w1-d1", day: "Friday", date: "2027-01-15", machine: "bike", pick: "planned", options: [o]),
                                 PlannedCardio(key: "w1-d0", day: "Wednesday", date: "2027-01-13", machine: "bike", pick: nil, options: [o]),
                                 PlannedCardio(key: "w1-d2", day: "Sunday", date: "2027-01-17", machine: "bike", pick: nil, options: [o])],
                      easy: [o], machines: [machine("treadmill", run: true), machine("bike", run: false, offset: 7)], zones: [125, 138, 151, 164, 177])
  }
  private func ride(on m: Int = 0) -> CardioRun { plan.run(plan.easy[0], on: plan.machines[m], key: "w1-d1", now: t0, id: "c-1") }

  func testTheClockIsTheIPhones() {
    let r = ride()
    XCTAssertEqual(r.total, 360)
    XCTAssertEqual(r.at(t(59)).secondsLeft, 1)
    XCTAssertEqual(r.at(t(60)).index, 1)
    XCTAssertEqual(r.at(t(299)).next?.n, "Cool down")
    XCTAssertEqual(r.at(t(390)).over, 30)
  }

  func testARoundIsTheWorkAndItsRecovery() {
    var r = ride()
    XCTAssertNil(r.round(at: 1), "one part of work is no interval session")
    r.steps = [steps[0], steps[1], steps[2], steps[1], steps[2], steps[3]]
    XCTAssertEqual((0..<6).map { r.round(at: $0)?.round }, [nil, 1, 1, 2, 2, nil])
    XCTAssertEqual(r.round(at: 4)?.of, 2)
  }

  /// The same numbers as test/cardio/effort_score_test.dart.
  func testEffortComesFromTheHeartOrElseFromTheSteps() {
    func effort(_ zones: [Double], _ minutes: Double) -> Int? {
      ride().effort(zoneSeconds: zones.map { $0 * 60 }, end: t(minutes * 60))
    }
    XCTAssertEqual(effort([30, 0, 0, 0, 0], 30), 2)
    XCTAssertEqual(effort([10, 20, 0, 0, 0], 30), 4)
    XCTAssertEqual(effort([10, 0, 20, 0, 0], 30), 5)
    XCTAssertEqual(effort([10, 12, 0, 16, 0], 38), 7)
    XCTAssertEqual(effort([0, 17, 0, 0, 8], 25), 8)
    XCTAssertEqual(effort([0, 0, 0, 0, 30], 30), 10)
    XCTAssertEqual(effort([0, 80, 0, 0, 0], 80), 5)
    XCTAssertEqual(effort([0, 0, 0, 0, 0], 6), 2, "the steps: an easy walk-run, and short")
    XCTAssertNil(effort([0, 0, 0, 0, 0], 0))
  }

  func testAnotherMachineLowersTheRangesAndRenamesRunning() {
    let r = ride(on: 1)
    XCTAssertEqual(r.steps[1], RunStep(k: "work", s: 180, z: 2, n: "Faster", lo: 131, hi: 144))
    XCTAssertEqual(r.zones, [118, 131, 144, 157, 170])
    XCTAssertEqual(r.title, "Easy intervals")
    XCTAssertEqual([r.activity, r.machine, r.option], ["cycling", "bike", "planned"])
    XCTAssertEqual(plan.ordered.map { $0.id }, ["bike", "treadmill"])
  }

  func testTheDayDecidesWhatIsOffered() {
    XCTAssertEqual(plan.open(on: "2027-01-15").map { $0.key }, ["w1-d1", "w1-d0"])
    XCTAssertEqual(plan.open(on: "2027-01-17").map { $0.key }.first, "w1-d2", "after midnight, without a word from the iPhone")
  }

  func testTheWeekIsThereToLookAtAndToStartFrom() {
    var p = plan
    func day(_ key: String, _ date: String) -> CardioDay { CardioDay(key: key, day: "", date: date, title: "Easy", minutes: 30) }
    p.days = [day("w1-d0", "2027-01-13"), day("w1-d1", "2027-01-15"), day("w1-d2", "2027-01-17")]
    XCTAssertEqual(p.days!.map { p.startable($0, on: "2027-01-14")?.key }, ["w1-d0", "w1-d1", "w1-d2"], "any of them on a day without one")
    p.days![0].done = true
    p.days![1].skipped = true
    p.days![2].race = true
    XCTAssertEqual(p.days!.compactMap { p.startable($0, on: "2027-01-14") }.count, 0)
    XCTAssertNotNil(p.startable(p.days![2], on: "2027-01-17"), "a race on its day")
  }

  func testStartIsThereOnARestDayToo() {
    var p = plan
    XCTAssertEqual(p.offer(on: "2027-01-15")?.key, "w1-d1")
    p.sessions = [plan.sessions[2]]
    XCTAssertNil(p.offer(on: "2027-01-15"), "not said to be early: an easy one is offered")
    XCTAssertEqual(p.usual?.id, "planned")
    p.sessions[0].early = true
    XCTAssertEqual(p.offer(on: "2027-01-15")?.key, "w1-d2")
    p.doneToday = true
    XCTAssertNil(p.offer(on: "2027-01-15"), "one a day")
    XCTAssertEqual(p.offer(on: "2027-01-16")?.key, "w1-d2")
  }

  func testASessionRunsWithoutThePhoneAndIsHandedOver() throws {
    var d = Deck()
    XCTAssertNotNil(d.start(ride(), now: t0))
    XCTAssertNil(d.start(ride(), now: t0), "one at a time")
    d.pauseRun(now: t(30))
    d.pauseRun(now: t(40))
    XCTAssertEqual(d.session?.run?.at(t(500)).secondsLeft, 30)
    d.resumeRun(now: t(500))
    XCTAssertTrue(d.skipStep(now: t(510)))
    XCTAssertEqual(d.session?.run?.at(t(510)).index, 1)
    XCTAssertEqual(d.session?.run?.active(t(510)), 40, "a skip is not work done")
    XCTAssertEqual(d.outbox.map { $0.op }, [.cardioStart, .cardioPause, .cardioResume, .cardioSkip])
    // The iPhone has taken over the start and the pause; the rest is still on top.
    var theirs = ride()
    theirs.pause((t0.timeIntervalSince1970 + 30) * 1000)
    let shown = d.session?.run
    d.receive(LiveState(rev: 1, cardio: theirs, acked: d.outbox.prefix(2).map { $0.id }))
    XCTAssertNil(d.local)
    XCTAssertEqual(d.session?.run, shown)
    d.finish(recording: true, now: t(520))
    XCTAssertEqual(d.outbox.last?.op, .cardioFinish)
    XCTAssertNil(d.session)
  }

  func testASessionOnTheIPhoneIsShownHere() {
    var d = Deck()
    d.receive(LiveState(rev: 1, cardio: ride()))
    XCTAssertEqual(d.session?.id, "c-1")
    XCTAssertFalse(d.session!.isWorthKeeping(t(59)))
    XCTAssertTrue(d.session!.isWorthKeeping(t(60)))
    d.receive(LiveState(rev: 2, last: Ending(sid: "c-1", outcome: "finished", xp: 120)))
    XCTAssertNil(d.session)
    XCTAssertEqual(d.ending(of: "c-1")?.xp, 120)
  }

  func testWhatIsSentIsWhatDartReads() throws {
    var d = Deck()
    d.start(ride(), now: t0)
    let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(d.outbox[0])) as? [String: Any]
    let r = try XCTUnwrap(json?["run"] as? [String: Any])
    XCTAssertEqual(json?["op"] as? String, "cardioStart")
    XCTAssertEqual(Set(r.keys), ["id", "key", "title", "activity", "indoor", "steps", "startedAt", "pausedMs", "skipped", "option", "machine", "zones"])
    XCTAssertEqual((r["steps"] as? [[String: Any]])?.first?["lo"] as? Int, 125)
    var c = Command(op: .record, sid: "c-1")
    c.in = 5
    XCTAssertEqual((try JSONSerialization.jsonObject(with: JSONEncoder().encode(c)) as? [String: Any])?["in"] as? Int, 5)
  }

  func testTimeInTheRange() {
    var log = RunLog()
    let r = ride()
    for s in stride(from: 60.0, through: 160, by: 5) { log.add(145, at: t(s), run: r) }
    XCTAssertEqual([log.target, log.inRange, log.above], [100, 100, 0])
    log.pause()
    for s in stride(from: 165.0, through: 215, by: 5) { log.add(160, at: t(s), run: r) }
    XCTAssertEqual([log.target, log.inRange, log.above], [150, 100, 50])
    log.add(160, at: t(300), run: r)
    XCTAssertEqual(log.target, 150, "a gap is not counted")
  }

  /// Everything said from [from] to [to].
  private func cues(_ r: CardioRun, _ from: Int, _ to: Int, bpm: Double?) -> [(Int, RunCue)] {
    var c = RunCoach()
    return (from...to).compactMap { s in c.hear(r, bpm: bpm, now: t(Double(s))).map { (s, $0) } }
  }

  func testStepsAreAnnouncedWithThreeTapsBefore() {
    let all = cues(ride(), 0, 370, bpm: nil)
    XCTAssertEqual(all.filter { $0.1 != .tick }.map { $0.0 }, [60, 240, 300, 360])
    XCTAssertEqual(all.filter { $0.1 == .tick }.prefix(3).map { $0.0 }, [57, 58, 59])
    XCTAssertEqual(all.last?.1, .done)
  }

  func testTheRangeIsOnlyMentionedWhenItMatters() {
    let high = cues(ride(), 0, 300, bpm: 160).filter { $0.1 == .slower }.map { $0.0 }
    XCTAssertEqual(high, [135, 180, 225], "a minute to settle, 15 s out, then every 45 s; never in the short easy steps")
    XCTAssertEqual(cues(ride(), 0, 239, bpm: 100).filter { $0.1 == .faster }.count, 3)
    XCTAssertTrue(cues(ride(), 0, 239, bpm: 145).allSatisfy { $0.1 != .slower && $0.1 != .faster })
    var paused = ride()
    paused.pause((t0.timeIntervalSince1970 + 10) * 1000)
    XCTAssertTrue(cues(paused, 0, 300, bpm: 180).isEmpty)
  }
}
