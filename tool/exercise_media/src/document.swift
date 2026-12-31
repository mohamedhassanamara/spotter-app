import Foundation
import simd

/// What is wrong with a document, in words the person who wrote it can use.
struct Problem: Error, CustomStringConvertible { let description: String; init(_ s: String) { description = s } }

/// The part of YAML the documents use: `key: value`, indented groups, `- item` and `[a, b]` lists, `#` comments.
indirect enum Node {
  case text(String, line: Int), list([String], line: Int), group([(key: String, node: Node, line: Int)], line: Int)
  var line: Int { switch self { case .text(_, let l), .list(_, let l), .group(_, let l): l } }

  /// `first` is the line of the file where this document starts.
  static func parse(_ source: String, first: Int = 0) throws -> Node {
    var lines: [(indent: Int, text: String, n: Int)] = []
    for (at, raw) in source.components(separatedBy: .newlines)
      .enumerated() {
      let i = at + first
      if raw.contains("\t") { throw Problem("line \(i + 1): use spaces, not tabs") }
      var s = raw
      if let c = s.range(of: #"(^|\s)#.*$"#, options: .regularExpression) { s.removeSubrange(c) }
      let t = s.trimmingCharacters(in: .whitespaces)
      if !t.isEmpty { lines.append((s.prefix { $0 == " " }.count, t, i + 1)) }
    }
    var at = 0
    func plain(_ s: String) -> String { let t = s.trimmingCharacters(in: .whitespaces); return t.count > 1 && (t.first == "\"" && t.last == "\"" || t.first == "'" && t.last == "'") ? String(t.dropFirst().dropLast()) : t }
    /// Splits at the commas that are not inside quotes.
    func commas(_ s: String) -> [String] {
      var out = [""], quote: Character?
      for c in s { if let q = quote { if c == q { quote = nil } } else if c == "\"" { quote = c } else if c == "," { out.append(""); continue }; out[out.count - 1].append(c) }
      return out.map(plain).filter { !$0.isEmpty }
    }
    func block(_ indent: Int) throws -> Node {
      let first = lines[at].n
      if lines[at].text.hasPrefix("- ") {
        var out: [String] = []
        while at < lines.count, lines[at].indent == indent, lines[at].text.hasPrefix("- ") { out.append(plain(String(lines[at].text.dropFirst(2)))); at += 1 }
        return .list(out, line: first)
      }
      var out: [(key: String, node: Node, line: Int)] = []
      while at < lines.count, lines[at].indent == indent {
        let l = lines[at]
        guard let c = l.text.firstIndex(of: ":") else { throw Problem("line \(l.n): expected \"name: value\", found \"\(l.text)\"") }
        let key = l.text[..<c].trimmingCharacters(in: .whitespaces).lowercased(), rest = l.text[l.text.index(after: c)...].trimmingCharacters(in: .whitespaces)
        if out.contains(where: { $0.key == key }) { throw Problem("line \(l.n): \"\(key)\" is there twice") }
        at += 1
        if rest.hasPrefix("[") {
          guard rest.hasSuffix("]") else { throw Problem("line \(l.n): the list has no closing ]") }
          out.append((key, .list(commas(String(rest.dropFirst().dropLast())), line: l.n), l.n))
        } else if !rest.isEmpty { out.append((key, .text(plain(rest), line: l.n), l.n))
        } else if at < lines.count, lines[at].indent > indent { out.append((key, try block(lines[at].indent), l.n))
        } else { throw Problem("line \(l.n): \"\(key)\" is empty: fill it in or remove the line") }
      }
      if at < lines.count, lines[at].indent > indent { throw Problem("line \(lines[at].n): too many spaces in front") }
      return .group(out, line: first)
    }
    guard !lines.isEmpty else { throw Problem("the document is empty") }
    let top = try block(lines[0].indent)
    if at < lines.count { throw Problem("line \(lines[at].n): the spaces in front don't match the lines above") }
    return top
  }
}

/// Reads one group and complains about everything it does not know: a typing mistake must not pass in silence.
final class Fields {
  private var left: [String: Node] = [:]
  let name: String, line: Int
  private var known: [String] = []
  init(_ node: Node?, _ name: String) throws {
    self.name = name; line = node?.line ?? 0
    guard let node else { return }
    guard case .group(let all, _) = node else { throw Problem("line \(node.line): \(name) needs lines of its own below it") }
    for e in all { left[e.key] = e.node }
  }
  func has(_ k: String) -> Bool { known.append(k); return left[k] != nil }
  func isWord(_ k: String, _ w: String) -> Bool { if case .text(let s, _)? = left[k], s.lowercased() == w { left[k] = nil; known.append(k); return true }; return false }
  func isNumber(_ k: String) -> Bool { if case .text(let s, _)? = left[k] { return Float(s) != nil }; return false }
  /// The same lines, to be read a second time: both sides of the body share them.
  func copy() -> Fields { let c = try! Fields(nil, name); c.left = left; return c }
  func take(_ k: String) -> Node? { known.append(k); return left.removeValue(forKey: k) }
  func text(_ k: String) throws -> String? {
    guard let n = take(k) else { return nil }
    guard case .text(let s, _) = n else { throw Problem("line \(n.line): \"\(k)\" takes one value") }
    return s
  }
  func number(_ k: String, _ range: ClosedRange<Float>, _ standard: Float) throws -> Float {
    let line = left[k]?.line ?? 0
    guard let s = try text(k) else { return standard }
    guard let v = Float(s.replacingOccurrences(of: "°", with: "").trimmingCharacters(in: .whitespaces)) else { throw Problem("line \(line): \"\(k)\" must be a number, not \"\(s)\"") }
    guard range.contains(v) else { throw Problem("line \(line): \"\(k): \(s)\" is outside \(Int(range.lowerBound)) to \(Int(range.upperBound))") }
    return v
  }
  func choice<T>(_ k: String, _ options: [(String, T)], _ standard: T) throws -> T {
    let line = left[k]?.line ?? 0
    guard let s = try text(k)?.lowercased() else { return standard }
    guard let o = options.first(where: { $0.0 == s }) else { throw Problem("line \(line): \"\(k): \(s)\" is not one of: \(options.map { $0.0 }.joined(separator: ", "))") }
    return o.1
  }
  func list(_ k: String) throws -> [String] {
    guard let n = take(k) else { return [] }
    switch n { case .list(let l, _): return l; case .text(let s, _): return [s]; case .group: throw Problem("line \(n.line): \"\(k)\" takes a list") }
  }
  func done() throws {
    if let e = left.min(by: { $0.value.line < $1.value.line }) { throw Problem("line \(e.value.line): \(name) has no \"\(e.key)\". It knows: \(known.reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }.joined(separator: ", "))") }
  }
}

let muscleNames = ["biceps", "triceps", "forearms", "quadriceps", "hamstrings", "glutes", "calves", "adductors", "abductors", "abdominals", "obliques", "front_delt", "middle_delt", "rear_delt", "upper_chest", "lower_chest", "lats", "upper_back", "traps", "lower_back"]
private let muscleGroups = ["chest": ["upper_chest", "lower_chest"], "shoulders": ["front_delt", "middle_delt", "rear_delt"], "back": ["lats", "upper_back"], "abs": ["abdominals"], "quads": ["quadriceps"]]

/// Words for a direction, as seen by the lifter: out is away from the middle, up is to the head.
private let ways: [String: V3] = ["out": right, "in": -right, "up": up, "down": -up, "forward": forward, "back": -forward]
private func way(_ f: Fields, _ k: String, _ standard: V3) throws -> V3 {
  guard let s = try f.text(k) else { return standard }
  var v = V3(0, 0, 0)
  for w in s.lowercased().components(separatedBy: CharacterSet(charactersIn: "- ")).filter({ !$0.isEmpty }) {
    guard let d = ways[w] else { throw Problem("\(f.name): \"\(k): \(s)\" is not made of: out, in, up, down, forward, back (or two of them, like down-out)") }
    v += d
  }
  guard simd_length(v) > 0.1 else { throw Problem("\(f.name): \"\(k): \(s)\" cancels itself out") }
  return v.unit
}

/// Where a hand is when the angles of the arm don't say it.
enum Spot: String, CaseIterable { case free, hips = "on hips", head = "behind head", chest = "on chest", shoulders = "on shoulders", knees = "on knees", back = "behind back", thigh = "on thigh", floor = "on floor", bench = "on bench" }

struct Arm {
  var raise: Float = 6, side: Float = 90, elbows: Float = 10, shrug: Float = 0, wrist: Float = 0, tilt: Float = 0, up: Float = 0, open = false, point = V3(0, 0, -1), palms = V3(-1, 0, 0), spot = Spot.free
  mutating func read(_ f: Fields) throws {
    raise = try f.number("arms raised", -90...200, raise); side = try f.number("arms to the side", -60...180, side)
    elbows = try f.number("elbows bent", 0...155, elbows); shrug = try f.number("shoulders lifted", -20...30, shrug); wrist = try f.number("wrists bent", -80...80, wrist); tilt = try f.number("wrists tilted", -45...45, tilt)
    up = try f.number("hand up", -100...100, up * 90) / 90; open = try f.choice("fingers", [("open", true), ("closed", false)], open)
    point = try way(f, "elbows point", point); palms = try way(f, "palms face", palms)
    spot = try f.choice("hands", Spot.allCases.map { ($0.rawValue, $0) }, spot)
  }
}
struct Leg {
  /// `hips` nil: the foot stands on something. Otherwise the leg is in the air and the angles say where.
  var hips: Float?, knees: Float = 4, side: Float = 0, out: Float = 0, heels: Float = 0, lift: Float = 0, toes: Float?, foot = V3.zero, moved = false
  mutating func read(_ f: Fields) throws {
    if f.has("hips bent") { hips = f.isWord("hips bent", "no") ? nil : try f.number("hips bent", -60...175, 0) }
    knees = try f.number("knees", 0...155, knees); side = try f.number("legs to the side", -45...100, side); out = try f.number("knees out", -80...90, out); heels = try f.number("heels up", -35...60, heels); lift = try f.number("toes up", 0...45, lift)
    if f.has("toes pointed") { toes = try f.number("toes pointed", -40...80, 0) }
    for (k, i) in [("foot out", 0), ("foot up", 1), ("foot forward", 2)] where f.has(k) { foot[i] = try f.number(k, -160...160, 0) / 90; moved = true }
  }
}

/// One moment of the movement.
struct Position {
  var lean: Float = 0, round: Float = 0, twist: Float = 0, bend: Float = 0, nod: Float = 0, tilt: Float = 0, height: Float?, shift: Float = 0, jump: Float = 0, slide = false, grip: Float?
  /// The hips forward of where they would be, the whole body turned and moved, the ball away from the hands.
  var push: Float = 0, turned: Float = 0, moved = V3.zero, thrown = V3.zero, ballOnFloor: Float?
  var arms = [Arm(), Arm()], legs = [Leg(), Leg()]   // left, right

  init() {}
  /// What a position does not mention stays as it is in the one before.
  init(_ node: Node?, _ name: String, from: Position) throws {
    let f = try Fields(node, name); self = from
    lean = try f.number("lean", -180...180, lean); round = try f.number("back rounded", -70...90, round); twist = try f.number("twist", -90...90, twist); bend = try f.number("side bend", -60...60, bend)
    nod = try f.number("head bent", -60...60, nod); tilt = try f.number("head to the side", -50...50, tilt)
    if f.has("hips height") { height = try f.number("hips height", 5...150, 0) / 90 }
    shift = try f.number("hips to the left", -60...60, shift * 90) / 90; jump = try f.number("jump", 0...100, jump * 90) / 90
    if f.has("grip width") { grip = try f.number("grip width", -3...3.2, 1) }
    push = try f.number("hips forward", -90...90, push * 90) / 90; turned = try f.number("turned", -180...180, turned)
    for (k, i) in [("moved left", 0), ("moved up", 1), ("moved forward", 2)] where f.has(k) { moved[i] = try f.number(k, -250...250, 0) / 90 }
    for (k, i) in [("ball up", 1), ("ball forward", 2)] where f.has(k) { thrown[i] = try f.number(k, -250...250, 0) / 90 }
    ballOnFloor = f.has("ball on floor") ? try f.number("ball on floor", -200...200, 0) / 90 : nil
    slide = try f.choice("hands move", [("yes", true), ("no", false)], slide)
    for s in 0..<2 { try arms[s].read(s == 0 ? f.copy() : f); try legs[s].read(s == 0 ? f.copy() : f) }
    for (s, k) in ["left", "right"].enumerated() where f.has(k) { let one = try Fields(f.take(k), "\(name), \(k)"); try arms[s].read(one); try legs[s].read(one); try one.done() }
    _ = f.take("left"); _ = f.take("right"); try f.done()
  }

  static func between(_ a: Position, _ b: Position, _ t: Float) -> Position {
    if t <= 0 { return a }; if t >= 1 { return b }
    var o = a; o.lean = mix(a.lean, b.lean, t); o.round = mix(a.round, b.round, t); o.twist = mix(a.twist, b.twist, t); o.bend = mix(a.bend, b.bend, t); o.nod = mix(a.nod, b.nod, t); o.tilt = mix(a.tilt, b.tilt, t)
    if let x = a.height, let y = b.height { o.height = mix(x, y, t) }
    if let x = a.grip ?? b.grip, let y = b.grip { o.grip = mix(x, y, t) }
    o.shift = mix(a.shift, b.shift, t); o.jump = mix(a.jump, b.jump, t); o.push = mix(a.push, b.push, t); o.turned = mix(a.turned, b.turned, t); o.moved = mix(a.moved, b.moved, t); o.thrown = mix(a.thrown, b.thrown, t); if t >= 0.5 { o.ballOnFloor = b.ballOnFloor }; o.slide = b.slide
    for s in 0..<2 {
      let p = a.arms[s], q = b.arms[s], l = a.legs[s], k = b.legs[s]
      o.arms[s] = Arm(raise: mix(p.raise, q.raise, t), side: mix(p.side, q.side, t), elbows: mix(p.elbows, q.elbows, t), shrug: mix(p.shrug, q.shrug, t), wrist: mix(p.wrist, q.wrist, t), tilt: mix(p.tilt, q.tilt, t), up: mix(p.up, q.up, t), open: t < 0.5 ? p.open : q.open, point: mix(p.point, q.point, t), palms: mix(p.palms, q.palms, t), spot: t < 0.5 ? p.spot : q.spot)
      // A foot on its way up from the floor: a standing leg is a leg in the air that happens to touch it.
      var m = l; if l.hips != nil || k.hips != nil { m.hips = mix(l.hips ?? l.knees * 0.45, k.hips ?? k.knees * 0.45, t) }
      m.knees = mix(l.knees, k.knees, t); m.side = mix(l.side, k.side, t); m.out = mix(l.out, k.out, t); m.heels = mix(l.heels, k.heels, t); m.lift = mix(l.lift, k.lift, t); m.foot = mix(l.foot, k.foot, t); m.moved = l.moved || k.moved
      if let x = l.toes ?? (k.toes == nil ? nil : 0), let y = k.toes ?? (l.toes == nil ? nil : 0) { m.toes = mix(x, y, t) }
      o.legs[s] = m
    }
    return o
  }
}

enum Body: String, CaseIterable {
  case standing, kneeling, oneKnee = "one knee down", seated, lying, faceDown = "face down", side = "on the side", sidePlank = "side plank", bridge, handsFeet = "hands and feet", handsKnees = "hands and knees",
       hanging, dips, upsideDown = "upside down", flag, hipPad = "hips on pad"
}
enum Place: String, CaseIterable { case floor, bench, ball, box, seat = "machine seat", rowSeat = "row seat", bike, halfBall = "half ball", roller = "foam roller", bigBall = "medicine ball", weight = "dumbbell", board = "balance board"
  /// How high its top is.
  var height: Float { switch self { case .floor: 0; case .bench, .box, .seat: 0.5; case .ball: 0.66; case .rowSeat: 0.36; case .bike: 1.0; case .halfBall: 0.26; case .board: 0.155; case .roller, .weight: 0.16; case .bigBall: 0.30 } }
}
enum Item: String, CaseIterable {
  case none, dumbbells, dumbbell, kettlebells, kettlebell, barbell, ezBar = "ez bar", trapBar = "trap bar", smith = "smith machine", landmine, plate, plates, medicineBall = "medicine ball", cable, band = "bands", machine,
       wheel = "ab wheel", stick, towel, ropes = "battle ropes", hammer = "sledgehammer", tire, straps, rings, tricepsBar = "triceps bar", barbells, wristRoller = "wrist roller", rope = "climbing rope", pole, cambered = "cambered bar", bigBall = "stability ball"
  /// Two hands on one long thing: their distance is `grip width`.
  var isBar: Bool { [.barbell, .ezBar, .smith, .stick, .wheel, .towel, .tire, .tricepsBar, .wristRoller, .cambered].contains(self) }
  /// Upright, with one hand above the other.
  var upright: Bool { self == .rope || self == .pole }
  /// One thing between two hands.
  var isShared: Bool { [.dumbbell, .kettlebell, .plate, .medicineBall, .hammer, .landmine, .bigBall].contains(self) }
}
enum Hands: String, CaseIterable { case both = "both hands", left = "left hand", right = "right hand" }
enum BarOn: String, CaseIterable { case hands, back = "upper back", front = "front shoulders", hips, elbows = "inside elbows", thighs, feet, between = "between legs" }
enum From: String, CaseIterable { case front, behind, left, right, sides = "both sides", feet = "under feet", above, frontLeft = "front left", frontRight = "front right", bench = "under bench" }
enum Handle: String, CaseIterable { case single, bar = "straight bar", ez = "ez bar", rope, close = "close grip", lat = "wide bar", ankle, waist, knees = "around knees", ankles = "around ankles", across = "across back", foot = "around foot", none = "hands only" }
enum Moves: String, CaseIterable { case none, hands, feet, shins, heels, kneesOut = "outside knees", kneesIn = "inside knees", shoulders, chest, upperArms = "upper arms", knees, thighs, hips }
enum Extra: String, CaseIterable { case wallBehind = "wall behind", wallFront = "wall in front", preacher = "preacher pad", treadmill, stairs, elliptical, rail = "hand rail", ankles = "ankle pad", chestPad = "chest pad", belt = "weight on belt", lap = "weight on lap", onBack = "weight on back", onHips = "weight on hips", betweenFeet = "dumbbell between feet", blaster = "arm blaster",
       ballBehind = "ball behind", kneeBall = "small ball between knees", ankleBall = "small ball between ankles", rollerThighs = "roller under thighs", rollerCalves = "roller under calves", rollerAnkles = "roller under ankles", bandBack = "band from knees", benches = "two benches",
       fists, footPlates = "foot plates", squatStand = "squat stand", rack = "rack with pins", headBench = "bench under head", armBench = "bench under arm", topFoot = "top foot on bench", slider = "sliding disc", waistBand = "band around waist",
       bellOnFloor = "kettlebell on floor", twoSteps = "two steps", wallSide = "wall at the side", partnerTowel = "partner holds towel", slings = "arm slings", tireOnFloor = "tire on floor", rollerKnees = "roller behind knees", legsOnly = "bench under legs only", chestOnly = "bench under chest only",
       cupped = "hands under the weight", thighPad = "thigh pad", onChest = "weight on chest", calfStrap = "strap behind calves", lowBar = "low bar", cage = "pull-up cage", staircase }
/// Machines that are drawn as what they are, not from how the handles move.
enum Special: String, CaseIterable { case pendulum = "pendulum squat", lyingSled = "lying sled", rotaryCalf = "rotary calf", donkey = "donkey calf raise", kneelingCurl = "kneeling leg curl", reverseHyper = "reverse hyper", torso = "rotary torso", armBike = "arm bike", pullover, chestPress = "standing chest press", shrug, gluteHam = "glute ham", kneelingPulldown = "kneeling on pulldown", ski = "ski ergometer", gripper = "hand gripper", levers = "loaded levers"
  var gripped: Bool { [.reverseHyper, .torso, .armBike, .pullover, .chestPress, .ski, .levers].contains(self) }
}
struct View { var yaw: Float, pitch: Float }

struct Exercise {
  var name: String, id: String, others: [String], isNew: Bool
  var body: Body, on: Place, bench: Float?, padAngle: Float, faceUp: Bool, forearms: Bool, rightDown: Bool
  var item: Item, hands: Hands, size: Float, barOn: BarOn, grip: Float, stance: Float, toesOut: Float, bottomsUp: Bool
  var from: From, height: Float, distance: Float, handle: Handle, moves: Moves, pivot: From?, extras: Set<Extra>
  var handsHeight: Float?, feetHeight: Float, handsOn: Place, feetOn: Place
  var main: Set<Int>, helping: Set<Int>, video: View, pictures: View, thumbnail: Int
  /// The hand (0 left, 1 right) that is shown large in a corner, from where, and whether the picture for lists is that one.
  var closeUp: (hand: Int, view: View)?, smallCloseUp = false
  var positions: [Position], around: Bool, steps: [String], handsStay: Bool, feetStay: Bool, special: Special?, crossed: Bool, seat: Float?, spread: Bool
  /// Someone who helps: where they stand, which way they look, and what they do.
  var partner: (at: V3, turn: Float, does: Node)?

  func at(_ t: Float) -> Position { let i = min(Int(t), positions.count - 1); return i + 1 < positions.count ? .between(positions[i], positions[i + 1], t - Float(i)) : positions[i] }
  /// The drawings of the exercise: with only a start and an end, the way between them is the third.
  var moments: [Float] { positions.count == 2 ? [0, 0.5, 1] : positions.indices.map { Float($0) } }
  var last: Float { Float(positions.count - 1) }
  func hands(_ s: Int) -> Bool { hands == .both || (hands == .left) == (s == 0) }
  var barAngleFree: Bool { hands != .both }

  init(_ node: Node) throws {
    let f = try Fields(node, "the document")
    if let w = try f.text("waiting for") { throw Problem("it still says \"waiting for: \(w)\". Describe it with the words of the template and take that line out") }
    guard let i = try f.text("id") else { throw Problem("the document has no \"id\"") }
    // It becomes a folder's name.
    guard i.range(of: "^[A-Za-z0-9_-]+$", options: .regularExpression) != nil else { throw Problem("\"id: \(i)\" may only have letters, numbers, - and _") }
    guard let n = try f.text("name") else { throw Problem("the document has no \"name\"") }
    id = i; name = n; others = try f.list("other names").filter { $0.lowercased() != n.lowercased() }
    isNew = try f.choice("new exercise", [("yes", true), ("no", false)], false)

    func all<T: RawRepresentable & CaseIterable>(_ t: T.Type) -> [(String, T)] where T.RawValue == String { T.allCases.map { ($0.rawValue, $0) } }
    body = try f.choice("body", all(Body.self), .standing)
    let angled = f.has("bench angle"), standard: Place = [.lying, .seated].contains(body) ? .bench : .floor
    on = try f.choice("on", all(Place.self), standard)
    let a = try f.number("bench angle", -45...90, body == .seated ? 80 : 0)
    if angled, on != .bench && on != .seat || ![.seated, .lying, .faceDown, .bridge, .side].contains(body) { throw Problem("\"bench angle\" is for body: seated, lying, face down or on the side, with on: bench or machine seat") }
    bench = (on == .bench || on == .seat) && (body == .lying || body == .faceDown || (body == .side && angled) || (body == .seated && (angled || on == .seat))) ? a : nil
    if body == .seated, on == .bench, !angled { bench = 80 }
    if try f.choice("back rest", [("yes", true), ("no", false)], true) == false { bench = body == .seated ? nil : bench }
    seat = f.has("seat height") ? try f.number("seat height", 5...150, 0) / 90 : nil
    padAngle = try f.number("pad angle", 0...90, 45); faceUp = try f.choice("facing", [("floor", false), ("ceiling", true)], false)
    forearms = try f.choice("rests on", [("hands", false), ("forearms", true)], body == .sidePlank); rightDown = try f.choice("lower side", [("right", true), ("left", false)], true)
    func high(_ k: String) throws -> (Place, Float?) {
      guard f.has(k) else { return (.floor, nil) }
      if f.isNumber(k) { let v = try f.number(k, 0...200, 0) / 90; return (.box, v) }
      let p = try f.choice(k, all(Place.self), .floor); return (p, p.height)
    }
    (handsOn, handsHeight) = try high("hands on"); let g = try high("feet on"); feetOn = g.0; feetHeight = g.1 ?? (body == .standing ? on == .halfBall ? 0.25 : on == .board ? 0.155 : 0 : 0)

    item = try f.choice("equipment", all(Item.self) + [("band", .band), ("cables", .cable)], .none)
    hands = try f.choice("held with", all(Hands.self), .both); bottomsUp = try f.choice("bottoms up", [("yes", true), ("no", false)], false)
    size = try f.choice("weight size", [("small", 0.8), ("medium", 1), ("large", 1.2)], 1)
    barOn = try f.choice("bar rests on", all(BarOn.self), .hands)
    if barOn != .hands, !item.isBar { throw Problem("\"bar rests on\" needs equipment: barbell, ez bar, smith machine or stick") }
    let wide: Float = switch item { case .ezBar: 0.9; case .wheel: 0.55; default: [.handsFeet, .handsKnees].contains(body) ? 1.2 : [.dips, .upsideDown].contains(body) ? 1.15 : 1.5 }
    let gripGiven = f.has("grip width"); spread = gripGiven; grip = try f.number("grip width", 0.1...2.6, wide)
    stance = try f.number("feet width", 0...3.5, [.seated, .lying].contains(body) && on != .floor ? 1.15 : 0.65); toesOut = try f.number("toes out", -30...70, 12)

    from = try f.choice("pulls from", all(From.self), item == .band ? .feet : .front)
    height = try f.choice("pulls from height", [("floor", 0.06), ("low", 0.15), ("middle", 1.15), ("chest", 1.45), ("high", 2.3)], 1.15)
    distance = try f.number("distance", 10...250, 65) / 90
    handle = try f.choice("handle", all(Handle.self), .single)
    if item == .cable, !gripGiven { grip = switch handle { case .close: 0.25; case .rope: 0.3; case .lat: 2; case .ez: 0.9; default: 1.3 } }
    moves = try f.choice("machine moves", all(Moves.self), .none); if moves != .none, item != .machine { throw Problem("\"machine moves\" needs equipment: machine") }
    special = f.has("machine") ? try f.choice("machine", all(Special.self), .shrug) : nil; if special != nil, item != .machine { throw Problem("\"machine\" needs equipment: machine") }
    crossed = try f.choice("cables cross", [("yes", true), ("no", false)], false)
    pivot = f.has("machine turns at") ? try f.choice("machine turns at", all(From.self), .behind) : nil
    extras = Set(try f.list("also show").map { w in guard let e = Extra(rawValue: w.lowercased()) else { throw Problem("also show: \"\(w)\" is not one of: \(Extra.allCases.map { $0.rawValue }.joined(separator: ", "))") }; return e })

    let m = try Fields(f.take("muscles"), "muscles")
    func muscles(_ k: String) throws -> Set<Int> {
      var out = Set<Int>()
      for s in try m.list(k) {
        let key = s.lowercased().replacingOccurrences(of: " ", with: "_").replacingOccurrences(of: "delts", with: "delt")
        for one in muscleGroups[key] ?? [key] {
          guard let i = muscleNames.firstIndex(of: one) else { throw Problem("muscles: \"\(s)\" is not one of: \((muscleNames + muscleGroups.keys.sorted()).joined(separator: ", ").replacingOccurrences(of: "_", with: " "))") }
          out.insert(i)
        }
      }
      return out
    }
    main = try muscles("main"); helping = try muscles("helping").subtracting(main); try m.done()
    if main.isEmpty { throw Problem("muscles: \"main\" needs at least one muscle") }

    let sides: [(String, Float)] = [("front", 0), ("front right", -40), ("right", -90), ("back right", -140), ("back", 180), ("back left", 140), ("left", 90), ("front left", 40)]
    let c = try Fields(f.take("camera"), "camera"), benched = body == .lying && on == .bench
    let yaw: Float = switch body { case .standing, .side: 0; case .lying: on == .bench ? 180 : 90; case .hanging, .upsideDown: 40; case .dips: 40; default: 90 }
    pictures = View(yaw: try c.choice(c.has("from") ? "from" : "pictures from", sides, yaw), pitch: try c.number(c.has("height") ? "height" : "pictures height", -10...70, benched ? 0 : 4))
    let film = c.has("muscles from") ? "muscles from" : "video from", tall = c.has("muscles height") ? "muscles height" : "video height"
    video = View(yaw: try c.choice(film, sides, benched ? 140 : pictures.yaw == 0 ? 40 : pictures.yaw), pitch: try c.number(tall, -10...70, body == .lying ? 24 : 10))
    let small = c.has("small picture shows") ? try c.text("small picture shows")! : "end"
    if let h: Int = try c.choice("close up", [("left hand", 0), ("right hand", 1), ("no", nil)], nil) {
      closeUp = (h, View(yaw: try c.choice("close up from", sides, h == 0 ? 75 : -75), pitch: try c.number("close up height", -10...70, 8)))
    }
    try c.done()
    handsStay = try f.choice("hands stay", [("yes", true), ("no", false)], false)
    feetStay = try f.choice("feet stay", [("yes", true), ("no", false)], false)
    if let n = f.take("partner") {
      let p = try Fields(n, "partner"), at = V3(try p.number("left", -250...250, 0), 0, try p.number("forward", -250...250, 0)) / 90, turn = try p.number("turned", -180...180, 180)
      guard let s = p.take("start"), let e = p.take("end") else { throw Problem("partner needs a \"start\" and an \"end\"") }; let stands = p.take("body"); try p.done()
      func word(_ s: String) -> Node { .text(s, line: n.line) }
      partner = (at, turn, .group([("id", word("partner"), n.line), ("name", word("Partner"), n.line), ("muscles", .group([("main", word("abdominals"), n.line)], line: n.line), n.line), ("start", s, n.line), ("end", e, n.line)] + (stands.map { [("body", $0, n.line)] } ?? []), line: n.line))
    }
    around = try f.choice("movement", [("there and back", false), ("around", true)], false)
    if let t = f.take("tempo") { _ = t }   // from when there were videos

    var first = Position()
    if body != .standing { first.legs[0].knees = [.seated, .lying, .bridge].contains(body) ? 85 : [.kneeling, .oneKnee].contains(body) ? 90 : 0; if body == .handsKnees { first.legs[0].hips = 85 } ; first.legs[1] = first.legs[0] }
    if bench.map({ $0 < -3 }) ?? false { for s in 0..<2 { first.legs[s].hips = 25; first.legs[s].knees = 80 } }
    if body == .side { let s = rightDown ? 1 : 0; first.arms[s].raise = 95; first.arms[s].side = 0 }
    if [.handsFeet, .handsKnees, .bridge].contains(body), item == .none || body != .bridge { for s in 0..<2 { first.arms[s].raise = body == .bridge ? 20 : 80; first.arms[s].side = body == .bridge ? 90 : 10; first.arms[s].point = V3(0.5, -1, 0) } }
    if body == .hanging || body == .upsideDown { for s in 0..<2 { first.arms[s].raise = 170; first.arms[s].point = V3(1, -1, 0).unit; first.arms[s].palms = V3(0, 0, 1) } }

    if let p = f.take("positions") {
      guard case .group(let g, _) = p, g.count > 1, g.count < 9 else { throw Problem("line \(p.line): \"positions\" needs 2 to 8 positions, named 1, 2, 3 …") }
      positions = []
      for (i, e) in g.enumerated() { guard e.key == "\(i + 1)" else { throw Problem("line \(e.line): expected position \(i + 1), found \"\(e.key)\"") }; positions.append(try Position(e.node, "position \(i + 1)", from: positions.last ?? first)) }
    } else {
      guard let s = f.take("start"), let e = f.take("end") else { throw Problem("the document needs both a \"start\" and an \"end\" (or \"positions\")") }
      positions = [try Position(s, "start", from: first)]
      if let m = f.take("middle") { positions.append(try Position(m, "middle", from: positions[0])) }
      positions.append(try Position(e, "end", from: positions.last!))
    }
    switch small { case "start": thumbnail = 0; case "end": thumbnail = positions.count - 1; case "middle": thumbnail = positions.count / 2
    case "close up": guard closeUp != nil else { throw Problem("camera: \"small picture shows: close up\" needs a \"close up: left hand\" or \"right hand\"") }; smallCloseUp = true; thumbnail = positions.count - 1
    default: guard let k = Int(small), k > 0, k <= positions.count else { throw Problem("camera: \"small picture shows: \(small)\" is not start, middle, end or the number of a position") }; thumbnail = k - 1 }
    steps = try f.list("steps"); try f.done()
  }
}
