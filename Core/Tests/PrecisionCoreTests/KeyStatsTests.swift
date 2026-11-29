import Testing

@testable import PrecisionCore

@Suite("KeyStats")
struct KeyStatsTests {

    /// Un progreso.json editado a mano puede contener `character` con más de un
    /// grapheme (o vacío). El label no debe trappear nunca.
    @Test("KeyStat.label tolera character multi-grapheme y vacío")
    func labelForMalformedCharacter() {
        #expect(KeyStat(character: "ab").label == "a")
        #expect(KeyStat(character: "").label == "?")
    }
}
