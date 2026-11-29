import Testing

@testable import PrecisionCore

/// The native keyboard hands the app the whole field text, not the keystroke, so a strict
/// drill has to work out which characters are new. Feeding the whole text again re-types the
/// accepted prefix and scores an error on every keystroke, which is the defect this pins.
@Suite("TypingDelta")
struct TypingDeltaTests {

    @Test("A single new character is the whole delta")
    func singleCharacter() {
        #expect(TypingDelta.appended(accepted: "asd", incoming: "asdf") == "f")
    }

    @Test("Nothing new means an empty delta")
    func noChange() {
        #expect(TypingDelta.appended(accepted: "asd", incoming: "asd") == "")
    }

    @Test("An empty accepted prefix takes the whole incoming text")
    func firstCharacter() {
        #expect(TypingDelta.appended(accepted: "", incoming: "a") == "a")
    }

    @Test("A whole word inserted at once keeps every character")
    func multiCharacterChunk() {
        #expect(TypingDelta.appended(accepted: "as", incoming: "asperro") == "perro")
    }

    @Test("A wrong character is still the delta, so the engine can reject it")
    func wrongCharacter() {
        #expect(TypingDelta.appended(accepted: "as", incoming: "asz") == "z")
    }

    @Test("Shorter text has nothing to feed")
    func deletion() {
        #expect(TypingDelta.appended(accepted: "asd", incoming: "as") == "")
    }

    @Test("Text that does not extend the accepted prefix feeds nothing")
    func diverged() {
        #expect(TypingDelta.appended(accepted: "asd", incoming: "xyz") == "")
        #expect(TypingDelta.appended(accepted: "asd", incoming: "as") == "")
    }

    @Test("Accented characters survive the split")
    func accents() {
        #expect(TypingDelta.appended(accepted: "", incoming: "á") == "á")
        #expect(TypingDelta.appended(accepted: "m", incoming: "más") == "ás")
        #expect(TypingDelta.appended(accepted: "", incoming: "ñandú") == "ñandú")
    }

    @Test("The accepted prefix is never repeated into the engine")
    func neverRepeatsThePrefix() {
        var accepted = ""
        let typed = "teclado"
        var fed = ""

        for character in typed {
            let incoming = accepted + String(character)
            let delta = TypingDelta.appended(accepted: accepted, incoming: incoming)
            fed += delta
            accepted = incoming
        }

        #expect(fed == typed)
    }
}
