import Foundation

/// What the Watch sends the phone. Schema in docs/WATCH_SCHEMA.md; the phone side is `lib/features/watch/domain/watch_schema.dart`.
public enum Wire {
  static func ms(_ d: Date) -> Double { (d.timeIntervalSince1970 * 1000).rounded() }

  /// The finished workout, for the phone to merge (idempotent on `uuid`).
  public static func resultJSON(_ s: StrengthSession, endedAt: Date, hkWorkoutUuid: String?, avgHr: Double?, maxHr: Double?, activeKcal: Double?) -> String {
    var exercises: [[String: Any]] = []
    for e in s.exercises {
      let sets = e.sets.compactMap { $0.logged }
      if sets.isEmpty { continue }
      var d: [String: Any] = [
        "routineExerciseId": e.spec.id, "exerciseId": e.spec.exerciseId, "name": e.spec.name,
        "repMin": e.spec.repMin, "repMax": e.spec.repMax, "rest": e.spec.rest, "rir": e.spec.rir,
        "sets": sets.map { l -> [String: Any] in
          var x: [String: Any] = ["warmup": l.warmup, "w": l.weight, "r": l.reps, "drop": l.drop, "at": ms(l.at)]
          if let eff = l.effort { x["effort"] = eff }
          return x
        },
      ]
      if let g = e.spec.superset { d["superset"] = g }
      if let first = e.spec.sets.first { d["sw"] = first.w; d["sr"] = first.r }
      exercises.append(d)
    }
    var j: [String: Any] = [
      "schema": watchSchema, "kind": "strength", "uuid": s.uuid, "routineId": s.routineId, "routineName": s.routineName,
      "startedAt": ms(s.startedAt), "endedAt": ms(endedAt), "exercises": exercises,
    ]
    if let hk = hkWorkoutUuid { j["hkWorkoutUuid"] = hk }
    if let a = avgHr { j["avgHr"] = a }
    if let m = maxHr { j["maxHr"] = m }
    if let k = activeKcal { j["activeKcal"] = k }
    return encode(j)
  }

  /// A workout the person discarded on the Watch: the phone drops anything it has for it.
  public static func discardedJSON(uuid: String) -> String { encode(["schema": watchSchema, "kind": "strength", "uuid": uuid, "discarded": true]) }

  /// The live state for the phone's mirrored view. Complete every time, so a missed message is repaired by the next one.
  public static func liveJSON(_ s: StrengthSession, phase: String, elapsed: Int, hr: Double?, seq: Int, now: Date) -> String {
    var sets: [[String: Any]] = []
    for e in s.exercises.indices {
      for p in s.exercises[e].sets {
        guard let l = p.logged else { continue }
        var x: [String: Any] = ["ex": e, "warmup": l.warmup, "w": l.weight, "r": l.reps]
        if let eff = l.effort { x["effort"] = eff }
        sets.append(x)
      }
    }
    var j: [String: Any] = [
      "schema": watchSchema, "kind": "strength", "uuid": s.uuid, "seq": seq, "phase": phase, "title": s.routineName,
      "startedAt": ms(s.startedAt), "elapsed": elapsed,
      "exercise": ["index": s.cursor.ex, "count": s.exercises.count, "name": s.currentExercise.spec.name, "set": s.setNumber, "of": s.setsTotal],
      "sets": sets,
    ]
    if let hr { j["hr"] = hr }
    if let r = s.rest, r.endsAt > now { j["rest"] = ["endsAt": ms(r.endsAt), "total": r.total] }
    return encode(j)
  }

  static func encode(_ obj: [String: Any]) -> String {
    guard JSONSerialization.isValidJSONObject(obj), let d = try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]), let s = String(data: d, encoding: .utf8) else { return "{}" }
    return s
  }
}
