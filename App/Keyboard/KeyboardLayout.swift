import SwiftUI

/// Which set of keys is visible.
enum KeyboardPage: String, Sendable, Hashable {
    case letters
    case numbers
    case symbols
}

/// One key of the on-screen keyboard.
struct KeySpec: Identifiable, Sendable, Hashable {
    enum Kind: Sendable, Hashable {
        /// A key that produces text. The associated value is the base character.
        case character(String)
        case shift
        case page(KeyboardPage)
        case space
    }

    let id: String
    let kind: Kind
    /// Width in key units, where 1 is a normal letter key.
    let width: Double
    /// Characters offered by pressing and holding, in popup order.
    let variants: [String]

    init(id: String? = nil, kind: Kind, width: Double = 1, variants: [String] = []) {
        switch kind {
        case let .character(value): self.id = id ?? "key-\(value)"
        case .shift: self.id = "key-shift"
        case let .page(page): self.id = "key-page-\(page.rawValue)"
        case .space: self.id = "key-space"
        }
        self.kind = kind
        self.width = width
        self.variants = variants
    }

    var isCharacterKey: Bool {
        if case .character = kind { return true }
        return false
    }

    var baseCharacter: String? {
        if case let .character(value) = kind { return value }
        return nil
    }
}

/// The Spanish iPhone layout, with the press-and-hold variants a typing trainer needs.
enum KeyboardLayout {
    static let keySpacing: CGFloat = 6
    static let keyHeight: CGFloat = 46
    static let rowSpacing: CGFloat = 8

    /// Spanish keyboard: `ñ` has its own key, accents come from holding the vowel (S8).
    static let variants: [String: [String]] = [
        "a": ["á", "à", "â", "ä", "ã"],
        "e": ["é", "è", "ê", "ë"],
        "i": ["í", "ì", "î", "ï"],
        "o": ["ó", "ò", "ô", "ö", "õ"],
        "u": ["ú", "ù", "û", "ü"],
        "n": ["ñ"],
        "c": ["ç"],
        "?": ["¿"],
        "!": ["¡"],
        ".": ["…"],
        ",": [";"],
        "-": ["–", "—"],
        "$": ["€", "£", "¥"],
        "\"": ["«", "»"],
    ]

    static func rows(for page: KeyboardPage) -> [[KeySpec]] {
        switch page {
        case .letters: return letterRows
        case .numbers: return numberRows
        case .symbols: return symbolRows
        }
    }

    private static func letter(_ character: String, width: Double = 1) -> KeySpec {
        KeySpec(kind: .character(character), width: width, variants: variants[character] ?? [])
    }

    /// There is no delete key: a wrong press never advances the cursor, so there is
    /// nothing to delete. Rows still fill the width because key widths are proportional.
    private static let letterRows: [[KeySpec]] = [
        ["q", "w", "e", "r", "t", "y", "u", "i", "o", "p"].map { letter($0) },
        ["a", "s", "d", "f", "g", "h", "j", "k", "l", "ñ"].map { letter($0) },
        [KeySpec(kind: .shift, width: 1.6)]
            + ["z", "x", "c", "v", "b", "n", "m"].map { letter($0) },
        [
            KeySpec(kind: .page(.numbers), width: 1.6),
            KeySpec(kind: .space, width: 5),
            KeySpec(kind: .page(.symbols), width: 1.6),
        ],
    ]

    private static let numberRows: [[KeySpec]] = [
        ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0"].map { letter($0) },
        ["-", "/", ":", ";", "(", ")", "$", "&", "@", "\""].map { letter($0) },
        [
            KeySpec(kind: .page(.symbols), width: 1.4),
            letter("."), letter(","), letter("?"), letter("!"),
            letter("¿"), letter("¡"),
        ],
        [
            KeySpec(kind: .page(.letters), width: 1.6),
            KeySpec(kind: .space, width: 5),
            KeySpec(kind: .page(.symbols), width: 1.6),
        ],
    ]

    private static let symbolRows: [[KeySpec]] = [
        ["[", "]", "{", "}", "#", "%", "^", "*", "+", "="].map { letter($0) },
        ["_", "\\", "|", "~", "<", ">", "€", "£", "¥", "•"].map { letter($0) },
        [
            KeySpec(kind: .page(.numbers), width: 1.4),
            letter("."), letter(","), letter("?"), letter("!"),
            letter("¿"), letter("¡"),
        ],
        [
            KeySpec(kind: .page(.letters), width: 1.6),
            KeySpec(kind: .space, width: 5),
            KeySpec(kind: .page(.numbers), width: 1.6),
        ],
    ]

    /// The key a hint should light up for an expected character.
    ///
    /// Deliberately an identity function on the lowercased character: folding diacritics here
    /// would send `ñ` to the `n` key even though the Spanish layout has its own `ñ` key, giving
    /// the player wrong guidance. Accented vowels and `¿`/`¡` have no key of their own, so the
    /// caller falls back to the key that hides them behind press-and-hold.
    static func hintKey(for character: Character) -> String {
        String(character).lowercased()
    }
}
