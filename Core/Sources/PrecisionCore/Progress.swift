import Foundation

/// Everything the app remembers about one drill across sessions.
public struct DrillProgress: Codable, Sendable, Equatable, Identifiable {
    public var id: String { drillID }
    public let drillID: String
    /// Perfect passes banked over the lifetime of the drill (S6).
    public var perfectPasses: Int
    public var sessions: Int
    public var totalKeystrokes: Int
    public var totalErrors: Int
    public var bestPassAccuracy: Double
    public var lastPlayed: Date?

    public init(
        drillID: String,
        perfectPasses: Int = 0,
        sessions: Int = 0,
        totalKeystrokes: Int = 0,
        totalErrors: Int = 0,
        bestPassAccuracy: Double = 0,
        lastPlayed: Date? = nil
    ) {
        self.drillID = drillID
        self.perfectPasses = perfectPasses
        self.sessions = sessions
        self.totalKeystrokes = totalKeystrokes
        self.totalErrors = totalErrors
        self.bestPassAccuracy = bestPassAccuracy
        self.lastPlayed = lastPlayed
    }

    /// Errors over keystrokes for this drill, `0...1`. A drill never played scores 1.
    public var lifetimeAccuracy: Double {
        guard totalKeystrokes > 0 else { return 1 }
        return Double(totalKeystrokes - totalErrors) / Double(totalKeystrokes)
    }
}

/// The player's best timed test result for one duration (S16): best WPM, the accuracy
/// of that run, and when it was set.
public struct TestBest: Codable, Sendable, Equatable {
    public var wpm: Double
    public var accuracy: Double
    public var date: Date

    public init(wpm: Double, accuracy: Double, date: Date) {
        self.wpm = wpm
        self.accuracy = accuracy
        self.date = date
    }
}

/// The player's whole history: per-drill progress plus the global key profile.
public struct Progress: Codable, Sendable, Equatable {
    public private(set) var drills: [String: DrillProgress]
    public private(set) var keyStats: KeyStats
    public private(set) var sessions: Int
    /// Best timed test per duration, keyed by `TestDuration` raw value as a `String`
    /// (S16). Never touches drill progress, drill mastery or the key profile.
    public private(set) var testBests: [String: TestBest] = [:]

    public static let empty = Progress()

    private enum CodingKeys: String, CodingKey {
        case drills, keyStats, sessions, testBests
    }

    public init(
        drills: [String: DrillProgress] = [:],
        keyStats: KeyStats = KeyStats(),
        sessions: Int = 0,
        testBests: [String: TestBest] = [:]
    ) {
        self.drills = drills
        self.keyStats = keyStats
        self.sessions = sessions
        self.testBests = testBests
    }

    /// S16: a `progress.json` written before test bests existed has no `testBests` key.
    /// `decodeIfPresent` keeps those saves loading with their drills intact; everything
    /// else decodes exactly as the synthesized decoder did.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        drills = try container.decode([String: DrillProgress].self, forKey: .drills)
        keyStats = try container.decode(KeyStats.self, forKey: .keyStats)
        sessions = try container.decode(Int.self, forKey: .sessions)
        testBests = try container.decodeIfPresent([String: TestBest].self, forKey: .testBests) ?? [:]
    }

    public func best(for duration: TestDuration) -> TestBest? {
        testBests[String(duration.rawValue)]
    }

    /// Banks a finished timed test as the duration's best, but only when its WPM beats
    /// the current best. A test with no measured result (`elapsed == 0`) is never
    /// recorded, and drill progress, drill mastery and the key profile are untouched.
    public mutating func record(test: TimedTest, at date: Date = Date()) {
        guard test.elapsed > 0 else { return }

        let key = String(test.config.duration.rawValue)
        let candidate = TestBest(wpm: test.wpm, accuracy: test.accuracy, date: date)
        if let current = testBests[key], current.wpm >= candidate.wpm { return }
        testBests[key] = candidate
    }

    public func entry(for drill: Drill) -> DrillProgress {
        drills[drill.id] ?? DrillProgress(drillID: drill.id)
    }

    public func isMastered(drill: Drill) -> Bool {
        entry(for: drill).perfectPasses >= drill.requiredPerfectPasses
    }

    /// Keys that still cost errors, worst first (S2: no fallar nunca).
    public func weakKeys(limit: Int = 5) -> [KeyStat] {
        keyStats.weakestKeys(limit: limit)
    }

    /// Banks a finished session. Time is only ever stored as a timestamp, never as pressure (S4).
    public mutating func record(session: DrillSession, at date: Date = Date()) {
        var entry = drills[session.drill.id] ?? DrillProgress(drillID: session.drill.id)

        entry.perfectPasses += session.perfectPasses
        entry.sessions += 1
        entry.totalKeystrokes += session.totalKeystrokes
        entry.totalErrors += session.totalKeystrokes - session.correctKeystrokes
        entry.bestPassAccuracy = max(entry.bestPassAccuracy, session.lastPassAccuracy ?? 0)
        entry.lastPlayed = date

        drills[session.drill.id] = entry
        keyStats.merge(session.keyStats)
        sessions += 1
    }
}

extension Progress {
    /// Codable keeps `drills` as a plain dictionary; the app only needs stable ordering when
    /// it lists drills, and that order comes from the curriculum.
    public var masteredDrillIDs: Set<String> {
        Set(drills.values.filter { $0.perfectPasses >= 3 }.map(\.drillID))
    }
}
