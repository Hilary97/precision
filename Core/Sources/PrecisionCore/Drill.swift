/// A single focused typing exercise.
///
/// A drill is a small set of lines the player types over and over. Spec S2 asks for
/// short exercises that repeat until three perfect passes, so the drill owns both the
/// text and the number of perfect passes required to master it.
public struct Drill: Identifiable, Codable, Sendable, Hashable {
    public let id: String
    public let title: String
    public let subtitle: String
    /// The full target text. Lines are separated by `\n`.
    public let text: String
    /// Characters this drill trains, used to describe the drill and to bias statistics.
    public let focusKeys: String
    /// Perfect passes needed to master the drill (S6: three).
    public let requiredPerfectPasses: Int

    public init(
        id: String,
        title: String,
        subtitle: String,
        text: String,
        focusKeys: String,
        requiredPerfectPasses: Int = 3
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.text = text
        self.focusKeys = focusKeys
        self.requiredPerfectPasses = requiredPerfectPasses
    }

    /// The drill text split into the lines the player types in order.
    public var lines: [String] {
        let split = text.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        return split.isEmpty ? [""] : split
    }
}
