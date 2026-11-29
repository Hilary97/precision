/// How a single press was judged.
public enum KeyResultKind: Sendable, Equatable {
    /// The pressed character matched the target and the cursor advanced (S5).
    case correct
    /// The pressed character was wrong: counted as an error, cursor did not advance (S5).
    case incorrect
    /// The session is already finished, so the press was dropped.
    case ignored
}

/// Everything the UI needs to react to one press.
public struct KeyResult: Sendable, Equatable {
    public let kind: KeyResultKind
    /// The character the drill was asking for, `nil` once the drill is mastered.
    public let expectedCharacter: Character?
    public let typedCharacter: Character
    public let advanced: Bool
    /// Position of the target character, before any advancing.
    public let lineIndex: Int
    public let characterIndex: Int
    public let didCompleteLine: Bool
    public let didCompletePass: Bool
    public let passWasPerfect: Bool
    public let didCompleteDrill: Bool
}

/// The strict drill engine.
///
/// It is deliberately time-free (S4): no countdown, no per-key deadline, no failure by
/// slowness. The UI may measure how long a pass took and report it afterwards, but the
/// session itself never reads a clock, which keeps it deterministic and testable.
public struct DrillSession: Sendable, Equatable {
    public let drill: Drill

    public private(set) var lineIndex: Int = 0
    public private(set) var characterIndex: Int = 0
    /// Perfect passes accumulated towards mastery (S6).
    public private(set) var perfectPasses: Int = 0
    public private(set) var passErrors: Int = 0
    public private(set) var isFinished: Bool = false
    /// Accuracy of the pass that ended most recently, for the pass summary (S5/S6).
    public private(set) var lastPassAccuracy: Double?

    /// Session-wide counters, used for the end-of-drill summary.
    public private(set) var totalKeystrokes: Int = 0
    public private(set) var correctKeystrokes: Int = 0
    public private(set) var keyStats = KeyStats()

    private var passKeystrokes: Int = 0
    private var passCorrectKeystrokes: Int = 0
    private let lines: [String]
    private let lineCharacters: [[Character]]

    public init(drill: Drill) {
        self.drill = drill
        let lines = drill.lines
        self.lines = lines
        self.lineCharacters = lines.map(Array.init)
    }

    // MARK: - Derived state

    /// The character the player must press next, or `nil` once the drill is mastered.
    public var expectedCharacter: Character? {
        guard !isFinished else { return nil }
        let line = lineCharacters[lineIndex]
        guard characterIndex < line.count else { return nil }
        return line[characterIndex]
    }

    public var currentLine: String {
        guard !isFinished, lineIndex < lines.count else { return "" }
        return lines[lineIndex]
    }

    public var currentLineCharacters: [Character] {
        guard !isFinished, lineIndex < lineCharacters.count else { return [] }
        return lineCharacters[lineIndex]
    }

    /// Keys pressed in the pass currently in progress, including wrong ones.
    public var passKeystrokeCount: Int { passKeystrokes }

    /// Correct presses over all presses in the current pass (S5 denominator).
    public var passAccuracy: Double {
        guard passKeystrokes > 0 else { return 1 }
        return Double(passCorrectKeystrokes) / Double(passKeystrokes)
    }

    /// Overall accuracy across every pass typed in this session.
    public var sessionAccuracy: Double {
        guard totalKeystrokes > 0 else { return 1 }
        return Double(correctKeystrokes) / Double(totalKeystrokes)
    }

    /// Fraction of the current pass already typed correctly, `0...1`.
    public var passProgress: Double {
        let total = lineCharacters.reduce(0) { $0 + $1.count }
        guard total > 0 else { return 1 }
        let done = lineCharacters[..<min(lineIndex, lineCharacters.count)]
            .reduce(0) { $0 + $1.count } + characterIndex
        return Double(done) / Double(total)
    }

    // MARK: - Input

    @discardableResult
    public mutating func type(_ character: Character) -> KeyResult {
        guard let expected = expectedCharacter else {
            return KeyResult(
                kind: .ignored,
                expectedCharacter: nil,
                typedCharacter: character,
                advanced: false,
                lineIndex: lineIndex,
                characterIndex: characterIndex,
                didCompleteLine: false,
                didCompletePass: false,
                passWasPerfect: false,
                didCompleteDrill: false
            )
        }

        totalKeystrokes += 1
        passKeystrokes += 1

        let isCorrect = character == expected
        keyStats.record(expected, correct: isCorrect)

        guard isCorrect else {
            passErrors += 1
            return KeyResult(
                kind: .incorrect,
                expectedCharacter: expected,
                typedCharacter: character,
                advanced: false,
                lineIndex: lineIndex,
                characterIndex: characterIndex,
                didCompleteLine: false,
                didCompletePass: false,
                passWasPerfect: false,
                didCompleteDrill: false
            )
        }

        correctKeystrokes += 1
        passCorrectKeystrokes += 1

        let line = lineCharacters[lineIndex]
        let isLastCharacterOfLine = characterIndex + 1 >= line.count
        let isLastLine = lineIndex + 1 >= lineCharacters.count

        guard isLastCharacterOfLine else {
            characterIndex += 1
            return KeyResult(
                kind: .correct,
                expectedCharacter: expected,
                typedCharacter: character,
                advanced: true,
                lineIndex: lineIndex,
                characterIndex: characterIndex - 1,
                didCompleteLine: false,
                didCompletePass: false,
                passWasPerfect: false,
                didCompleteDrill: false
            )
        }

        let recordedLine = lineIndex
        let recordedCharacter = characterIndex

        guard isLastLine else {
            lineIndex += 1
            characterIndex = 0
            return KeyResult(
                kind: .correct,
                expectedCharacter: expected,
                typedCharacter: character,
                advanced: true,
                lineIndex: recordedLine,
                characterIndex: recordedCharacter,
                didCompleteLine: true,
                didCompletePass: false,
                passWasPerfect: false,
                didCompleteDrill: false
            )
        }

        // The pass is over: bank it if it was perfect, then start the next one.
        lastPassAccuracy = passAccuracy
        let passWasPerfect = passErrors == 0
        if passWasPerfect { perfectPasses += 1 }
        let didCompleteDrill = perfectPasses >= drill.requiredPerfectPasses
        if didCompleteDrill { isFinished = true }
        startNewPass()

        return KeyResult(
            kind: .correct,
            expectedCharacter: expected,
            typedCharacter: character,
            advanced: true,
            lineIndex: recordedLine,
            characterIndex: recordedCharacter,
            didCompleteLine: true,
            didCompletePass: true,
            passWasPerfect: passWasPerfect,
            didCompleteDrill: didCompleteDrill
        )
    }

    private mutating func startNewPass() {
        lineIndex = 0
        characterIndex = 0
        passErrors = 0
        passKeystrokes = 0
        passCorrectKeystrokes = 0
    }
}
