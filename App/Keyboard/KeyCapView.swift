import SwiftUI

/// A key cap that inserts text, changes page or shifts.
///
/// Pressing and holding a key with variants opens the accent popup; dragging while holding
/// walks the popup and releasing inserts the highlighted variant. That is the same gesture
/// the iPhone keyboard uses, and it is the gesture this trainer exists to teach (S8).
struct KeyCapView: View {
    let key: KeySpec
    let label: String
    let width: CGFloat
    /// Centre of this key inside its row, used to keep the popup on screen.
    let centerX: CGFloat
    let rowWidth: CGFloat
    let isHinted: Bool
    let isActive: Bool
    let isSpecial: Bool
    let insert: (String) -> Void
    let perform: () -> Void

    @State private var isPressed = false
    @State private var popupIndex: Int?
    @State private var holdTask: Task<Void, Never>?
    /// A hold cancelled by sliding off must not insert anything when the finger lifts.
    @State private var didCancelDrag = false

    private var cellWidth: CGFloat { max(width, 42) }

    private var popupWidth: CGFloat {
        cellWidth * CGFloat(key.variants.count)
    }

    /// Keeps the popup inside the row: the first cell starts centred on the key and the
    /// whole strip is shifted left when it would otherwise run off the screen edge.
    private var popupOffsetX: CGFloat {
        let desired = (popupWidth - cellWidth) / 2
        let maxAllowed = rowWidth - centerX - cellWidth / 2 - 2
        let minAllowed = -(centerX - cellWidth / 2 - 2)
        guard maxAllowed >= minAllowed else { return 0 }
        return min(max(desired, minAllowed), maxAllowed)
    }

    var body: some View {
        RoundedRectangle(cornerRadius: 8, style: .continuous)
            .fill(background)
            .overlay {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isHinted ? Theme.hint : .clear, lineWidth: 2)
            }
            .overlay {
                Text(label)
                    .font(.system(size: fontSize, weight: .regular))
                    .foregroundStyle(isHinted ? Theme.hint : Theme.keyLabel(isSpecial: isSpecial))
            }
            .frame(width: width, height: KeyboardLayout.keyHeight)
            .scaleEffect(isPressed ? 0.96 : 1)
            .overlay(alignment: .top) { popup }
            .zIndex(popupIndex == nil ? 0 : 30)
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .gesture(pressGesture)
            .accessibilityLabel(label)
            .onDisappear { holdTask?.cancel() }
    }

    private var fontSize: CGFloat {
        if case .space = key.kind { return 13 }
        if isSpecial { return 16 }
        return 22
    }

    private var background: Color {
        if isPressed || popupIndex != nil {
            return isSpecial ? Theme.specialKeyPressed : Theme.keyPressed
        }
        return isSpecial ? Theme.specialKey : Theme.key
    }

    // MARK: - Variant popup

    @ViewBuilder
    private var popup: some View {
        if let index = popupIndex, !key.variants.isEmpty {
            HStack(spacing: 0) {
                ForEach(Array(key.variants.enumerated()), id: \.offset) { offset, variant in
                    Text(variant)
                        .font(.system(size: 22))
                        .foregroundStyle(offset == index ? Theme.hint : Theme.keyLabel(isSpecial: false))
                        .frame(width: cellWidth, height: KeyboardLayout.keyHeight + 4)
                        .background(offset == index ? Theme.keyPressed : .clear)
                }
            }
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Theme.popupBackground)
                    .shadow(color: .black.opacity(0.35), radius: 8, y: 3)
            }
            .offset(x: popupOffsetX, y: -(KeyboardLayout.keyHeight + 10))
        }
    }

    // MARK: - Gesture

    private var pressGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if !isPressed && !didCancelDrag {
                    isPressed = true
                    scheduleHold()
                }
                if popupIndex != nil {
                    updateSelection(translation: value.translation.width)
                } else if abs(value.translation.width) > 18 || abs(value.translation.height) > 18 {
                    // Sliding off the key abandons the press, as on the system keyboard.
                    didCancelDrag = true
                    isPressed = false
                    holdTask?.cancel()
                    holdTask = nil
                }
            }
            .onEnded { _ in
                holdTask?.cancel()
                holdTask = nil

                if let index = popupIndex, key.variants.indices.contains(index) {
                    insert(key.variants[index])
                } else if !didCancelDrag {
                    perform()
                }

                popupIndex = nil
                isPressed = false
                didCancelDrag = false
            }
    }

    private func scheduleHold() {
        guard !key.variants.isEmpty else { return }
        holdTask?.cancel()
        holdTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(280))
            guard !Task.isCancelled else { return }
            popupIndex = 0
            Haptics.keyHold()
        }
    }

    private func updateSelection(translation: CGFloat) {
        guard !key.variants.isEmpty else { return }
        let steps = Int((translation / cellWidth).rounded())
        popupIndex = min(max(steps, 0), key.variants.count - 1)
    }
}
