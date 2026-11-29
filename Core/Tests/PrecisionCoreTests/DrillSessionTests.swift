import Testing

@testable import PrecisionCore

/// S5 — una tecla incorrecta cuenta como error y el cursor no avanza.
/// S6 — un drill se domina al acumular 3 pasadas perfectas.
/// S4 — la sesión no tiene reloj: ningún estado depende del tiempo transcurrido.
@Suite("DrillSession")
struct DrillSessionTests {

    // MARK: - Helpers

    /// Two-line drill so line advancing is exercised, not just one flat string.
    private func makeDrill(
        _ text: String,
        requiredPerfectPasses: Int = 3
    ) -> Drill {
        Drill(
            id: "test",
            title: "Test",
            subtitle: "Test drill",
            text: text,
            focusKeys: "asdf",
            requiredPerfectPasses: requiredPerfectPasses
        )
    }

    /// Types a whole pass, returning every result in order.
    private func typeAll(_ session: inout DrillSession, _ input: String) -> [KeyResult] {
        input.map { session.type($0) }
    }

    // MARK: - Initial state

    @Test("A fresh session starts at the first character with no errors")
    func freshSession() {
        let session = DrillSession(drill: makeDrill("ab\ncd"))

        #expect(session.lineIndex == 0)
        #expect(session.characterIndex == 0)
        #expect(session.expectedCharacter == "a")
        #expect(session.currentLine == "ab")
        #expect(session.perfectPasses == 0)
        #expect(session.passErrors == 0)
        #expect(session.isFinished == false)
        #expect(session.totalKeystrokes == 0)
    }

    // MARK: - S5: correct keys advance, wrong keys block

    @Test("A correct key advances the cursor and records no error")
    func correctKeyAdvances() {
        var session = DrillSession(drill: makeDrill("ab"))

        let result = session.type("a")

        #expect(result.kind == .correct)
        #expect(result.advanced)
        #expect(result.expectedCharacter == "a")
        #expect(session.characterIndex == 1)
        #expect(session.expectedCharacter == "b")
        #expect(session.passErrors == 0)
        #expect(session.totalKeystrokes == 1)
    }

    @Test("A wrong key records an error and leaves the cursor where it was")
    func wrongKeyBlocks() {
        var session = DrillSession(drill: makeDrill("ab"))

        let result = session.type("z")

        #expect(result.kind == .incorrect)
        #expect(result.advanced == false)
        #expect(result.expectedCharacter == "a")
        #expect(session.characterIndex == 0)
        #expect(session.expectedCharacter == "a")
        #expect(session.passErrors == 1)
        #expect(session.totalKeystrokes == 1)
        #expect(session.passAccuracy == 0)
    }

    @Test("Recovering from an error still completes the pass, but not perfectly")
    func errorThenRecoveryIsImperfect() {
        var session = DrillSession(drill: makeDrill("ab"))

        _ = session.type("z")
        _ = session.type("a")
        let last = session.type("b")

        #expect(last.didCompletePass)
        #expect(last.passWasPerfect == false)
        #expect(session.perfectPasses == 0)
        #expect(session.passErrors == 0, "a new pass starts clean")
        #expect(session.characterIndex == 0)
    }

    // MARK: - Lines

    @Test("Finishing a line moves to the next line and resets the character index")
    func lineAdvance() {
        var session = DrillSession(drill: makeDrill("ab\ncd"))

        _ = session.type("a")
        let endOfLine = session.type("b")

        #expect(endOfLine.didCompleteLine)
        #expect(endOfLine.didCompletePass == false)
        #expect(session.lineIndex == 1)
        #expect(session.characterIndex == 0)
        #expect(session.expectedCharacter == "c")
    }

    @Test("The last character of the last line completes the pass")
    func passCompletion() {
        var session = DrillSession(drill: makeDrill("ab\ncd"))

        _ = session.type("a")
        _ = session.type("b")
        _ = session.type("c")
        let last = session.type("d")

        #expect(last.didCompleteLine)
        #expect(last.didCompletePass)
        #expect(last.passWasPerfect)
        #expect(session.lineIndex == 0, "the next pass restarts at line 1")
        #expect(session.characterIndex == 0)
        #expect(session.perfectPasses == 1)
    }

    // MARK: - S6: three perfect passes master a drill

    @Test("Three perfect passes master the drill and finish the session")
    func mastery() {
        var session = DrillSession(drill: makeDrill("ab", requiredPerfectPasses: 3))

        var completionResults: [KeyResult] = []
        for _ in 0..<3 {
            _ = session.type("a")
            completionResults.append(session.type("b"))
        }

        #expect(completionResults.map(\.didCompletePass) == [true, true, true])
        #expect(completionResults.map(\.passWasPerfect) == [true, true, true])
        #expect(completionResults.map(\.didCompleteDrill) == [false, false, true])
        #expect(session.perfectPasses == 3)
        #expect(session.isFinished)
        #expect(session.expectedCharacter == nil)
    }

    @Test("A press after mastery changes nothing")
    func inputAfterMasteryIsIgnored() {
        var session = DrillSession(drill: makeDrill("a", requiredPerfectPasses: 1))
        _ = session.type("a")

        let afterFinish = session

        let result = session.type("a")

        #expect(result.kind == .ignored)
        #expect(result.advanced == false)
        #expect(session == afterFinish)
    }

    @Test("An imperfect pass neither adds a perfect pass nor resets the counter")
    func imperfectPassDoesNotReset() {
        var session = DrillSession(drill: makeDrill("a", requiredPerfectPasses: 3))

        _ = session.type("a")   // perfect pass 1
        #expect(session.perfectPasses == 1)

        _ = session.type("z")   // error in pass 2
        _ = session.type("a")
        #expect(session.perfectPasses == 1, "an imperfect pass must not reset progress")

        _ = session.type("a")
        #expect(session.perfectPasses == 2)
        #expect(session.isFinished == false)
    }

    // MARK: - S4: no clock

    @Test("The session never fails: thousands of keys leave it playable")
    func noTimeBasedFailure() {
        var session = DrillSession(drill: makeDrill("ab"))

        for _ in 0..<5_000 { _ = session.type("z") }

        #expect(session.isFinished == false)
        #expect(session.expectedCharacter == "a")
        #expect(session.passErrors == 5_000)
    }

    // MARK: - Metrics

    @Test("Accuracy counts wrong presses in the denominator")
    func accuracy() {
        var session = DrillSession(drill: makeDrill("abcd"))

        _ = session.type("a")    // 1 correct
        _ = session.type("z")    // 1 wrong, cursor stays on 'b'
        _ = session.type("b")    // 1 correct, pass still open

        #expect(session.totalKeystrokes == 3)
        #expect(session.correctKeystrokes == 2)
        #expect(session.passAccuracy == 2.0 / 3.0)
    }

    @Test("A completed pass keeps its accuracy available for the summary")
    func completedPassAccuracy() {
        var session = DrillSession(drill: makeDrill("ab"))

        _ = session.type("a")
        _ = session.type("z")
        _ = session.type("b")

        #expect(session.lastPassAccuracy == 2.0 / 3.0)
        #expect(session.passAccuracy == 1, "the new pass starts with a clean denominator")
    }

    @Test("Per-key stats accumulate across passes within the session")
    func perKeyStats() {
        var session = DrillSession(drill: makeDrill("ab", requiredPerfectPasses: 3))

        _ = session.type("z")    // wrong on 'a'
        _ = session.type("a")
        _ = session.type("b")
        _ = session.type("a")
        _ = session.type("b")

        let a = session.keyStats.stat(for: "a")
        #expect(a.attempts == 3)
        #expect(a.errors == 1)

        let b = session.keyStats.stat(for: "b")
        #expect(b.attempts == 2)
        #expect(b.errors == 0)
    }

    @Test("Weakest keys surface the keys that gathered the most errors")
    func weakestKeys() {
        var session = DrillSession(drill: makeDrill("aab"))

        _ = session.type("z")    // error on 'a'
        _ = session.type("a")
        _ = session.type("y")    // another error on 'a'
        _ = session.type("a")
        _ = session.type("x")    // error on 'b'
        _ = session.type("b")

        #expect(session.keyStats.weakestKeys(limit: 5).map(\.character) == ["a", "b"])
    }
}
