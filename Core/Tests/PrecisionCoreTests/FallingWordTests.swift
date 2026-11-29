import Testing

@testable import PrecisionCore

/// S10 — palabras que caen: hay que completarlas antes de que toquen el fondo.
/// S12 — una palabra que toca el fondo cuesta una vida y la partida termina al quedarse
/// sin vidas; el puntaje premia palabras completadas y combos seguidos.
/// S13 — el motor acepta inserciones de varios caracteres (teclados de terceros con
/// deslizado) y las evalúa como una unidad, en orden, en vez de descartarlas.
@Suite("FallingWordGame")
struct FallingWordTests {

    // MARK: - Helpers

    /// Proveedor de palabras determinista: entrega la lista en orden, en ciclo.
    /// Necesita lock (clase) porque la cápsula del motor es `@Sendable`.
    private final class SeededWords: @unchecked Sendable {
        private let words: [String]
        private var index = 0

        init(_ words: [String]) {
            self.words = words
        }

        func next() -> String {
            defer { index += 1 }
            return words[index % words.count]
        }
    }

    private func seeded(_ words: [String]) -> @Sendable () -> String {
        let source = SeededWords(words)
        return { source.next() }
    }

    /// Config de test: espawn frecuente y caída lenta, para avanzar el tiempo a mano.
    private func makeConfig(
        lives: Int = 3,
        lanes: Int = 3,
        spawnInterval: Double = 1.0,
        initialFallDuration: Double = 10,
        minimumFallDuration: Double = 10,
        fallDurationDecreasePerWord: Double = 0,
        scorePerWord: Int = 10,
        comboBonus: Int = 5
    ) -> FallingWordGame.Config {
        FallingWordGame.Config(
            lives: lives,
            lanes: lanes,
            spawnInterval: spawnInterval,
            initialFallDuration: initialFallDuration,
            minimumFallDuration: minimumFallDuration,
            fallDurationDecreasePerWord: fallDurationDecreasePerWord,
            scorePerWord: scorePerWord,
            comboBonus: comboBonus
        )
    }

    /// Partida nueva arrancada, con la primera palabra ya en pantalla (posición 0).
    private func startedGame(
        config: FallingWordGame.Config? = nil,
        words: [String] = ["casa"]
    ) -> FallingWordGame {
        var game = FallingWordGame(
            config: config ?? makeConfig(),
            words: seeded(words)
        )
        game.start()
        game.advance(by: 0.001)
        return game
    }

    // MARK: - S10: spawn y caída

    @Test("La primera palabra aparece en el primer avance, en la posición 0")
    func firstSpawnAppearsImmediately() {
        var game = FallingWordGame(config: makeConfig(), words: seeded(["casa"]))
        game.start()
        game.advance(by: 2.2)

        #expect(game.words.count == 1)
        #expect(game.words[0].text == "casa")
        #expect(game.words[0].progress == 0)
        #expect(game.words[0].verticalPosition == 0)
        #expect(game.elapsed == 2.2)
    }

    @Test("advance baja cada palabra según segundos / duración de caída")
    func advanceMovesWordsDown() {
        var game = startedGame()
        let before = game.words[0]

        let events = game.advance(by: 1.0)

        #expect(events.isEmpty)
        #expect(game.words[0].text == "casa")
        #expect(game.words[0].verticalPosition == before.verticalPosition + 0.1)
    }

    @Test("La cadencia de espawn es determinista: acumula tiempo, no reloj")
    func spawnCadenceIsDeterministic() {
        var game = FallingWordGame(
            config: makeConfig(),
            words: seeded(["casa", "perro", "mesa", "gato"])
        )
        game.start()

        let first = game.advance(by: 0.001)
        #expect(first.compactMap(\.spawnedText) == ["casa"])

        let second = game.advance(by: 2.5)
        #expect(second.compactMap(\.spawnedText) == ["perro", "mesa"])

        // 0.4 s de espawn acumulado: todavía no cruza el umbral.
        let third = game.advance(by: 0.4)
        #expect(third.compactMap(\.spawnedText).isEmpty)

        // Con estos 0.2 s más cruza el límite y aparece la cuarta palabra.
        let fourth = game.advance(by: 0.2)
        #expect(fourth.compactMap(\.spawnedText) == ["gato"])

        #expect(game.words.map(\.text) == ["casa", "perro", "mesa", "gato"])
    }

    @Test("Nunca espawnea una palabra idéntica a una ya en pantalla")
    func neverSpawnsDuplicateOfOnScreenWord() {
        var game = FallingWordGame(
            config: makeConfig(),
            words: seeded(["casa", "casa", "perro"])
        )
        game.start()

        game.advance(by: 0.001)  // spawn "casa"
        let second = game.advance(by: 1.0)  // el proveedor repite "casa": se salta
        let third = game.advance(by: 1.0)  // proveedor pasa a "perro": sí aparece

        let texts = game.words.map(\.text)
        #expect(texts == ["casa", "perro"])
        #expect(second.compactMap(\.spawnedText).isEmpty)
        #expect(third.compactMap(\.spawnedText) == ["perro"])
    }

    @Test("El espawn prefiere un carril libre; si están todos ocupados, el más alto")
    func spawnPrefersFreeLane() {
        var game = FallingWordGame(
            config: makeConfig(lanes: 3),
            words: seeded(["casa", "perro", "mesa", "gato", "che"])
        )
        game.start()

        game.advance(by: 0.001)  // casa → carril 0 (el único libre)
        game.advance(by: 1.0)  // perro → carril 1
        game.advance(by: 1.0)  // mesa → carril 2

        #expect(game.words.map(\.lane) == [0, 1, 2])

        game.advance(by: 1.0)  // gato: todos ocupados → carril 2, donde está "mesa",
                               // la palabra menos caída de las tres (la más arriba)
        #expect(game.words.map(\.lane) == [0, 1, 2, 2])
    }

    // MARK: - S10/S13: tecleo

    @Test("Un prefijo correcto hace crecer el progreso y deja la palabra en pantalla")
    func prefixBufferingKeepsWordOnScreen() {
        var game = startedGame()

        let events = game.type("ca")

        #expect(events.isEmpty)
        #expect(game.buffer == "ca")
        #expect(game.words[0].text == "casa")
        #expect(game.words[0].progress == 2)
        #expect(game.words[0].isComplete == false)
    }

    @Test("El match exacto completa la palabra, la saca y suma puntaje")
    func exactMatchCompletesAndScores() {
        var game = startedGame()

        let events = game.type("casa")

        #expect(events == [.wordCompleted("casa")])
        #expect(game.words.isEmpty)
        #expect(game.buffer.isEmpty)
        #expect(game.score == 10)  // scorePerWord 10, el combo aún era 0
        #expect(game.combo == 1)
        #expect(game.bestCombo == 1)
        #expect(game.clearedWords == 1)
    }

    @Test("El combo premia palabras completadas seguidas")
    func comboGrowsOnSuccess() {
        var game = startedGame(words: ["casa", "perro", "mesa", "gato", "che"])

        game.type("casa")
        game.advance(by: 1.0)  // spawn "perro"

        let second = game.type("perro")

        #expect(second == [.wordCompleted("perro")])
        #expect(game.score == 10 + 15)  // 10 + 5 bonus × combo 1
        #expect(game.combo == 2)
        #expect(game.bestCombo == 2)
    }

    @Test("Una letra equivocada suma un error y resetea el combo")
    func wrongLetterResetsCombo() {
        var game = startedGame(words: ["casa", "perro", "mesa", "gato", "che"])

        game.type("casa")
        game.advance(by: 1.0)  // spawn "perro"

        let wrong = game.type("perox")

        #expect(wrong.contains(.wrongLetter(remaining: 3)))
        #expect(game.combo == 0)
        #expect(game.mistakes == 1)
        // "perox" recortado: "per" sigue siendo prefijo de "perro" ("pero" ya no matchea).
        #expect(game.buffer == "per")
        #expect(game.words.count == 1)
        #expect(game.words[0].progress == 3)
        #expect(game.score == 10)  // el error no toca el puntaje ganado
    }

    @Test("Un chunk de varios caracteres que matchea completa en una sola llamada")
    func multiCharacterChunkCompletesInOneCall() {
        var game = FallingWordGame(
            config: makeConfig(),
            words: seeded(["mañana", "pingüino"])
        )
        game.start()
        game.advance(by: 1.0)  // espawnea "mañana" y "pingüino" (intervalo ya vencido)
        #expect(game.words.map(\.text) == ["mañana", "pingüino"])

        let events = game.type("mañana")

        #expect(events == [.wordCompleted("mañana")])
        #expect(game.words.map(\.text) == ["pingüino"])
        #expect(game.buffer.isEmpty)
        #expect(game.clearedWords == 1)
        #expect(game.score == 10)
        #expect(game.combo == 1)
    }

    @Test("Un chunk parcialmente equivocado se recorta en lugar de descartarse")
    func partiallyWrongChunkIsTrimmedNotDiscarded() {
        var game = startedGame()

        let events = game.type("casx")

        #expect(events == [.wrongLetter(remaining: 3)])
        #expect(game.buffer == "cas")
        #expect(game.words[0].progress == 3)
        #expect(game.words[0].isComplete == false)
        #expect(game.mistakes == 1)
        #expect(game.combo == 0)
    }

    @Test("El buffer recortado sigue vivo: se puede completar con la siguiente tecla")
    func bufferedPrefixContinuesAfterTrim() {
        var game = startedGame()

        game.type("casx")  // recortado a "cas"
        let finish = game.type("a")

        #expect(finish == [.wordCompleted("casa")])
        #expect(game.words.isEmpty)
        #expect(game.buffer.isEmpty)
    }

    // MARK: - S12: vidas y fin de partida

    @Test("Una palabra que toca el fondo cuesta una vida y resetea el combo")
    func wordReachingBottomCostsLifeAndResetsCombo() {
        var game = startedGame(
            config: makeConfig(initialFallDuration: 2, minimumFallDuration: 1),
            words: ["casa", "perro", "mesa", "gato", "che"]
        )

        game.type("casa")  // combo 1
        game.advance(by: 1.0)  // spawn "perro"

        let events = game.advance(by: 2.0)  // "perro" cae 2/2: toca el fondo (y espawnea mesa y gato)

        #expect(events.contains(.lifeLost(remainingLives: 2)))
        #expect(game.lives == 2)
        #expect(game.combo == 0)
        #expect(!game.words.contains { $0.text == "perro" })
        #expect(game.phase != .over)
    }

    @Test("La partida termina con .gameOver cuando las vidas llegan a cero")
    func gameOverAtZeroLives() {
        var game = FallingWordGame(
            config: makeConfig(lives: 1),
            words: seeded(["casa"])
        )
        game.start()
        game.advance(by: 1.0)  // spawn "casa"

        let events = game.advance(by: 10.0)  // "casa" toca el fondo

        #expect(events.contains(.lifeLost(remainingLives: 0)))
        #expect(events.last == .gameOver(score: 0))
        #expect(game.lives == 0)
        #expect(game.phase == .over)
        #expect(game.score == 0)

        // Después de game over no se mueve ni se registra nada.
        #expect(game.advance(by: 5.0).isEmpty)
        #expect(game.type("casa").isEmpty)
    }

    @Test("El .gameOver cierra la tanda: es el último evento del advance")
    func gameOverIsTheLastEventInTheBatch() {
        var game = FallingWordGame(
            config: makeConfig(lives: 1),
            words: seeded(["casa", "perro", "mesa", "gato", "che"])
        )
        game.start()
        game.advance(by: 0.001)  // spawn "casa"

        let events = game.advance(by: 10.0)

        #expect(!events.isEmpty)
        #expect(events.last == .gameOver(score: 0))
        #expect(events.contains(.lifeLost(remainingLives: 0)))
    }

    // MARK: - Dificultad creciente

    @Test("La duración de caída baja a medida que se despejan palabras")
    func fallDurationDecreasesAsWordsAreCleared() {
        let config = makeConfig(
            initialFallDuration: 10,
            minimumFallDuration: 1,
            fallDurationDecreasePerWord: 1.0
        )
        var game = FallingWordGame(
            config: config,
            words: seeded(["casa", "perro", "mesa", "gato", "che"])
        )
        game.start()
        game.advance(by: 0.001)  // casa en pantalla, aún sin caer
        #expect(game.words[0].verticalPosition == 0)

        game.type("casa")  // despejada 1: la duración pasa de 10 a 9

        game.advance(by: 1.0)  // espawnea "perro" en la posición 0
        game.advance(by: 1.0)  // "perro" cae 1/9; además espawnea "mesa"
        #expect(game.words.map(\.text) == ["perro", "mesa"])
        #expect(game.words[0].verticalPosition == 1.0 / 9.0)
    }

    @Test("La duración de caída no baja más allá del mínimo")
    func fallDurationRespectsMinimum() {
        let config = makeConfig(
            initialFallDuration: 10,
            minimumFallDuration: 6,
            fallDurationDecreasePerWord: 2.0
        )
        var game = FallingWordGame(
            config: config,
            words: seeded(["casa", "perro", "mesa", "gato", "che"])
        )
        game.start()
        game.advance(by: 0.001)  // casa en pantalla
        game.type("casa")  // despejada 1 → duración 8

        game.advance(by: 1.0)  // espawnea "perro"
        game.advance(by: 1.0)  // "perro" cae 1/8; espawnea "mesa"
        #expect(game.words[0].verticalPosition == 1.0 / 8.0)

        game.type("perro")  // despejada 2 → duración 6
        game.advance(by: 1.0)  // "mesa" cae 1/6 (mínimo alcance); espawnea "gato"
        #expect(game.words[0].verticalPosition == 1.0 / 6.0)

        game.type("mesa")  // despejada 3: bajaría a 4, pero el mínimo es 6
        game.advance(by: 1.0)  // "gato" cae 1/6; espawnea "che"
        #expect(game.words[0].verticalPosition == 1.0 / 6.0)
    }

    // MARK: - Fases y pausa

    @Test("advance mientras está pausado no mueve nada ni acumula tiempo")
    func advanceWhilePausedMovesNothing() {
        var game = startedGame()
        game.advance(by: 1.0)
        let wordsBefore = game.words
        let elapsedBefore = game.elapsed

        game.togglePause()
        let events = game.advance(by: 5.0)

        #expect(events.isEmpty)
        #expect(game.words == wordsBefore)
        #expect(game.elapsed == elapsedBefore)
        #expect(game.phase == .paused)
    }

    @Test("type antes de arrancar, pausado o terminado no hace nada; togglePause reanuda")
    func typeOutsidePlayingPhaseDoesNothing() {
        var game = FallingWordGame(config: makeConfig(), words: seeded(["casa"]))

        #expect(game.phase == .ready)
        #expect(game.type("ca").isEmpty)
        #expect(game.buffer.isEmpty)

        game.start()
        game.advance(by: 1.0)
        game.togglePause()  // pausa
        #expect(game.type("ca").isEmpty)
        #expect(game.buffer.isEmpty)

        game.togglePause()  // reanuda
        #expect(game.phase == .playing)
        #expect(game.type("ca").isEmpty)  // prefijo: sin eventos, pero el buffer crece
        #expect(game.buffer == "ca")
    }

    @Test("start arranca una partida nueva: fase playing y contadores en cero")
    func startInitializesFreshState() {
        var game = FallingWordGame(config: makeConfig(), words: seeded(["casa", "perro"]))

        #expect(game.phase == .ready)
        game.start()
        game.advance(by: 1.0)

        #expect(game.phase == .playing)
        #expect(game.lives == 3)
        #expect(game.score == 0)
        #expect(game.combo == 0)
        #expect(game.bestCombo == 0)
        #expect(game.clearedWords == 0)
        #expect(game.mistakes == 0)
        #expect(game.elapsed == 1.0)
        #expect(!game.words.isEmpty)
        #expect(game.buffer.isEmpty)
    }

    // MARK: - S3/S8/S9: español tecleable

    @Test("standard() usa el pool sin acentos de la Cascada y su config por defecto")
    func standardUsesTypableSpanishWords() {
        // La Cascada va a pura velocidad de tecleo: un acento exige pulsación larga en el
        // iPhone (S10 vía feedback del usuario: "y quta con acentos"). El pool admite
        // letras ASCII a-z, `ñ` (tecla propia del layout español) y espacios, nada más.
        let pool = WordBank.spanish.filter(FallingWordGame.isPoolTypable)
        #expect(!pool.isEmpty && pool.count < WordBank.spanish.count,
                "standard() parte de un pool filtrado del banco, no del banco entero")

        let game = FallingWordGame.standard()
        #expect(game.config.lives == 3)
        #expect(game.config.lanes == 3)
        #expect(game.config.spawnInterval == 2.2)
        #expect(game.config.initialFallDuration == 9)
        #expect(game.config.minimumFallDuration == 4.2)
        #expect(game.config.fallDurationDecreasePerWord == 0.15)
        #expect(game.config.scorePerWord == 10)
        #expect(game.config.comboBonus == 5)
        #expect(game.phase == .ready)
    }

    @Test("Palabras con caracteres fuera del pool quedan fuera del filtro")
    func nonTypableWordsAreExcluded() {
        // Antes el filtro sólo pedía letras; ahora además exige ASCII a-z (+ ñ + espacios),
        // así que acentos, dígitos y signos quedan fuera igual que antes.
        let words = ["casa", "2 kilos", "¡Buenísimo!", "¿Cómo", "menú 3"]
        let allowed = words.filter(FallingWordGame.isPoolTypable)

        #expect(allowed == ["casa"])
    }

    @Test("Una palabra acentuada que llegue al pool hoy sería rechazada")
    func accentedWordWouldBeRejected() {
        // Toda palabra acentuada del banco actual es también "tecleable" según la
        // regla vieja (isLetter), así que esta prueba es lo que impide que un
        // agregado acentuado futuro al banco vuelva a colarse en la Cascada.
        let accented = WordBank.spanish.filter { $0.contains(where: { "áéíóúü".contains($0) }) }
        #expect(!accented.isEmpty, "hay que fijar la regla contra contenido acentuado real")
        #expect(accented.allSatisfy { !FallingWordGame.isPoolTypable($0) })
    }

    @Test("El filtro del pool admite sólo a-z, ñ y espacios, y rechaza los acentos")
    func poolFilterAdmitsOnlyPlainLettersEnyeAndSpaces() {
        // La regla se fija sobre el filtro mismo, no sobre el contenido actual del banco:
        // si mañana alguien le agrega palabras acentuadas a WordBank, deben seguir fuera.
        #expect(FallingWordGame.isPoolTypable("casa"))
        #expect(FallingWordGame.isPoolTypable("año"))          // ñ tiene tecla propia: sí
        #expect(FallingWordGame.isPoolTypable("dos palabras")) // espacios: sí
        #expect(!FallingWordGame.isPoolTypable("más"))
        #expect(!FallingWordGame.isPoolTypable("café"))
        #expect(!FallingWordGame.isPoolTypable("pingüino"))    // ü también exige long-press
        #expect(!FallingWordGame.isPoolTypable("Árbol"))       // mayúscula acentuada: fuera
        #expect(!FallingWordGame.isPoolTypable("2 kilos"))
        #expect(!FallingWordGame.isPoolTypable("¡Buenísimo!"))
    }

    @Test("El pool de la Cascada queda sin acentos pero conserva ñ y abundancia sin ella")
    func cascadaPoolHasNoAccentsButKeepsEnyeVariety() {
        let pool = WordBank.spanish.filter(FallingWordGame.isPoolTypable)

        let accented: Set<Character> = ["á", "é", "í", "ó", "ú", "ü"]
        #expect(!pool.isEmpty)
        let accentedWords = pool.filter { $0.contains(where: accented.contains) }
        if !accentedWords.isEmpty {
            Issue.record("la Cascada no puede pedir una pulsación larga: \(accentedWords.joined(separator: ", "))")
        }
        #expect(pool.contains { $0.contains("ñ") }, "el pool debe seguir cubriendo la ñ")
        #expect(pool.contains { !$0.contains("ñ") }, "el pool no puede ser puro de ñ")
        // Pool grande: con el filtro el banco sigue rindiendo variedad, no tres palabras.
        #expect(pool.count >= 60, "el pool quedó chico")
        #expect(pool.count < WordBank.spanish.count, "los acentos del banco tienen que quedar fuera")
    }
}

// MARK: - Helpers de eventos

private extension GameEvent {
    var spawnedText: String? {
        if case .spawned(let text) = self { return text }
        return nil
    }
}
