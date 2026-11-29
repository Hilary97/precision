import Foundation
import Testing

@testable import PrecisionCore

/// S6 — un drill se domina al acumular 3 pasadas perfectas, y eso sobrevive a cerrar la app.
/// S2 — el progreso guarda el perfil de teclas flojas para el drill remedial.
@Suite("Progress")
struct ProgressTests {

    private func makeDrill(_ id: String = "test", requiredPerfectPasses: Int = 3) -> Drill {
        Drill(
            id: id,
            title: "Test",
            subtitle: "Test drill",
            text: "ab",
            focusKeys: "ab",
            requiredPerfectPasses: requiredPerfectPasses
        )
    }

    /// Runs `passes` passes over the drill's real text, making each one perfect or imperfect.
    private func run(passes: Int, perfect: Bool, drill: Drill) -> DrillSession {
        var session = DrillSession(drill: drill)
        let target = drill.lines.joined()
        for _ in 0..<passes {
            if !perfect { _ = session.type("~") }
            for character in target { _ = session.type(character) }
        }
        return session
    }

    // MARK: - Empty state

    @Test("Empty progress masters nothing")
    func emptyProgress() {
        let progress = Progress.empty

        #expect(progress.drills.isEmpty)
        #expect(progress.keyStats.stats.isEmpty)
        #expect(progress.sessions == 0)
        #expect(progress.isMastered(drill: makeDrill()) == false)
    }

    // MARK: - Recording a session

    @Test("Recording a session banks its perfect passes, keys and accuracy")
    func recordSession() {
        var progress = Progress.empty
        let drill = makeDrill()
        let session = run(passes: 2, perfect: true, drill: drill)

        progress.record(session: session, at: Date(timeIntervalSince1970: 1_000))

        let entry = progress.drills["test"]
        #expect(entry?.perfectPasses == 2)
        #expect(entry?.sessions == 1)
        #expect(entry?.totalKeystrokes == 4)
        #expect(entry?.totalErrors == 0)
        #expect(entry?.bestPassAccuracy == 1)
        #expect(entry?.lastPlayed == Date(timeIntervalSince1970: 1_000))
        #expect(progress.sessions == 1)
        #expect(progress.keyStats.stat(for: "a").attempts == 2)
    }

    @Test("Perfect passes accumulate across sessions until the drill is mastered")
    func masteryAccumulates() {
        var progress = Progress.empty
        let drill = makeDrill()

        progress.record(session: run(passes: 1, perfect: true, drill: drill), at: .init())
        #expect(progress.isMastered(drill: drill) == false)

        progress.record(session: run(passes: 1, perfect: true, drill: drill), at: .init())
        #expect(progress.isMastered(drill: drill) == false)

        progress.record(session: run(passes: 1, perfect: true, drill: drill), at: .init())
        #expect(progress.isMastered(drill: drill))
        #expect(progress.drills["test"]?.perfectPasses == 3)
    }

    @Test("An imperfect pass lowers accuracy but never removes banked perfect passes")
    func imperfectPassKeepsMastery() {
        var progress = Progress.empty
        let drill = makeDrill()
        progress.record(session: run(passes: 3, perfect: true, drill: drill), at: .init())

        progress.record(session: run(passes: 1, perfect: false, drill: drill), at: .init())

        #expect(progress.isMastered(drill: drill))
        #expect(progress.drills["test"]?.perfectPasses == 3)
        #expect(progress.drills["test"]?.totalErrors == 1)
        #expect(progress.drills["test"]?.bestPassAccuracy == 1)
    }

    @Test("Best accuracy only ever goes up")
    func bestAccuracy() {
        var progress = Progress.empty
        let drill = makeDrill()

        progress.record(session: run(passes: 1, perfect: false, drill: drill), at: .init())
        let firstBest = progress.drills["test"]?.bestPassAccuracy ?? 0
        #expect(firstBest < 1)

        progress.record(session: run(passes: 1, perfect: true, drill: drill), at: .init())
        #expect(progress.drills["test"]?.bestPassAccuracy == 1)
    }

    @Test("Weak keys are aggregated across drills and sessions")
    func aggregatedWeakKeys() {
        var progress = Progress.empty
        let drill = makeDrill()
        var session = DrillSession(drill: drill)

        _ = session.type("z")   // error on 'a'
        _ = session.type("a")
        _ = session.type("y")   // error on 'b'
        _ = session.type("b")

        progress.record(session: session, at: .init())

        #expect(progress.keyStats.weakestKeys().map(\.character) == ["b", "a"].sorted())
        #expect(progress.weakKeys(limit: 4).count == 2)
    }

    // MARK: - Unlocking

    @Test("Only the first drill is unlocked at the start")
    func initialUnlock() {
        let curriculum = Curriculum.standard

        #expect(curriculum.isUnlocked(at: 0, progress: .empty))
        #expect(curriculum.isUnlocked(at: 1, progress: .empty) == false)
    }

    @Test("A drill unlocks when the previous one is mastered, step by step")
    func sequentialUnlock() {
        let curriculum = Curriculum.standard
        var progress = Progress.empty
        let first = curriculum.drills[0]

        progress.record(session: run(passes: 3, perfect: true, drill: first), at: .init())

        #expect(curriculum.isUnlocked(at: 1, progress: progress))
        #expect(curriculum.isUnlocked(at: 2, progress: progress) == false)
        #expect(curriculum.masteredCount(progress: progress) == 1)
        #expect(curriculum.nextDrill(progress: progress)?.id == curriculum.drills[1].id)
    }

    // MARK: - Persistence

    @Test("Progress survives a save and load round trip")
    func roundTrip() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("precision-progress-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = JSONProgressStore(fileURL: directory.appendingPathComponent("progress.json"))

        var progress = Progress.empty
        let drill = makeDrill()
        progress.record(session: run(passes: 2, perfect: true, drill: drill), at: Date(timeIntervalSince1970: 42))
        try store.save(progress)

        let loaded = try store.load()

        #expect(loaded.drills["test"]?.perfectPasses == 2)
        #expect(loaded.keyStats.stat(for: "a").attempts == 2)
        #expect(loaded.sessions == 1)
    }

    @Test("A missing file loads as empty progress")
    func missingFile() throws {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("absent-\(UUID().uuidString).json")

        #expect(try JSONProgressStore(fileURL: url).load() == .empty)
    }

    @Test("A corrupt file loads as empty progress instead of crashing the app")
    func corruptFile() throws {
        let url = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("corrupt-\(UUID().uuidString).json")
        try Data("not json".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        #expect(try JSONProgressStore(fileURL: url).load() == .empty)
    }

    @Test("Saving creates the containing directory")
    func saveCreatesDirectory() throws {
        let directory = URL(fileURLWithPath: NSTemporaryDirectory())
            .appendingPathComponent("precision-deep-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }

        try JSONProgressStore(fileURL: directory.appendingPathComponent("progress.json")).save(.empty)

        #expect(FileManager.default.fileExists(atPath: directory.path))
    }
}
