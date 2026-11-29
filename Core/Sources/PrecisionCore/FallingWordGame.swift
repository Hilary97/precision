import Foundation

// MARK: - Modelos

/// Una palabra que cae por la pantalla (S10).
public struct FallingWord: Identifiable, Sendable, Equatable {
    public let id: Int
    public let text: String
    /// Caracteres tecleados correctamente desde el frente del buffer.
    public var progress: Int
    /// 0 = arriba, 1 = tocando el fondo.
    public var verticalPosition: Double
    public var lane: Int

    public init(id: Int, text: String, progress: Int, verticalPosition: Double, lane: Int) {
        self.id = id
        self.text = text
        self.progress = progress
        self.verticalPosition = verticalPosition
        self.lane = lane
    }

    public var isComplete: Bool { progress >= text.count }
}

/// Lo que pasa en cada paso del juego, para que la UI reaccione sin inspeccionar estado interno.
public enum GameEvent: Sendable, Equatable {
    case spawned(String)
    case wordCompleted(String)
    /// El buffer quedó reducido a su prefijo más largo que todavía matchea alguna palabra.
    case wrongLetter(remaining: Int)
    case lifeLost(remainingLives: Int)
    case gameOver(score: Int)
}

// MARK: - Motor

/// El motor del juego de palabras que caen (S10, S12, S13).
///
/// Es deliberadamente sin reloj: no hay `Date`, ni `Timer`, ni tareas dentro del motor.
/// Todo el paso del tiempo entra por `advance(by:)` — la UI es dueña del timer y llama
/// `advance` una vez por fotograma. Eso mantiene el motor puro, determinista y testeable
/// headlessly, igual que `DrillSession` (L4, S4).
public struct FallingWordGame: Sendable {
    public struct Config: Sendable, Equatable {
        public var lives: Int
        public var lanes: Int
        /// Segundos entre espawns.
        public var spawnInterval: Double
        /// Segundos que tarda una palabra (en la dificultad inicial) de arriba al fondo.
        public var initialFallDuration: Double
        public var minimumFallDuration: Double
        /// La duración de caída baja esto por cada palabra despejada (dificultad creciente).
        public var fallDurationDecreasePerWord: Double
        public var scorePerWord: Int
        /// Premia completar palabras seguidas: se multiplica por el combo vigente.
        public var comboBonus: Int

        public init(
            lives: Int = 3,
            lanes: Int = 3,
            spawnInterval: Double = 2.2,
            initialFallDuration: Double = 9,
            minimumFallDuration: Double = 4.2,
            fallDurationDecreasePerWord: Double = 0.15,
            scorePerWord: Int = 10,
            comboBonus: Int = 5
        ) {
            self.lives = lives
            self.lanes = lanes
            self.spawnInterval = spawnInterval
            self.initialFallDuration = initialFallDuration
            self.minimumFallDuration = minimumFallDuration
            self.fallDurationDecreasePerWord = fallDurationDecreasePerWord
            self.scorePerWord = scorePerWord
            self.comboBonus = comboBonus
        }
    }

    public enum Phase: Sendable, Equatable {
        case ready
        case playing
        case paused
        case over
    }

    public private(set) var config: Config
    public private(set) var phase: Phase = .ready
    public private(set) var words: [FallingWord] = []
    /// Lo tecleado hasta ahora: crece con cada pulsación y coincide con `progress`.
    public private(set) var buffer: String = ""
    public private(set) var lives: Int
    public private(set) var score: Int = 0
    public private(set) var combo: Int = 0
    public private(set) var bestCombo: Int = 0
    public private(set) var clearedWords: Int = 0
    public private(set) var mistakes: Int = 0
    /// Todo el tiempo que la UI le pasó a `advance(by:)`.
    public private(set) var elapsed: Double = 0

    private var wordProvider: @Sendable () -> String
    private var nextWordID = 0
    /// Tiempo de espawn acumulado desde que arrancó la partida. `start()` lo llena
    /// para que la primera palabra aparezca en el primer `advance`, y los intervalos
    /// siguientes sean exactamente `spawnInterval` uno después del otro.
    private var spawnAccumulator: Double = 0

    public init(
        config: Config = .init(),
        words wordProvider: @escaping @Sendable () -> String
    ) {
        self.config = config
        self.lives = config.lives
        self.wordProvider = wordProvider
    }

    /// Partida estándar con el banco de palabras español.
    ///
    /// S9/S3: fuera cualquier palabra con caracteres que un teclado español no pueda
    /// escribir (sólo valen letras, con `ñ` y acentos contando como letras, y espacios).
    /// Además, la Cascada va a pura velocidad de tecleo: un acento exige pulsación larga
    /// en el iPhone, que en un arcade es una sentencia de muerte, así que el pool se
    /// achica a `a`-`z` + `ñ` (tecla propia en el layout español) + espacios. Los acentos
    /// se entrenan a propósito en el drill `acentos`, no acá.
    /// No se normaliza nada: se matchea case-sensitively sobre la palabra tal cual,
    /// que ya está en minúsculas (el juego nunca pide mayúsculas).
    public static func standard(config: Config = .init()) -> FallingWordGame {
        let bank = WordBank.spanish.filter(isPoolTypable)
        let cycler = WordCycler(bank)
        return FallingWordGame(config: config) { cycler.next() }
    }

    /// Regla de admisión al pool de la Cascada: letras ASCII `a`-`z`, `ñ` y espacios.
    /// Los acentos (y `ü`) quedan afuera porque exigen pulsación larga, y todo lo
    /// no-ASCII más ni dígitos ni signos tampoco entran. Internal para que los
    /// tests fijen la regla misma, no sólo el contenido actual del banco.
    static func isPoolTypable(_ word: String) -> Bool {
        word.allSatisfy { char in
            (char >= "a" && char <= "z") || char == "ñ" || char == " "
        }
    }

    // MARK: - Ciclo de vida

    public mutating func start() {
        guard phase == .ready else { return }
        phase = .playing
        spawnAccumulator = config.spawnInterval
    }

    public mutating func togglePause() {
        switch phase {
        case .playing: phase = .paused
        case .paused: phase = .playing
        case .ready, .over: break
        }
    }

    /// Hace avanzar el tiempo. Sólo la UI llama esto; ninguna parte del motor mide su
    /// propio tiempo. Devuelve los eventos en el orden en que pasaron (`gameOver`,
    /// si está, siempre es el último).
    @discardableResult
    public mutating func advance(by seconds: Double) -> [GameEvent] {
        var events: [GameEvent] = []
        guard phase == .playing, seconds > 0 else { return events }
        elapsed += seconds

        // 1. Caída: cada palabra baja segundos / duración de caída vigente.
        let duration = fallDuration
        var survivors: [FallingWord] = []
        for var word in words {
            word.verticalPosition += seconds / duration
            if word.verticalPosition >= 1 {
                // S12: la palabra tocar el fondo cuesta una vida y rompe el combo.
                lives -= 1
                combo = 0
                events.append(.lifeLost(remainingLives: lives))
            } else {
                survivors.append(word)
            }
        }
        words = survivors
        endGameIfNeeded(&events)

        // 2. Espawn: acumulador de tiempo, no reloj. Puede espawnearse más de una
        //    palabra en un mismo `advance` si el chunk de tiempo es grande.
        if phase == .playing {
            spawnAccumulator += seconds
            while phase == .playing, spawnAccumulator >= config.spawnInterval,
                  config.spawnInterval > 0 {
                spawnAccumulator -= config.spawnInterval
                if let word = spawnOne() {
                    words.append(word)
                    events.append(.spawned(word.text))
                }
            }
        }

        endGameIfNeeded(&events)
        return events
    }

    /// Tecleo. S13: el chunk entero se agrega al buffer y se evalúa como una unidad,
    /// porque un teclado de terceros con escritura por deslizado puede insertar varios
    /// caracteres de golpe.
    @discardableResult
    public mutating func type(_ text: String) -> [GameEvent] {
        guard phase == .playing, !text.isEmpty else { return [] }
        buffer += text

        // 1. ¿El buffer es exactamente alguna palabra? Gana: la más cercana al fondo.
        if let best = words
            .filter({ $0.text == buffer })
            .max(by: { $0.verticalPosition < $1.verticalPosition }) {
            score += config.scorePerWord + config.comboBonus * combo
            combo += 1
            if combo > bestCombo { bestCombo = combo }
            clearedWords += 1
            words.removeAll { $0.id == best.id }
            buffer.removeAll(keepingCapacity: true)
            return [.wordCompleted(best.text)]
        }

        // 2. ¿El buffer es prefijo de alguna palabra activa? Se queda en el buffer y
        //    cada palabra que matchea muestra el progreso.
        if words.contains(where: { $0.text.hasPrefix(buffer) }) {
            words.mutateWhere(where: { $0.text.hasPrefix(buffer) }) { $0.progress = buffer.count }
            return []
        }

        // 3. Nada matchea: error. Se recorta el buffer a su prefijo más largo que
        //    todavía matchea, así un chunk con deslizado no se tira entero porque su
        //    último caracter fue equivocado (S13).
        mistakes += 1
        combo = 0

        var remaining = buffer.count
        while remaining > 0,
              !words.contains(where: { $0.text.hasPrefix(String(buffer.prefix(remaining))) }) {
            remaining -= 1
        }
        buffer = String(buffer.prefix(remaining))
        if !buffer.isEmpty {
            words.mutateWhere(where: { $0.text.hasPrefix(buffer) }) { $0.progress = buffer.count }
        }
        return [.wrongLetter(remaining: remaining)]
    }

    // MARK: - Derivados

    /// La duración de caída vigente: baja con las palabras despejadas hasta el mínimo.
    private var fallDuration: Double {
        let decreased = config.initialFallDuration
            - Double(clearedWords) * config.fallDurationDecreasePerWord
        return max(config.minimumFallDuration, decreased)
    }

    // MARK: - Internos

    private mutating func spawnOne() -> FallingWord? {
        let text = wordProvider()
        // Nada de duplicados en pantalla: cada buffer exacto debe completar la palabra.
        guard !words.contains(where: { $0.text == text }) else { return nil }

        let emptyLane = (0..<config.lanes).first { lane in
            !words.contains { $0.lane == lane }
        }
        let lane = emptyLane ?? {
            // Todos ocupados: el carril de la palabra más arriba de la pantalla.
            words.min(by: { $0.verticalPosition < $1.verticalPosition })?.lane ?? 0
        }()

        let id = nextWordID
        nextWordID += 1
        return FallingWord(
            id: id,
            text: text,
            progress: 0,
            verticalPosition: 0,
            lane: lane
        )
    }

    /// S12: al quedar sin vidas, la partida termina y la tanda de eventos cierra con
    /// `.gameOver`. Se puede llamar dos veces (después de caídas y de espawns) pero
    /// sólo la primera emite el evento.
    private mutating func endGameIfNeeded(_ events: inout [GameEvent]) {
        guard lives <= 0, phase == .playing else { return }
        phase = .over
        events.append(.gameOver(score: score))
    }
}

/// Ciclo barajado del banco de palabras para `standard()`.
///
/// Cada ciclo es un barajado fresco del banco entero, así dos partidas no arrancan con
/// las mismas palabras. Nunca suelta la misma palabra dos veces seguidas —ni en el borde
/// de ciclo— y nunca deja dos palabras con `ñ` juntas: si el siguiente candidato tiene
/// `ñ` y el anterior también, salta hacia adelante hasta el próximo candidato de la cola
/// sin `ñ`; si no hay ninguno, suelta el candidato de todos modos para que el flujo nunca
/// se trabe. State-owned, bajo un lock para poder ser `@Sendable` (lo captura un
/// proveedor `@escaping @Sendable`).
final class WordCycler: @unchecked Sendable {
    private let lock = NSLock()
    private let words: [String]
    private let shuffle: @Sendable ([String]) -> [String]
    private var queue: [String] = []
    private var previous: String?

    init(
        _ words: [String],
        shuffle: @escaping @Sendable ([String]) -> [String] = { $0.shuffled() }
    ) {
        self.words = words
        self.shuffle = shuffle
    }

    func next() -> String {
        lock.lock()
        defer { lock.unlock() }
        guard !words.isEmpty else { return "" }

        var candidate = take()
        if !acceptable(candidate) {
            // Salteo hacia adelante hasta un candidato que sí esté bien (descartando los
            // que no); si el resto de la cola no tiene ninguno, suelto el candidato de
            // todos modos: el juego nunca puede quedar esperando una palabra.
            while let alternative = popCandidate() {
                if acceptable(alternative) {
                    candidate = alternative
                    break
                }
            }
        }
        previous = candidate
        return candidate
    }

    /// Saca el próximo candidato, reponiendo la cola con un barajado fresco del banco
    /// entero al agotarse.
    private func take() -> String {
        if queue.isEmpty {
            queue = shuffle(words)
        }
        if queue.isEmpty {
            // Defensa: un barajado inyectado que devuelva vacío tampoco puede trabar el juego.
            queue = words
        }
        return queue.removeFirst()
    }

    private func popCandidate() -> String? {
        queue.isEmpty ? nil : queue.removeFirst()
    }

    /// Un candidato está bien si no repite la anterior y no pega dos palabras con `ñ`.
    private func acceptable(_ word: String) -> Bool {
        guard let previous else { return true }
        if word == previous { return false }
        if word.contains("ñ"), previous.contains("ñ") { return false }
        return true
    }
}

private extension Array {
    mutating func mutateWhere(where condition: (Element) -> Bool,
                              _ mutate: (inout Element) -> Void) {
        for index in indices where condition(self[index]) {
            mutate(&self[index])
        }
    }
}
