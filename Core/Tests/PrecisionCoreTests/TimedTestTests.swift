import Foundation
import Testing

@testable import PrecisionCore

/// S14/S15 — el motor del test cronometrado estilo monkeytype: tiempo elegido, tipado
/// permisivo, PPM y precisión con las fórmulas de `test-stats.ts`.
@Suite("TimedTest")
struct TimedTestTests {

    /// Proveedor determinista con lock: recorre la lista y vuelve a empezar.
    private final class WordFeed: @unchecked Sendable {
        private let lock = NSLock()
        private let words: [String]
        private var index = 0

        init(_ words: [String]) {
            self.words = words
        }

        func next() -> String {
            lock.lock()
            defer { lock.unlock() }
            let word = words[index % words.count]
            index += 1
            return word
        }
    }

    private func makeTest(
        duration: TestDuration = .fifteen,
        wordCount: Int = 10,
        words: [String]
    ) -> TimedTest {
        TimedTest(
            config: .init(duration: duration, wordCount: wordCount),
            words: WordFeed(words).next
        )
    }

    // MARK: - Duraciones

    @Test("The durations are 15, 30 and 60 seconds with their labels")
    func durations() {
        #expect(TestDuration.allCases == [.fifteen, .thirty, .sixty])
        #expect(TestDuration.fifteen.label == "15 s")
        #expect(TestDuration.thirty.label == "30 s")
        #expect(TestDuration.sixty.label == "60 s")
        #expect(TestDuration.fifteen.id == 15)
        #expect(TestDuration.sixty.rawValue == 60)
    }

    // MARK: - Palabras perfectas

    @Test("A perfect word scores its characters and its space")
    func perfectWord() {
        var test = makeTest(words: ["hola", "mundo", "sol"])
        test.start()

        var events = test.type("hola")
        #expect(events.isEmpty)
        events = test.type(" ")

        #expect(events == [.wordCompleted(correct: true)])
        #expect(test.correctChars == 5) // 4 letras + el espacio
        #expect(test.incorrectChars == 0)
        #expect(test.accuracy == 1)
        #expect(test.wordIndex == 1)
        #expect(test.typed.isEmpty)
        #expect(test.outcomes == [WordOutcome(word: "hola", typed: "hola", isCorrect: true)])
    }

    @Test("A chunk with several words is walked character by character")
    func glideChunk() {
        var test = makeTest(words: ["hola", "sol"])
        test.start()

        let events = test.type("hola sol ")

        #expect(events == [.wordCompleted(correct: true), .wordCompleted(correct: true)])
        #expect(test.wordIndex == 2)
        #expect(test.correctChars == 9) // 4 + 1 espacio + 3 + 1 espacio
        #expect(test.incorrectChars == 0)
    }

    @Test("A double space completes nothing and is not rewarded")
    func doubleSpace() {
        var test = makeTest(words: ["hola"])
        test.start()

        _ = test.type("hola ")
        let events = test.type(" ")

        #expect(events.isEmpty)
        #expect(test.correctChars == 5)
        #expect(test.incorrectChars == 0)
        #expect(test.wordIndex == 1)
        #expect(test.outcomes.count == 1)
    }

    // MARK: - Tipado permisivo

    @Test("A wrong character counts as incorrect and the space is not rewarded")
    func wrongCharacter() {
        var test = makeTest(words: ["hola"])
        test.start()

        let events = test.type("hxla ")

        #expect(events == [.wordCompleted(correct: false)])
        #expect(test.correctChars == 3) // h, l, a
        #expect(test.incorrectChars == 1) // x
        #expect(test.outcomes == [WordOutcome(word: "hola", typed: "hxla", isCorrect: false)])
    }

    @Test("Extra characters count as incorrect")
    func extraCharacters() {
        var test = makeTest(words: ["sol"])
        test.start()

        _ = test.type("solar ")

        #expect(test.correctChars == 3) // s, o, l
        #expect(test.incorrectChars == 2) // a, r de más
        #expect(test.outcomes == [WordOutcome(word: "sol", typed: "solar", isCorrect: false)])
    }

    @Test("Missed characters count as incorrect")
    func missedCharacters() {
        var test = makeTest(words: ["mar"])
        test.start()

        _ = test.type("m ")

        #expect(test.correctChars == 1) // m
        #expect(test.incorrectChars == 2) // a, r nunca tecleadas
        #expect(test.outcomes == [WordOutcome(word: "mar", typed: "m", isCorrect: false)])
    }

    @Test("Permissive typing never blocks on a wrong character")
    func permissive() {
        var test = makeTest(words: ["sol", "lobo"])
        test.start()

        let events = test.type("zzzz ")

        #expect(events == [.wordCompleted(correct: false)])
        #expect(test.wordIndex == 1)
        #expect(test.typed.isEmpty)
        #expect(test.correctChars == 0)
        #expect(test.incorrectChars == 4)

        // Y la palabra siguiente se sigue escribiendo normalmente.
        let next = test.type("lobo ")
        #expect(next == [.wordCompleted(correct: true)])
        #expect(test.wordIndex == 2)
    }

    // MARK: - Backspace

    @Test("Backspace edits only the current word")
    func backspace() {
        var test = makeTest(words: ["hola", "sol"])
        test.start()

        _ = test.type("hola ")
        _ = test.type("sox")
        _ = test.backspace()
        #expect(test.typed == "so")
        _ = test.type("l ")
        _ = test.backspace() // con `typed` vacío no hace nada
        _ = test.backspace()

        #expect(test.typed.isEmpty)
        #expect(test.outcomes == [
            WordOutcome(word: "hola", typed: "hola", isCorrect: true),
            WordOutcome(word: "sol", typed: "sol", isCorrect: true),
        ])
        #expect(test.correctChars == 9)
        #expect(test.incorrectChars == 0)
    }

    // MARK: - Fórmulas (S15)

    @Test("WPM and raw WPM follow the monkeytype formulas for a known elapsed time")
    func wpmFormula() {
        var test = makeTest(duration: .fifteen, words: ["casa"])
        test.start()

        for _ in 0..<4 { _ = test.type("casa ") } // 20 caracteres correctos
        let events = test.advance(by: 15)

        #expect(events == [.finished])
        #expect(test.elapsed == 15)
        #expect(test.correctChars == 20)
        #expect(test.incorrectChars == 0)
        // wpm = (correctos / 5) / (transcurrido / 60) = 4 / 0.25 = 16
        #expect(test.wpm == 16)
        #expect(test.rawWpm == 16)
        #expect(test.accuracy == 1)
    }

    @Test("Accuracy and WPM count wrong characters exactly as the formulas say")
    func accuracyFormula() {
        var test = makeTest(duration: .fifteen, words: ["casa"])
        test.start()

        for _ in 0..<2 { _ = test.type("casa ") } // 10 correctos
        _ = test.type("casx ") // 3 correctos, 1 incorrecto, espacio no premiado
        _ = test.advance(by: 15)

        #expect(test.correctChars == 13)
        #expect(test.incorrectChars == 1)
        #expect(test.wpm == (13.0 / 5.0) / 0.25) // 10.4
        #expect(test.rawWpm == (14.0 / 5.0) / 0.25) // 11.2
        #expect(test.accuracy == 13.0 / 14.0)
    }

    @Test("With nothing typed, WPM is 0 and accuracy is 1")
    func zeroElapsed() {
        var test = makeTest(duration: .thirty, words: ["hola"])

        #expect(test.elapsed == 0)
        #expect(test.wpm == 0)
        #expect(test.rawWpm == 0)
        #expect(test.accuracy == 1)
        #expect(test.remaining == 30)

        test.start()
        #expect(test.elapsed == 0)
        #expect(test.wpm == 0)
        #expect(test.accuracy == 1)
        #expect(test.remaining == 30)
    }

    // MARK: - Ciclo de vida

    @Test("The test finishes exactly at the duration and ignores later input")
    func finishesExactly() {
        var test = makeTest(duration: .fifteen, words: ["hola"])
        test.start()

        var events = test.advance(by: 10)
        #expect(events.isEmpty)
        #expect(test.elapsed == 10)
        #expect(test.remaining == 5)
        #expect(test.isRunning)

        events = test.advance(by: 10)
        #expect(events == [.finished])
        #expect(test.phase == .finished)
        #expect(test.elapsed == 15) // clampeado al valor exacto
        #expect(test.remaining == 0)
        #expect(test.isRunning == false)

        // Nada de esto hace nada después del finish.
        #expect(test.advance(by: 5).isEmpty)
        #expect(test.type("hola ").isEmpty)
        #expect(test.backspace().isEmpty)
        #expect(test.elapsed == 15)
        #expect(test.typed.isEmpty)
    }

    @Test("Advance, type and backspace before start do nothing")
    func guardsBeforeStart() {
        var test = makeTest(words: ["hola"])

        #expect(test.phase == .ready)
        #expect(test.isRunning == false)
        #expect(test.advance(by: 5).isEmpty)
        #expect(test.elapsed == 0)
        #expect(test.type("hola").isEmpty)
        #expect(test.typed.isEmpty)
        #expect(test.backspace().isEmpty)
    }

    // MARK: - Suministro de palabras

    @Test("The word list never runs out for a long fast session")
    func neverRunsOut() {
        var test = makeTest(duration: .sixty, wordCount: 2, words: ["casa", "lobo", "silla"])
        test.start()

        for _ in 0..<200 { _ = test.type("casa ") }

        #expect(test.outcomes.count == 200)
        #expect(test.wordIndex == 200)
        #expect(test.words.count >= test.wordIndex + 6)
    }

    @Test("standard() draws from the accent-free arcade pool")
    func standardPool() {
        let test = TimedTest.standard(config: .init(duration: .sixty, wordCount: 60))

        #expect(!test.words.isEmpty)
        #expect(test.words.count == 60)
        let bank = Set(WordBank.spanish.filter(FallingWordGame.isPoolTypable))
        #expect(test.words.allSatisfy { bank.contains($0) })
        #expect(test.words.allSatisfy(FallingWordGame.isPoolTypable))
    }

    // MARK: - Progreso (S16)

    @Test("record(test:) banks the best WPM per duration and touches nothing else")
    func recordBest() throws {
        var progress = Progress.empty

        var slow = makeTest(duration: .thirty, words: ["casa"])
        slow.start()
        for _ in 0..<2 { _ = slow.type("casa ") }
        _ = slow.advance(by: 30) // 10 correctos en 30 s → 4 PPM
        let slowDate = Date(timeIntervalSince1970: 1_000)
        progress.record(test: slow, at: slowDate)

        #expect(progress.best(for: .thirty)?.wpm == 4)
        #expect(progress.best(for: .thirty)?.accuracy == 1)
        #expect(progress.best(for: .thirty)?.date == slowDate)
        #expect(progress.best(for: .fifteen) == nil)

        // Uno peor no reemplaza la marca.
        var worse = makeTest(duration: .thirty, words: ["casa"])
        worse.start()
        _ = worse.type("casa ")
        _ = worse.advance(by: 30) // 5 correctos en 30 s → 2 PPM
        progress.record(test: worse, at: Date(timeIntervalSince1970: 2_000))
        #expect(progress.best(for: .thirty)?.wpm == 4)
        #expect(progress.best(for: .thirty)?.date == slowDate)

        // Uno mejor sí.
        var better = makeTest(duration: .thirty, words: ["casa"])
        better.start()
        for _ in 0..<4 { _ = better.type("casa ") }
        _ = better.advance(by: 30) // 20 correctos en 30 s → 8 PPM
        progress.record(test: better, at: Date(timeIntervalSince1970: 3_000))
        #expect(progress.best(for: .thirty)?.wpm == 8)
        #expect(progress.best(for: .thirty)?.date == Date(timeIntervalSince1970: 3_000))

        // Cada duración tiene su propia marca.
        var short = makeTest(duration: .fifteen, words: ["casa"])
        short.start()
        _ = short.type("casa ")
        _ = short.advance(by: 15) // 5 correctos en 15 s → 4 PPM
        progress.record(test: short, at: Date(timeIntervalSince1970: 4_000))
        #expect(progress.best(for: .fifteen)?.wpm == 4)
        #expect(progress.best(for: .thirty)?.wpm == 8)

        // S16: el test no escribe dominio de drills.
        #expect(progress.drills.isEmpty)
        #expect(progress.sessions == 0)
        #expect(progress.keyStats.stats.isEmpty)
    }

    @Test("A test with no measured result is never recorded")
    func recordIgnoresUnfinished() {
        var progress = Progress.empty

        var untouched = makeTest(duration: .thirty, words: ["casa"])
        progress.record(test: untouched, at: Date(timeIntervalSince1970: 1_000))

        var startedOnly = makeTest(duration: .thirty, words: ["casa"])
        startedOnly.start()
        progress.record(test: startedOnly, at: Date(timeIntervalSince1970: 2_000))

        #expect(progress.testBests.isEmpty)
        #expect(progress.best(for: .thirty) == nil)
        #expect(progress.best(for: .fifteen) == nil)
    }

    @Test("A progress.json written before test bests still loads with its drills intact")
    func migrationFromPreTestSave() throws {
        // Formato exacto que escribían las versiones anteriores: sin `testBests`.
        let json = """
        {
          "drills": {
            "fila-media": {
              "drillID": "fila-media",
              "perfectPasses": 2,
              "sessions": 5,
              "totalKeystrokes": 120,
              "totalErrors": 7,
              "bestPassAccuracy": 0.9,
              "lastPlayed": "2024-01-02T03:04:05Z"
            }
          },
          "keyStats": {
            "stats": {
              "a": {"character": "a", "attempts": 12, "errors": 2}
            }
          },
          "sessions": 5
        }
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let progress = try decoder.decode(Progress.self, from: Data(json.utf8))

        #expect(progress.testBests.isEmpty)
        #expect(progress.sessions == 5)
        #expect(progress.drills["fila-media"]?.perfectPasses == 2)
        #expect(progress.drills["fila-media"]?.totalErrors == 7)
        #expect(progress.drills["fila-media"]?.lastPlayed == Date(timeIntervalSince1970: 1_704_164_645))
        #expect(progress.keyStats.stat(for: "a").attempts == 12)
        #expect(progress.keyStats.stat(for: "a").errors == 2)
    }

    @Test("Test bests survive a save and load round trip")
    func bestsRoundTrip() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("precision-timedtest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = JSONProgressStore(fileURL: directory.appendingPathComponent("progress.json"))

        var progress = Progress.empty
        var test = makeTest(duration: .fifteen, words: ["casa"])
        test.start()
        for _ in 0..<4 { _ = test.type("casa ") }
        _ = test.advance(by: 15) // 16 PPM
        progress.record(test: test, at: Date(timeIntervalSince1970: 42))
        try store.save(progress)

        let loaded = try store.load()

        #expect(loaded.best(for: .fifteen)?.wpm == 16)
        #expect(loaded.best(for: .fifteen)?.date == Date(timeIntervalSince1970: 42))
        #expect(loaded.best(for: .thirty) == nil)
    }
}
