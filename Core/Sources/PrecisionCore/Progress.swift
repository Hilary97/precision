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

/// The player's whole history: per-drill progress plus the global key profile.
public struct Progress: Codable, Sendable, Equatable {
    public private(set) var drills: [String: DrillProgress]
    public private(set) var keyStats: KeyStats
    public private(set) var sessions: Int

    public static let empty = Progress()

    public init(
        drills: [String: DrillProgress] = [:],
        keyStats: KeyStats = KeyStats(),
        sessions: Int = 0
    ) {
        self.drills = drills
        self.keyStats = keyStats
        self.sessions = sessions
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
