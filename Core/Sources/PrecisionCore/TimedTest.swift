import Foundation

// MARK: - Duración

/// La duración elegible del test cronometrado (S14): se elige el tiempo, se completan
/// palabras y al final se muestran precisión y palabras por minuto.
public enum TestDuration: Int, CaseIterable, Sendable, Identifiable {
    case fifteen = 15
    case thirty = 30
    case sixty = 60

    public var id: Int { rawValue }

    public var label: String {
        switch self {
        case .fifteen: "15 s"
        case .thirty: "30 s"
        case .sixty: "60 s"
        }
    }
}

// MARK: - Modelos

/// El veredicto de una palabra completada: qué se esperaba, qué se tecleó y si fue perfecta.
public struct WordOutcome: Sendable, Equatable {
    public let word: String
    public let typed: String
    public let isCorrect: Bool

    public init(word: String, typed: String, isCorrect: Bool) {
        self.word = word
        self.typed = typed
        self.isCorrect = isCorrect
    }
}

// MARK: - Motor

/// El motor del test cronometrado estilo monkeytype (S14, S15).
///
/// A diferencia de los drills (S5), el tipado es permisivo: un carácter equivocado se
/// contabiliza y nunca bloquea. Las fórmulas son las de monkeytype
/// (`frontend/src/ts/test/test-stats.ts`, S15): PPM = (correctos / 5) / minutos,
/// PPM bruto = ((correctos + incorrectos) / 5) / minutos y
/// precisión = correctos / (correctos + incorrectos).
///
/// Como `DrillSession` y `FallingWordGame`, es deliberadamente sin reloj: no hay `Date`,
/// ni `Timer`, ni tareas dentro del motor. Todo el tiempo entra por `advance(by:)` —
/// la UI es dueña del timer y llama `advance` una vez por fotograma.
public struct TimedTest: Sendable {
    public struct Config: Sendable, Equatable {
        /// Segundos que dura el test.
        public var duration: TestDuration
        /// Cuántas palabras se preparan de una.
        public var wordCount: Int

        public init(duration: TestDuration = .thirty, wordCount: Int = 80) {
            self.duration = duration
            self.wordCount = wordCount
        }
    }

    public enum Phase: Sendable, Equatable {
        case ready
        case running
        case finished
    }

    public enum Event: Sendable, Equatable {
        case finished
        case wordCompleted(correct: Bool)
    }

    public private(set) var config: Config
    public private(set) var phase: Phase = .ready
    /// Las palabras del test: las `wordCount` preparadas de una más las que se van
    /// agregando para que un jugador rápido nunca se quede sin texto.
    public private(set) var words: [String]
    public private(set) var wordIndex = 0
    /// La palabra en progreso. No se cuenta todavía: una palabra se juzga al completarla.
    public private(set) var typed = ""
    /// Las palabras completadas, en orden.
    public private(set) var outcomes: [WordOutcome] = []
    /// Todo el tiempo que la UI le pasó a `advance(by:)`.
    public private(set) var elapsed: Double = 0
    public private(set) var correctChars = 0
    public private(set) var incorrectChars = 0

    private var wordProvider: @Sendable () -> String

    /// Cuántas palabras mantiene por delante del cursor para que un jugador rápido
    /// nunca se quede sin texto.
    private static let wordBuffer = 6

    public init(config: Config = .init(), words provider: @escaping @Sendable () -> String) {
        self.config = config
        self.wordProvider = provider
        var prepared: [String] = []
        prepared.reserveCapacity(max(0, config.wordCount))
        for _ in 0..<max(0, config.wordCount) {
            prepared.append(provider())
        }
        self.words = prepared
    }

    /// Test estándar con el mismo pool del arcade (S14, L15): el filtro sin acentos de
    /// la Cascada y el `WordCycler` barajado, para que el PPM sea comparable entre modos.
    /// No se duplica esa lógica: se reusa tal cual.
    public static func standard(config: Config = .init()) -> TimedTest {
        let bank = WordBank.spanish.filter(FallingWordGame.isPoolTypable)
        let cycler = WordCycler(bank)
        return TimedTest(config: config) { cycler.next() }
    }

    // MARK: - Derivados

    public var remaining: Double {
        max(0, Double(config.duration.rawValue) - elapsed)
    }

    /// S15: precisión = correctos / (correctos + incorrectos), 100% cuando no se tecleó nada.
    public var accuracy: Double {
        let total = correctChars + incorrectChars
        guard total > 0 else { return 1 }
        return Double(correctChars) / Double(total)
    }

    /// S15: PPM = (caracteres correctos / 5) / minutos transcurridos.
    public var wpm: Double {
        guard elapsed > 0 else { return 0 }
        return (Double(correctChars) / 5) / (elapsed / 60)
    }

    /// S15: PPM bruto = ((correctos + incorrectos) / 5) / minutos transcurridos.
    public var rawWpm: Double {
        guard elapsed > 0 else { return 0 }
        return (Double(correctChars + incorrectChars) / 5) / (elapsed / 60)
    }

    public var isRunning: Bool { phase == .running }

    // MARK: - Ciclo de vida

    public mutating func start() {
        guard phase == .ready else { return }
        phase = .running
    }

    /// Hace avanzar el tiempo. Sólo la UI llama esto; ninguna parte del motor mide su
    /// propio tiempo. Al llegar a la duración el tiempo se clampea al valor exacto,
    /// el test termina y la tanda cierra con `.finished`.
    @discardableResult
    public mutating func advance(by seconds: Double) -> [Event] {
        guard phase == .running, seconds > 0 else { return [] }
        elapsed += seconds

        let duration = Double(config.duration.rawValue)
        guard elapsed >= duration else { return [] }
        elapsed = duration
        phase = .finished
        return [.finished]
    }

    /// Tecleo permisivo (S15). El chunk se camina carácter por carácter porque un
    /// teclado de terceros con escritura por deslizado puede insertar varios de golpe
    /// (S13). Cualquier carácter que no sea espacio se agrega a la palabra en progreso
    /// sin contar todavía; el espacio completa la palabra y la juzga.
    @discardableResult
    public mutating func type(_ chunk: String) -> [Event] {
        guard phase == .running, !chunk.isEmpty else { return [] }

        var events: [Event] = []
        for char in chunk {
            if char == " " {
                // Doble espacio: no hay palabra en progreso, no completa nada y no cuenta.
                guard !typed.isEmpty else { continue }
                completeCurrentWord(into: &events)
            } else {
                typed.append(char)
            }
        }
        return events
    }

    /// Borra el último carácter de la palabra en progreso, sólo mientras corre. Nunca
    /// des-cuenta una palabra ya completada.
    @discardableResult
    public mutating func backspace() -> [Event] {
        guard phase == .running, !typed.isEmpty else { return [] }
        typed.removeLast()
        return []
    }

    // MARK: - Internos

    /// Juzga la palabra en progreso contra la esperada, posición por posición: cada
    /// posición coincidente suma un correcto, cada descoincidencia, cada carácter de
    /// más y cada carácter esperado nunca tecleado suman un incorrecto. El espacio
    /// final cuenta como correcto sólo si la palabra salió perfecta.
    private mutating func completeCurrentWord(into events: inout [Event]) {
        topUpWords()

        let expected = words[wordIndex]
        let typedChars = Array(typed)
        let expectedChars = Array(expected)

        var matched = 0
        for index in 0..<min(typedChars.count, expectedChars.count) {
            if typedChars[index] == expectedChars[index] {
                matched += 1
            } else {
                incorrectChars += 1
            }
        }
        incorrectChars += max(0, typedChars.count - expectedChars.count) // extra
        incorrectChars += max(0, expectedChars.count - typedChars.count) // missed

        let isCorrect = typed == expected
        correctChars += matched + (isCorrect ? 1 : 0) // el +1 es el espacio
        outcomes.append(WordOutcome(word: expected, typed: typed, isCorrect: isCorrect))
        events.append(.wordCompleted(correct: isCorrect))

        typed = ""
        wordIndex += 1
    }

    /// Mantiene la lista topped up: mientras el cursor esté a `wordBuffer` o menos del
    /// final, agrega palabras del proveedor.
    private mutating func topUpWords() {
        while words.count - wordIndex <= Self.wordBuffer {
            words.append(wordProvider())
        }
    }
}
