import SwiftUI

/// The keyboard the game draws on screen.
///
/// iOS gives no way to read or replace the system keyboard, and a custom keyboard extension
/// cannot host a text field, so a typing trainer has to draw its own. That is also what makes
/// per-key accuracy measurable at all: the system keyboard would autocorrect the mistakes away.
struct KeyboardView: View {
    /// The character the drill is waiting for, used to light up the key that produces it.
    var hint: Character?
    var onInsert: (String) -> Void

    @State private var page: KeyboardPage = .letters
    @State private var isShifted = false

    var body: some View {
        VStack(spacing: KeyboardLayout.rowSpacing) {
            ForEach(Array(KeyboardLayout.rows(for: page).enumerated()), id: \.offset) { _, keys in
                row(keys)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
        .padding(.bottom, 6)
        .background(Theme.keyboardBackground.ignoresSafeArea(edges: .bottom))
    }

    private func row(_ keys: [KeySpec]) -> some View {
        GeometryReader { proxy in
            let spacing = KeyboardLayout.keySpacing
            let totalUnits = keys.reduce(0.0) { $0 + $1.width }
            let gaps = spacing * CGFloat(max(keys.count - 1, 0))
            let unit = max(0, (proxy.size.width - gaps) / CGFloat(max(totalUnits, 1)))
            let widths: [CGFloat] = keys.map { max(unit * CGFloat($0.width), 22) }
            let hinted = hintedKeyIDs

            HStack(spacing: spacing) {
                ForEach(keys.indices, id: \.self) { index in
                    let key = keys[index]
                    KeyCapView(
                        key: key,
                        label: label(for: key),
                        width: widths[index],
                        centerX: centerX(at: index, widths: widths, spacing: spacing),
                        rowWidth: proxy.size.width,
                        isHinted: hinted.contains(key.id),
                        isActive: isShifted && key.kind == .shift,
                        isSpecial: !key.isCharacterKey
                    ) { text in
                        insert(text)
                    } perform: {
                        perform(key)
                    }
                }
            }
            .frame(width: proxy.size.width, alignment: .leading)
        }
        .frame(height: KeyboardLayout.keyHeight)
    }

    private func centerX(at index: Int, widths: [CGFloat], spacing: CGFloat) -> CGFloat {
        let leading = widths.prefix(index).reduce(0, +) + spacing * CGFloat(index)
        return leading + widths[index] / 2
    }

    private func label(for key: KeySpec) -> String {
        switch key.kind {
        case let .character(value):
            return isShifted ? value.uppercased() : value
        case .shift:
            return isShifted ? "⇪" : "⇧"
        case let .page(target):
            switch target {
            case .letters: return "ABC"
            case .numbers: return "123"
            case .symbols: return "#+="
            }
        case .space:
            return "espacio"
        }
    }

    /// Keys to light up for the expected character: the exact key when the page has it,
    /// otherwise the key that hides it behind press-and-hold (á lives on `a`, ¿ on `?`).
    private var hintedKeyIDs: Set<String> {
        guard let hint else { return [] }
        let target = KeyboardLayout.hintKey(for: hint)
        let keys = KeyboardLayout.rows(for: page).flatMap { $0 }

        let exact = keys.filter { $0.baseCharacter?.lowercased() == target }.map(\.id)
        if !exact.isEmpty {
            var ids = Set(exact)
            if hint.isUppercase { ids.insert("key-shift") }
            return ids
        }

        return Set(
            keys.filter { key in key.variants.contains { $0.lowercased() == target } }.map(\.id)
        )
    }

    private func insert(_ text: String) {
        onInsert(isShifted ? text.uppercased() : text)
        if isShifted { isShifted = false }
    }

    private func perform(_ key: KeySpec) {
        switch key.kind {
        case .shift:
            isShifted.toggle()
        case let .page(target):
            page = target
        case .space:
            insert(" ")
        case .character:
            insert(key.baseCharacter ?? "")
        }
    }
}
