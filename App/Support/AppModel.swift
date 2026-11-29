import Foundation
import Observation

/// App-wide state: the curriculum, the saved progress, and the writes that keep them in sync.
///
/// The type is not `@MainActor`: SwiftUI views are already main-actor isolated and they are the
/// only ones touching it, while the pure core stays usable off the main actor.
@Observable
final class AppModel {
    let curriculum: Curriculum
    private(set) var progress: Progress
    private(set) var storageError: String?

    /// Whether the drills run on the system keyboard (S9, the default) or the drawn one.
    /// Assigning a different value persists it, so the choice survives relaunches.
    var inputMode: InputMode {
        didSet {
            guard oldValue != inputMode else { return }
            UserDefaults.standard.set(inputMode.rawValue, forKey: Self.inputModeKey)
        }
    }

    private let store: ProgressStore

    private static let inputModeKey = "inputMode"

    init(
        store: ProgressStore = JSONProgressStore.inApplicationSupport(),
        curriculum: Curriculum = .standard
    ) {
        self.store = store
        self.curriculum = curriculum
        self.progress = (try? store.load()) ?? .empty
        let saved = UserDefaults.standard.string(forKey: Self.inputModeKey)
        self.inputMode = saved.flatMap(InputMode.init(rawValue:)) ?? .system
    }

    func record(_ session: DrillSession) {
        progress.record(session: session)
        do {
            try store.save(progress)
            storageError = nil
        } catch {
            storageError = "No se pudo guardar el progreso: \(error.localizedDescription)"
        }
    }

    /// Banks a finished timed test as its duration's best (S16). Same store contract as
    /// `record(_:)`: the write either clears `storageError` or reports the failure.
    func recordTest(_ test: TimedTest) {
        progress.record(test: test)
        do {
            try store.save(progress)
            storageError = nil
        } catch {
            storageError = "No se pudo guardar el progreso: \(error.localizedDescription)"
        }
    }

    /// The stored best for one duration (S16), or `nil` when that duration was never run.
    func testBest(for duration: TestDuration) -> TestBest? {
        progress.best(for: duration)
    }

    func resetProgress() {
        progress = .empty
        try? store.save(progress)
    }

    // MARK: - Derived

    var weakKeys: [KeyStat] {
        progress.weakKeys(limit: 5)
    }

    var masteredCount: Int {
        curriculum.masteredCount(progress: progress)
    }

    var nextDrill: Drill? {
        curriculum.nextDrill(progress: progress)
    }

    /// A drill built from the keys that still cost errors (S2: no fallar nunca).
    var remedialDrill: Drill? {
        let keys = progress.weakKeys(limit: 4).compactMap { $0.character.first }
        guard !keys.isEmpty else { return nil }
        return Curriculum.remedial(for: keys)
    }

    func isUnlocked(_ drill: Drill) -> Bool {
        guard let index = curriculum.index(of: drill.id) else { return false }
        return curriculum.isUnlocked(at: index, progress: progress)
    }

    func isMastered(_ drill: Drill) -> Bool {
        progress.isMastered(drill: drill)
    }

    func perfectPasses(_ drill: Drill) -> Int {
        min(progress.entry(for: drill).perfectPasses, drill.requiredPerfectPasses)
    }

    var lifetimeAccuracy: Double {
        let keystrokes = progress.drills.values.reduce(0) { $0 + $1.totalKeystrokes }
        let errors = progress.drills.values.reduce(0) { $0 + $1.totalErrors }
        guard keystrokes > 0 else { return 1 }
        return Double(keystrokes - errors) / Double(keystrokes)
    }

    var totalKeystrokes: Int {
        progress.drills.values.reduce(0) { $0 + $1.totalKeystrokes }
    }
}
