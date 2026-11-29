import Foundation

extension Curriculum {
    /// Drills unlock in order: the first is always open, the rest need the previous mastered.
    public func isUnlocked(at index: Int, progress: Progress) -> Bool {
        guard drills.indices.contains(index) else { return false }
        guard index > 0 else { return true }
        return progress.isMastered(drill: drills[index - 1])
    }

    public func isLocked(at index: Int, progress: Progress) -> Bool {
        !isUnlocked(at: index, progress: progress)
    }

    public func masteredCount(progress: Progress) -> Int {
        drills.filter { progress.isMastered(drill: $0) }.count
    }

    /// The first drill that is unlocked but not mastered, i.e. where the player is right now.
    public func nextDrill(progress: Progress) -> Drill? {
        drills.first { !progress.isMastered(drill: $0) }
    }

    /// Perfect passes needed across the whole curriculum, for a global progress bar.
    public var totalPerfectPasses: Int {
        drills.reduce(0) { $0 + $1.requiredPerfectPasses }
    }

    public func bankedPerfectPasses(progress: Progress) -> Int {
        drills.reduce(0) { partial, drill in
            partial + min(progress.entry(for: drill).perfectPasses, drill.requiredPerfectPasses)
        }
    }
}
