import Foundation

/// The cardio part of the snapshot (schema 2): this week, each day's session with its status and three intensity variants, the zones.
/// Written by the phone (`lib/features/watch/domain/watch_cardio.dart`); decoding is forgiving like the rest of the snapshot.
public struct ZoneSpec: Codable, Equatable {
  public var n: Int
  public var low: Int
  public var high: Int
  public init(n: Int, low: Int, high: Int) { self.n = n; self.low = low; self.high = high }
}

public struct StepSpec: Codable, Equatable {
  public var k: String
  public var s: Int
  public var z: Int
  public var l: String
  public var e: Bool?
  public var g: Int?
  public init(k: String, s: Int, z: Int, l: String, e: Bool? = nil, g: Int? = nil) { self.k = k; self.s = s; self.z = z; self.l = l; self.e = e; self.g = g }
}

public struct BlockSpec: Codable, Equatable {
  public var reps: Int
  public var steps: [StepSpec]
  public init(reps: Int = 1, steps: [StepSpec]) { self.reps = reps; self.steps = steps }
  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    reps = try c.decodeIfPresent(Int.self, forKey: .reps) ?? 1
    steps = try c.decodeIfPresent([StepSpec].self, forKey: .steps) ?? []
  }
  enum K: String, CodingKey { case reps, steps }
}

public struct VariantSpec: Codable, Equatable {
  public var id: String
  public var label: String
  public var minutes: Int
  public var loadPct: Int
  public var why: String?
  public var warning: String?
  public var capped: Bool?
  public var bias: Double?
  public var recommended: Bool?
  public var modality: String
  public var type: String
  public var blocks: [BlockSpec]

  public init(id: String, label: String, minutes: Int, loadPct: Int = 0, why: String? = nil, warning: String? = nil, capped: Bool? = nil, bias: Double? = nil, recommended: Bool? = nil, modality: String = "treadmill", type: String = "easy", blocks: [BlockSpec]) {
    self.id = id; self.label = label; self.minutes = minutes; self.loadPct = loadPct; self.why = why; self.warning = warning; self.capped = capped
    self.bias = bias; self.recommended = recommended; self.modality = modality; self.type = type; self.blocks = blocks
  }

  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    id = try c.decode(String.self, forKey: .id)
    label = try c.decodeIfPresent(String.self, forKey: .label) ?? id
    minutes = try c.decodeIfPresent(Int.self, forKey: .minutes) ?? 0
    loadPct = try c.decodeIfPresent(Int.self, forKey: .loadPct) ?? 0
    why = try c.decodeIfPresent(String.self, forKey: .why)
    warning = try c.decodeIfPresent(String.self, forKey: .warning)
    capped = try c.decodeIfPresent(Bool.self, forKey: .capped)
    bias = try c.decodeIfPresent(Double.self, forKey: .bias)
    recommended = try c.decodeIfPresent(Bool.self, forKey: .recommended)
    modality = try c.decodeIfPresent(String.self, forKey: .modality) ?? "treadmill"
    type = try c.decodeIfPresent(String.self, forKey: .type) ?? "easy"
    blocks = try c.decodeIfPresent([BlockSpec].self, forKey: .blocks) ?? []
  }
  enum K: String, CodingKey { case id, label, minutes, loadPct, why, warning, capped, bias, recommended, modality, type, blocks }
}

public struct RecommendedSpec: Codable, Equatable {
  public var variant: String
  public var why: String?
}

public struct CardioSessionSpec: Codable, Equatable {
  public var key: String
  public var title: String
  public var type: String
  public var minutes: Int
  public var hard: Bool
  public var modality: String
  public var why: String
  public var recommended: RecommendedSpec?
  public var variants: [VariantSpec]

  public init(key: String, title: String, type: String = "easy", minutes: Int, hard: Bool = false, modality: String = "treadmill", why: String = "", recommended: RecommendedSpec? = nil, variants: [VariantSpec]) {
    self.key = key; self.title = title; self.type = type; self.minutes = minutes; self.hard = hard; self.modality = modality; self.why = why; self.recommended = recommended; self.variants = variants
  }

  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    key = try c.decode(String.self, forKey: .key)
    title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Cardio"
    type = try c.decodeIfPresent(String.self, forKey: .type) ?? "easy"
    minutes = try c.decodeIfPresent(Int.self, forKey: .minutes) ?? 0
    hard = try c.decodeIfPresent(Bool.self, forKey: .hard) ?? false
    modality = try c.decodeIfPresent(String.self, forKey: .modality) ?? "treadmill"
    why = try c.decodeIfPresent(String.self, forKey: .why) ?? ""
    recommended = try c.decodeIfPresent(RecommendedSpec.self, forKey: .recommended)
    variants = try c.decodeIfPresent([VariantSpec].self, forKey: .variants) ?? []
  }
  enum K: String, CodingKey { case key, title, type, minutes, hard, modality, why, recommended, variants }

  /// The variant to preselect: the phone's recommendation, else Planned.
  public var recommendedVariant: VariantSpec? {
    variants.first { $0.id == recommended?.variant } ?? variants.first { $0.id == "planned" } ?? variants.first
  }
}

public struct CardioDay: Codable, Equatable {
  public var date: String
  public var weekday: Int
  /// planned | done | missed | skipped | moved | rest
  public var status: String
  public var movedTo: String?
  public var session: CardioSessionSpec?

  public init(date: String, weekday: Int, status: String, movedTo: String? = nil, session: CardioSessionSpec? = nil) { self.date = date; self.weekday = weekday; self.status = status; self.movedTo = movedTo; self.session = session }

  public var isOpen: Bool { status == "planned" || status == "missed" }
}

public struct CardioPlanHeader: Codable, Equatable {
  public var title: String
  public var goal: String
  public var week: Int
  public var weeks: Int
  public var phase: String
  public var done: Int
  public var planned: Int
  public var minutes: Int
  public var weekDone: Int
  public var weekPlanned: Int
}

public struct CardioReadiness: Codable, Equatable {
  public var band: String
  public var score: Int?
  public var at: Double?
}

public struct CardioSnapshot: Codable, Equatable {
  public var plan: CardioPlanHeader
  public var today: String
  public var todayKey: String?
  public var maxHr: Int
  public var restingHr: Int
  public var zones: [String: [ZoneSpec]]
  public var machines: [String]
  public var readiness: CardioReadiness?
  public var days: [CardioDay]

  public init(plan: CardioPlanHeader, today: String, todayKey: String? = nil, maxHr: Int = 190, restingHr: Int = 60, zones: [String: [ZoneSpec]] = [:], machines: [String] = [], readiness: CardioReadiness? = nil, days: [CardioDay]) {
    self.plan = plan; self.today = today; self.todayKey = todayKey; self.maxHr = maxHr; self.restingHr = restingHr; self.zones = zones; self.machines = machines; self.readiness = readiness; self.days = days
  }

  /// Sessions that can be done today: today's own and the missed ones (still to do this week).
  public var todaySession: CardioDay? { days.first { $0.date == today && $0.status == "planned" } }
  public var stillToDo: [CardioDay] { days.filter { $0.status == "missed" } }

  /// Zones for a machine: the bike's sit lower.
  public func zones(for modality: String) -> [ZoneSpec] { modality == "bike" ? (zones["bike"] ?? zones["run"] ?? []) : (zones["run"] ?? []) }
  public var readinessDate: Date? { readiness?.at.map { Date(timeIntervalSince1970: $0 / 1000) } }
}
