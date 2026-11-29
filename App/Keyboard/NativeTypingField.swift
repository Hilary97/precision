import SwiftUI
import UIKit

/// A borderless `UITextField` that puts the iPhone's own keyboard (S9) in front of the drill.
///
/// Its only job is to deliver the player's real keystrokes, one change at a time, with every
/// correction feature off so each press is the player's own (S11). `keyboardType` stays
/// `.default` on purpose: an ASCII-only keyboard would take ñ and the accents off the Spanish
/// layout, and they are exactly the keys the drills train (S3, S8, S11).
///
/// The parent owns the text: `text` is always the accepted prefix of the current line, and
/// `revision` forces a re-sync after every processed change even when that prefix did not
/// move, so a wrong key never stays in the field (S5: the cursor does not advance).
struct NativeTypingField: UIViewRepresentable {
    var text: String
    /// Bumped by the parent after every processed change; drives the re-sync.
    var revision: Int
    /// Bumped to ask the field to take keyboard focus again (tap on the target card).
    var focusRequest: Int
    var onTextChange: (String) -> Void

    func makeUIView(context: Context) -> UITextField {
        let field = PrecisionTextField()

        // S11: no correction, no dictionary, no smart punctuation, no inline prediction.
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.smartQuotesType = .no
        field.smartDashesType = .no
        field.smartInsertDeleteType = .no
        if #available(iOS 17.0, *) {
            field.inlinePredictionType = .no
        }
        field.textContentType = nil
        field.autocapitalizationType = .none

        // The system keyboard, dark to match the app, Spanish layout untouched (S11).
        field.keyboardType = .default
        field.keyboardAppearance = .dark
        field.returnKeyType = .done

        // Invisible as a form field: it is part of the game, not a form.
        field.borderStyle = .none
        field.backgroundColor = .clear
        field.tintColor = .clear
        field.textColor = UIColor(Theme.primaryText)
        field.font = .monospacedSystemFont(ofSize: 15, weight: .regular)
        field.clearButtonMode = .never
        field.clearsOnBeginEditing = false
        field.placeholder = "Tecleá acá"

        field.delegate = context.coordinator
        field.addTarget(
            context.coordinator,
            action: #selector(Coordinator.editingChanged(_:)),
            for: .editingChanged
        )

        // `@FocusState` alone is unreliable for a representable; focus it once on appear so
        // the system keyboard is up without an extra tap.
        DispatchQueue.main.async {
            field.becomeFirstResponder()
        }

        return field
    }

    func updateUIView(_ field: UITextField, context: Context) {
        context.coordinator.onTextChange = onTextChange

        if context.coordinator.lastFocusRequest != focusRequest {
            context.coordinator.lastFocusRequest = focusRequest
            field.becomeFirstResponder()
        }

        // The field never grows past the accepted prefix: force it back whenever it diverges,
        // with the caret at the end.
        if field.text != text {
            field.text = text
            Self.moveCaretToEnd(field)
        }
        context.coordinator.lastText = text
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onTextChange: onTextChange)
    }

    private static func moveCaretToEnd(_ field: UITextField) {
        guard let end = field.textRange(from: field.endOfDocument, to: field.endOfDocument) else {
            return
        }
        field.selectedTextRange = end
    }

    // MARK: - Coordinator

    final class Coordinator: NSObject, UITextFieldDelegate {
        var onTextChange: (String) -> Void
        var lastText = ""
        var lastFocusRequest = 0

        init(onTextChange: @escaping (String) -> Void) {
            self.onTextChange = onTextChange
        }

        func textFieldShouldBeginEditing(_ textField: UITextField) -> Bool {
            true
        }

        /// The return key is not part of any drill line: keep the keyboard up and ignore it.
        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            false
        }

        /// Only user edits land here: a programmatic `field.text = ...` does not fire
        /// `.editingChanged`, which is what keeps the re-sync loop free of reentrancy.
        @objc func editingChanged(_ field: UITextField) {
            onTextChange(field.text ?? "")
        }
    }
}

/// The field without the menus: no copy, cut, paste or selection, so nothing can rewrite or
/// move the text the player typed.
private final class PrecisionTextField: UITextField {
    private static let blockedActions: Set<Selector> = [
        #selector(copy(_:)),
        #selector(cut(_:)),
        #selector(paste(_:)),
        #selector(select(_:)),
        #selector(selectAll(_:)),
        #selector(delete(_:)),
        #selector(toggleBoldface(_:)),
        #selector(toggleItalics(_:)),
        #selector(toggleUnderline(_:)),
    ]

    override func canPerformAction(_ action: Selector, withSender sender: Any?) -> Bool {
        if Self.blockedActions.contains(action) { return false }
        return super.canPerformAction(action, withSender: sender)
    }
}
