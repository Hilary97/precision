/// Works out which characters a strict drill still has to judge.
///
/// The system keyboard does not report keystrokes: it reports the field's whole text after
/// each change. Feeding that text back into the drill re-types the characters it already
/// accepted, and every one of them scores as an error against the character the drill is now
/// waiting for. Only the tail beyond the accepted prefix is new.
public enum TypingDelta {
    /// The characters in `incoming` that come after `accepted`.
    ///
    /// Returns an empty string when the text does not extend the accepted prefix (a deletion,
    /// or a keyboard that rewrote the field), because there is nothing new to judge: the field
    /// is re-synced to the accepted prefix by its owner.
    public static func appended(accepted: String, incoming: String) -> String {
        guard incoming.hasPrefix(accepted) else { return "" }
        return String(incoming.dropFirst(accepted.count))
    }
}
