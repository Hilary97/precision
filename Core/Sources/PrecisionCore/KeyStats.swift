/// Accuracy accumulated for one character of the on-screen keyboard.
public struct KeyStat: Codable, Sendable, Equatable, Hashable {
    public let character: String
    public internal(set) var attempts: Int
    public internal(set) var errors: Int

    public init(character: String, attempts: Int = 0, errors: Int = 0) {
        self.character = character
        self.attempts = attempts
        self.errors = errors
    }

    /// Correct presses over total presses. A key never pressed counts as perfect.
    public var accuracy: Double {
        guard attempts > 0 else { return 1 }
        return Double(attempts - errors) / Double(attempts)
    }

    /// Display label that never traps: a `character` decoded from disk may hold more
    /// than one grapheme cluster or be empty, so take only its first character.
    public var label: String {
        character.first.map(KeyStats.label(for:)) ?? "?"
    }
}

/// Per-key accuracy, keyed by the character that was expected.
///
/// Every press is attributed to the character the drill asked for, not to the key the
/// player actually hit: that is what makes a missed key visible as a weak key.
public struct KeyStats: Codable, Sendable, Equatable {
    public private(set) var stats: [String: KeyStat]

    public init(stats: [String: KeyStat] = [:]) {
        self.stats = stats
    }

    public func stat(for character: String) -> KeyStat {
        stats[character] ?? KeyStat(character: character)
    }

    public mutating func record(_ character: Character, correct: Bool) {
        let key = String(character)
        var entry = stats[key] ?? KeyStat(character: key)
        entry.attempts += 1
        if !correct { entry.errors += 1 }
        stats[key] = entry
    }

    public mutating func merge(_ other: KeyStats) {
        for (key, incoming) in other.stats {
            var entry = stats[key] ?? KeyStat(character: key)
            entry.attempts += incoming.attempts
            entry.errors += incoming.errors
            stats[key] = entry
        }
    }

    /// Keys that gathered errors, worst accuracy first, then most-practised first.
    public func weakestKeys(limit: Int = 5) -> [KeyStat] {
        stats.values
            .filter { $0.errors > 0 }
            .sorted {
                if $0.accuracy != $1.accuracy { return $0.accuracy < $1.accuracy }
                if $0.attempts != $1.attempts { return $0.attempts > $1.attempts }
                return $0.character < $1.character
            }
            .prefix(limit)
            .map { $0 }
    }

    /// Display label for a key, keeping whitespace visible to the player.
    public static func label(for character: Character) -> String {
        switch character {
        case " ": return "espacio"
        case "\n": return "⏎"
        default: return String(character)
        }
    }
}
