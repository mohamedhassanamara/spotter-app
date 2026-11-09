import Foundation

/// The snapshot the phone sends (schema in docs/WATCH_SCHEMA.md). Decoding is forgiving: unknown keys are ignored, missing optional keys
/// have defaults, and a snapshot with a newer `schema` than this build knows is refused by `Snapshot.decode` (the old one stays in use).
public let watchSchema = 1

public struct WatchSettings: Codable, Equatable {
  public var units: String
  public var haptics: Bool
  public init(units: String = "kg", haptics: Bool = true) { self.units = units; self.haptics = haptics }
  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    units = try c.decodeIfPresent(String.self, forKey: .units) ?? "kg"
    haptics = try c.decodeIfPresent(Bool.self, forKey: .haptics) ?? true
  }
  enum K: String, CodingKey { case units, haptics }
}

public struct GridSpec: Codable, Equatable {
  public var values: [Double]
  public var max: Double?
  public init(values: [Double], max: Double? = nil) { self.values = values; self.max = max }
}

public struct SetSpec: Codable, Equatable {
  public var w: Double
  public var r: Int
  public var min: Int?
  public var max: Int?
  public var rir: Int?
  public init(w: Double, r: Int, min: Int? = nil, max: Int? = nil, rir: Int? = nil) { self.w = w; self.r = r; self.min = min; self.max = max; self.rir = rir }
}

public struct PrevSet: Codable, Equatable {
  public var w: Double
  public var r: Int
  public var rpe: Double?
  public init(w: Double, r: Int, rpe: Double? = nil) { self.w = w; self.r = r; self.rpe = rpe }
}

public struct ExerciseSpec: Codable, Equatable {
  public var id: Int
  public var exerciseId: String
  public var name: String
  public var loadType: String
  public var grid: GridSpec
  public var repMin: Int
  public var repMax: Int
  public var rest: Int
  public var rir: Int
  public var superset: Int?
  public var headline: String
  public var rampUp: Bool
  public var warmups: [SetSpec]
  public var sets: [SetSpec]
  public var prev: [PrevSet]

  public init(id: Int, exerciseId: String, name: String, loadType: String = "other", grid: GridSpec = GridSpec(values: []), repMin: Int = 6, repMax: Int = 10, rest: Int = 90, rir: Int = 2, superset: Int? = nil, headline: String = "", rampUp: Bool = false, warmups: [SetSpec] = [], sets: [SetSpec] = [], prev: [PrevSet] = []) {
    self.id = id; self.exerciseId = exerciseId; self.name = name; self.loadType = loadType; self.grid = grid; self.repMin = repMin; self.repMax = repMax
    self.rest = rest; self.rir = rir; self.superset = superset; self.headline = headline; self.rampUp = rampUp; self.warmups = warmups; self.sets = sets; self.prev = prev
  }

  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    id = try c.decode(Int.self, forKey: .id)
    exerciseId = try c.decode(String.self, forKey: .exerciseId)
    name = try c.decode(String.self, forKey: .name)
    loadType = try c.decodeIfPresent(String.self, forKey: .loadType) ?? "other"
    grid = try c.decodeIfPresent(GridSpec.self, forKey: .grid) ?? GridSpec(values: [])
    repMin = try c.decodeIfPresent(Int.self, forKey: .repMin) ?? 6
    repMax = try c.decodeIfPresent(Int.self, forKey: .repMax) ?? 10
    rest = try c.decodeIfPresent(Int.self, forKey: .rest) ?? 90
    rir = try c.decodeIfPresent(Int.self, forKey: .rir) ?? 2
    superset = try c.decodeIfPresent(Int.self, forKey: .superset)
    headline = try c.decodeIfPresent(String.self, forKey: .headline) ?? ""
    rampUp = try c.decodeIfPresent(Bool.self, forKey: .rampUp) ?? false
    warmups = try c.decodeIfPresent([SetSpec].self, forKey: .warmups) ?? []
    sets = try c.decodeIfPresent([SetSpec].self, forKey: .sets) ?? []
    prev = try c.decodeIfPresent([PrevSet].self, forKey: .prev) ?? []
  }
  enum K: String, CodingKey { case id, exerciseId, name, loadType, grid, repMin, repMax, rest, rir, superset, headline, rampUp, warmups, sets, prev }
}

public struct RoutineSpec: Codable, Equatable {
  public var id: Int
  public var name: String
  public var order: Int
  public var day: String?
  public var exercises: [ExerciseSpec]
  public init(id: Int, name: String, order: Int = 0, day: String? = nil, exercises: [ExerciseSpec]) { self.id = id; self.name = name; self.order = order; self.day = day; self.exercises = exercises }
}

public struct StrengthSnapshot: Codable, Equatable {
  public var nextRoutineId: Int?
  public var routines: [RoutineSpec]
  public init(nextRoutineId: Int? = nil, routines: [RoutineSpec] = []) { self.nextRoutineId = nextRoutineId; self.routines = routines }
  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    nextRoutineId = try c.decodeIfPresent(Int.self, forKey: .nextRoutineId)
    routines = try c.decodeIfPresent([RoutineSpec].self, forKey: .routines) ?? []
  }
  enum K: String, CodingKey { case nextRoutineId, routines }
}

public struct Snapshot: Codable, Equatable {
  public var schema: Int
  public var seq: Int
  public var generatedAt: Double
  public var settings: WatchSettings
  public var strength: StrengthSnapshot
  public var cardio: CardioSnapshot?

  public init(schema: Int = watchSchema, seq: Int = 0, generatedAt: Double = 0, settings: WatchSettings = WatchSettings(), strength: StrengthSnapshot = StrengthSnapshot(), cardio: CardioSnapshot? = nil) {
    self.schema = schema; self.seq = seq; self.generatedAt = generatedAt; self.settings = settings; self.strength = strength; self.cardio = cardio
  }

  public init(from d: Decoder) throws {
    let c = try d.container(keyedBy: K.self)
    schema = try c.decodeIfPresent(Int.self, forKey: .schema) ?? 1
    seq = try c.decodeIfPresent(Int.self, forKey: .seq) ?? 0
    generatedAt = try c.decodeIfPresent(Double.self, forKey: .generatedAt) ?? 0
    settings = try c.decodeIfPresent(WatchSettings.self, forKey: .settings) ?? WatchSettings()
    strength = try c.decodeIfPresent(StrengthSnapshot.self, forKey: .strength) ?? StrengthSnapshot()
    cardio = try? c.decodeIfPresent(CardioSnapshot.self, forKey: .cardio)
  }
  enum K: String, CodingKey { case schema, seq, generatedAt, settings, strength, cardio }

  public var generatedDate: Date { Date(timeIntervalSince1970: generatedAt / 1000) }

  public enum DecodeError: Error, Equatable { case newerSchema(Int), invalid }

  /// Decodes a snapshot. Refuses a newer schema (the phone app is ahead of this Watch app: keep what we have and ask for an update).
  public static func decode(_ data: Data) throws -> Snapshot {
    struct Head: Decodable { var schema: Int? }
    guard let head = try? JSONDecoder().decode(Head.self, from: data) else { throw DecodeError.invalid }
    if (head.schema ?? 1) > watchSchema { throw DecodeError.newerSchema(head.schema ?? 0) }
    do { return try JSONDecoder().decode(Snapshot.self, from: data) } catch { throw DecodeError.invalid }
  }

  public func routine(id: Int?) -> RoutineSpec? { id.flatMap { i in strength.routines.first { $0.id == i } } }

  /// The routine to offer first: the phone's pointer, which the Watch advances itself after each workout.
  public var nextRoutine: RoutineSpec? { routine(id: strength.nextRoutineId) ?? strength.routines.first }
}

/// Placeholder for the cardio part of the snapshot (the cardio phase fills it in).
public struct CardioSnapshot: Codable, Equatable {
  public init() {}
}
