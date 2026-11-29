import Foundation
import Testing

@testable import PrecisionCore

/// S10 — la Cascada debe mostrar palabras al azar y variadas: ni el orden del banco ni
/// un bloque entero de palabras con `ñ` al arranque ("Coloca palabras que al azar no
/// puras con ñ"). Estas pruebas fijan el ciclo barajado que usa
/// `FallingWordGame.standard()`.
@Suite("WordCycler")
struct WordCyclerTests {

    // MARK: - Helpers

    /// Punta de observación para el barajo inyectado: cuenta llamadas y registra lo
    /// recibido. Clase con lock porque la cápsula es `@Sendable`.
    private final class ShuffleSpy: @unchecked Sendable {
        private let lock = NSLock()
        private var calls = 0
        private var received: [[String]] = []

        func record(_ words: [String]) {
            lock.lock()
            defer { lock.unlock() }
            calls += 1
            received.append(words)
        }

        var callCount: Int {
            lock.lock()
            defer { lock.unlock() }
            return calls
        }

        var poolsReceived: [[String]] {
            lock.lock()
            defer { lock.unlock() }
            return received
        }
    }

    /// Contador de emisiones para la prueba de concurrencia.
    private final class Counter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0

        func bump() {
            lock.lock()
            defer { lock.unlock() }
            count += 1
        }

        var total: Int {
            lock.lock()
            defer { lock.unlock() }
            return count
        }
    }

    // MARK: - Banco

    @Test("El banco tiene palabras con ñ y sin ella, y todas son tecleables")
    func poolHasBothKindsAndAllWordsAreTypable() {
        let bank = WordBank.spanish

        #expect(bank.contains { $0.contains("ñ") }, "el banco debe seguir cubriendo la ñ")
        #expect(bank.contains { !$0.contains("ñ") }, "el banco no puede ser puro de ñ")
        #expect(bank.allSatisfy { $0.allSatisfy { $0.isLetter } },
                "cada palabra debe ser tecleable en un teclado español: sólo letras")
    }

    // MARK: - El orden de juego ya no es el orden del banco

    @Test("Con un barajo invertido, el orden de juego es el banco al revés")
    func reversingShufflerReversesThePlayOrder() {
        let pool = ["mas", "sol", "rio", "luz", "año"]
        let cycler = WordCycler(pool, shuffle: { Array($0.reversed()) })

        let emitted = (0..<(2 * pool.count)).map { _ in cycler.next() }

        let expected = Array(repeating: Array(pool.reversed()), count: 2).flatMap { $0 }
        #expect(emitted == expected)
    }

    @Test("Cada ciclo se repone con un barajo fresco del banco entero")
    func eachCycleIsAFreshShuffleOfTheWholePool() {
        let pool = ["mas", "sol", "año"]
        let spy = ShuffleSpy()
        let cycler = WordCycler(pool, shuffle: { words in
            spy.record(words)
            return words
        })

        // Siete emisiones cruzan tres repuestos: uno al arrancar y uno por cada
        // agotamiento de cola (emisiones 1, 4 y 7).
        let emitted = (0..<7).map { _ in cycler.next() }

        #expect(spy.callCount == 3, "un barajo fresco por ciclo, no uno global")
        #expect(spy.poolsReceived.allSatisfy { $0 == pool },
                "el barajo siempre recibe el banco entero, no lo que quedó de la cola")
        // Tres ciclos completos, cada palabra exactamente una vez por ciclo.
        let firstCycle = Array(emitted[0..<3])
        let secondCycle = Array(emitted[3..<6])
        #expect(Set(firstCycle) == Set(pool))
        #expect(Set(secondCycle) == Set(pool))
    }

    // MARK: - Sin repeticiones ni grupos de ñ

    @Test("Un ciclo completo suelta cada palabra exactamente una vez")
    func fullCycleEmitsEveryWordExactlyOnce() {
        let pool = ["mas", "sol", "rio", "luz", "año", "café"]
        let cycler = WordCycler(pool, shuffle: { $0 })

        let emitted = (0..<pool.count).map { _ in cycler.next() }

        #expect(Set(emitted) == Set(pool))
        #expect(emitted.count == pool.count)
        #expect(Set(emitted).count == pool.count)
    }

    @Test("La misma palabra nunca sale dos veces seguidas, tampoco en el borde de ciclo")
    func noWordEmittedTwiceInARowAcrossCycles() {
        let pool = ["mas", "año", "sol", "cañón"]
        let cycler = WordCycler(pool, shuffle: { $0 })

        // Tres ciclos completos y una emisión de más para cruzar el borde otro vez.
        let emitted = (0..<(3 * pool.count + 1)).map { _ in cycler.next() }

        for (previous, word) in zip(emitted, emitted.dropFirst()) {
            #expect(previous != word, "la palabra se repitió seguida: \(emitted)")
        }
        #expect(emitted.count == 13)
        #expect(emitted.allSatisfy { pool.contains($0) })
    }

    @Test("Dos palabras con ñ nunca salen seguidas aunque el barajo las junte")
    func noTwoÑWordsComeOutConsecutivelyEvenWhenTheShufflePutsThemTogether() {
        let pool = ["cañón", "mañana", "mas"]
        let cycler = WordCycler(pool, shuffle: { $0 })  // identidad: deja las ñ juntas

        let emitted = (0..<8).map { _ in cycler.next() }

        for (previous, word) in zip(emitted, emitted.dropFirst()) {
            #expect(!(previous.contains("ñ") && word.contains("ñ")),
                    "dos ñ seguidas: \(emitted)")
        }
        // Fijado determinista: "mañana" (pegada a "cañón") se saltea y sale "mas",
        // el próximo candidato de la cola sin ñ.
        #expect(emitted == Array(repeating: ["cañón", "mas"], count: 4).flatMap { $0 })
    }

    // MARK: - Nunca se traba

    @Test("Con un banco de una sola palabra con ñ, el flujo no se traba ni devuelve vacío")
    func singleWordStreamNeverStalls() {
        let cycler = WordCycler(["cañón"])

        for _ in 0..<20 {
            #expect(cycler.next() == "cañón")
        }
    }

    // MARK: - Concurrencia

    @Test("next() es seguro desde tareas concurrentes: cada llamada devuelve una palabra")
    func concurrentNextCallsStaySafe() async {
        let cycler = WordCycler(["mas", "sol", "año", "cañón"])
        let counter = Counter()
        let calls = 20

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<calls {
                group.addTask {
                    let word = cycler.next()
                    #expect(!word.isEmpty)
                    counter.bump()
                }
            }
            for await _ in group {}
        }

        #expect(counter.total == calls)
    }
}
