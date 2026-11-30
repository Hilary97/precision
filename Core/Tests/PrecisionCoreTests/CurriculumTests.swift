import Testing

@testable import PrecisionCore

/// S3 — palabras y frases en español rioplatense, incluyendo ñ y acentos.
/// S6 — todo drill se domina con tres pasadas perfectas.
/// S8 — ñ y acentos como drills propios.
@Suite("Curriculum")
struct CurriculumTests {

    private var curriculum: Curriculum { .standard }

    /// Drills whose text must stay inside the key family they announce, so the player
    /// never meets a character the drill did not teach.
    private let isolatedDrillIDs = [
        "media", "superior", "ene", "acentos", "mayusculas", "numeros", "signos",
    ]

    @Test("The curriculum ships an ordered set of drills with unique ids")
    func identity() {
        #expect(curriculum.drills.count >= 8)
        #expect(Set(curriculum.drills.map(\.id)).count == curriculum.drills.count)
        #expect(curriculum.drills.first?.id == "media")
        #expect(curriculum.drill(id: "media")?.title == "Fila media")
        #expect(curriculum.index(of: "media") == 0)
        #expect(curriculum.drill(id: "nope") == nil)
    }

    @Test("Every drill requires three perfect passes")
    func masteryRule() {
        for drill in curriculum.drills {
            #expect(drill.requiredPerfectPasses == 3, "\(drill.id) must require 3 perfect passes")
        }
    }

    @Test("No drill has an empty line or stray edge whitespace")
    func cleanText() {
        for drill in curriculum.drills {
            #expect(!drill.text.isEmpty, "\(drill.id) is empty")
            for line in drill.lines {
                #expect(!line.isEmpty, "\(drill.id) has an empty line")
                #expect(!line.hasPrefix(" ") && !line.hasSuffix(" "),
                        "\(drill.id) has edge whitespace in '\(line)'")
            }
        }
    }

    /// Un solo espacio entre palabras: el drill estricto pide una pulsación por carácter, así
    /// que dos espacios obligaban a apretar la barra dos veces para cambiar de palabra.
    @Test("No drill line asks for two spaces between words")
    func singleSpaceBetweenWords() {
        var drills = curriculum.drills
        if let remedial = Curriculum.remedial(for: ["a", "e"]) { drills.append(remedial) }

        for drill in drills {
            for line in drill.lines {
                #expect(!line.contains("  "), "\(drill.id) asks for two spaces in '\(line)'")
            }
        }
    }

    @Test("Each declared focus key appears in the drill it describes")
    func focusKeysAreExercised() {
        for id in isolatedDrillIDs {
            guard let drill = curriculum.drill(id: id) else {
                Issue.record("missing drill \(id)")
                continue
            }
            let text = Set(drill.text.filter { $0 != " " && $0 != "\n" })
            for key in drill.focusKeys where !text.contains(key) {
                Issue.record("\(id) declares focus key '\(key)' that never appears")
            }
        }
    }

    @Test("The home-row drill stays on the home row")
    func homeRowIsIsolated() {
        let drill = curriculum.drill(id: "media")!
        let allowed = Set(drill.focusKeys + " ")
        for character in drill.text where !allowed.contains(character) && character != "\n" {
            Issue.record("home-row drill leaks '\(character)'")
        }
    }

    @Test("The top-row drill stays on the top row")
    func topRowIsIsolated() {
        let drill = curriculum.drill(id: "superior")!
        let allowed = Set(drill.focusKeys + " ")
        for character in drill.text where !allowed.contains(character) && character != "\n" {
            Issue.record("top-row drill leaks '\(character)'")
        }
    }

    @Test("The ñ drill is dedicated to ñ")
    func eneDrill() {
        let drill = curriculum.drill(id: "ene")!
        #expect(drill.text.filter { $0 == "ñ" }.count >= 4)
    }

    @Test("The accent drill covers every accented vowel and the diéresis")
    func accentDrill() {
        let drill = curriculum.drill(id: "acentos")!
        for vowel in "áéíóúü" {
            #expect(drill.text.contains(vowel), "acentos drill misses \(vowel)")
        }
    }

    @Test("The sign drill teaches the inverted Spanish marks")
    func signDrill() {
        let drill = curriculum.drill(id: "signos")!
        #expect(drill.text.contains("¿"))
        #expect(drill.text.contains("¡"))
        #expect(drill.text.contains("?"))
        #expect(drill.text.contains("!"))
    }

    @Test("The final drill is phrases, not isolated keys")
    func phraseDrill() {
        let drill = curriculum.drill(id: "frases")!
        #expect(drill.text.split(separator: "\n").allSatisfy { $0.contains(" ") })
    }

    // MARK: - Remedial drills

    @Test("A remedial drill is built from the keys that fail")
    func remedialDrill() {
        let drill = Curriculum.remedial(for: ["ñ"])

        #expect(drill != nil)
        #expect(drill?.focusKeys == "ñ")
        #expect(drill?.title == "Tus teclas flojas")
        #expect(drill?.requiredPerfectPasses == 3)

        let words = drill!.text.split(whereSeparator: { $0 == " " || $0 == "\n" })
        #expect(!words.isEmpty)
        for word in words {
            #expect(word.contains("ñ"), "'\(word)' was picked but has no ñ")
        }
    }

    @Test("No weak keys means no remedial drill")
    func noRemedialWithoutKeys() {
        #expect(Curriculum.remedial(for: []) == nil)
        #expect(Curriculum.remedial(for: [" "]) == nil)
    }

    @Test("A remedial drill never repeats the same word twice")
    func remedialWordsAreUnique() {
        let drill = Curriculum.remedial(for: ["a", "e"])!
        let words = drill.text.split(whereSeparator: { $0 == " " || $0 == "\n" })
        #expect(Set(words).count == words.count)
    }
}
