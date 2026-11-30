import SwiftUI

struct DrillView: View {
    let drill: Drill

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var session: DrillSession
    @State private var banner: PassBanner?
    @State private var isErrorFlashing = false
    @State private var isShowingSummary = false
    @State private var didRecord = false
    @State private var nativeRevision = 0
    @State private var focusRequest = 0

    init(drill: Drill) {
        self.drill = drill
        _session = State(initialValue: DrillSession(drill: drill))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            target
            Spacer(minLength: 0)
        }
        .contentShape(Rectangle())
        .onTapGesture { focusRequest += 1 }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            switch model.inputMode {
            case .system:
                systemInputBar
            case .game:
                KeyboardView(hint: session.expectedCharacter) { text in
                    type(text)
                }
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle(drill.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Reiniciar") { restart() }
                    .font(.footnote)
            }
        }
        .overlay(alignment: .top) { bannerView }
        .onDisappear { recordIfNeeded() }
        .sheet(isPresented: $isShowingSummary) {
            DrillSummaryView(
                drill: drill,
                session: session,
                onContinue: restart,
                onFinish: {
                    isShowingSummary = false
                    dismiss()
                }
            )
            .interactiveDismissDisabled()
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack(alignment: .center) {
                passDots
                Spacer()
                accuracyBadge
            }
            HStack(spacing: 16) {
                Text(errorSummary)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(session.passErrors == 0 ? Theme.accent : Theme.error)
                Spacer()
                Text("Pasada \(min(session.perfectPasses + 1, drill.requiredPerfectPasses)) de \(drill.requiredPerfectPasses)")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 6)
        .padding(.bottom, 14)
    }

    private var passDots: some View {
        HStack(spacing: 7) {
            ForEach(0..<drill.requiredPerfectPasses, id: \.self) { slot in
                Circle()
                    .fill(slot < session.perfectPasses ? Theme.accent : Theme.pendingText)
                    .frame(width: 10, height: 10)
            }
        }
    }

    private var accuracyBadge: some View {
        Text(percent(session.passAccuracy))
            .font(.system(size: 15, weight: .semibold, design: .rounded))
            .foregroundStyle(session.passAccuracy == 1 ? Theme.accent : Theme.primaryText)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Theme.surfaceRaised, in: Capsule())
            .accessibilityLabel("Precisión de la pasada")
    }

    private var errorSummary: String {
        switch session.passErrors {
        case 0: return "Sin errores"
        case 1: return "1 error"
        default: return "\(session.passErrors) errores"
        }
    }

    // MARK: - Target

    private var target: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(drill.subtitle)
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)

            CharacterStrip(
                characters: session.currentLineCharacters,
                typedCount: session.characterIndex,
                isErrorFlashing: isErrorFlashing
            )

            remainingLines

            ProgressView(value: session.passProgress)
                .tint(Theme.accent)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(isErrorFlashing ? Theme.error : .clear, lineWidth: 2)
        }
        .padding(.horizontal, 16)
    }

    @ViewBuilder
    private var remainingLines: some View {
        let lines = drill.lines
        if session.lineIndex + 1 < lines.count {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(session.lineIndex + 1..<lines.count, id: \.self) { index in
                    Text(lines[index])
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(Theme.secondaryText.opacity(0.6))
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
    }

    // MARK: - Banner

    private enum PassBanner: Equatable {
        case perfect(banked: Int, required: Int)
        case imperfect(errors: Int)
    }

    @ViewBuilder
    private var bannerView: some View {
        if let banner {
            let text: String = {
                switch banner {
                case let .perfect(banked, required): return "Pasada perfecta · \(banked) de \(required)"
                case let .imperfect(errors): return "\(errors) error\(errors == 1 ? "" : "es") · no cuenta"
                }
            }()
            let isPerfect: Bool = {
                if case .perfect = banner { return true }
                return false
            }()

            Text(text)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isPerfect ? Theme.background : Theme.background)
                .padding(.horizontal, 18)
                .padding(.vertical, 10)
                .background(isPerfect ? Theme.accent : Theme.warning, in: Capsule())
                .padding(.top, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: banner) {
                    try? await Task.sleep(for: .seconds(1.8))
                    withAnimation(.easeInOut(duration: 0.25)) { self.banner = nil }
                }
        }
    }

    // MARK: - System keyboard (S9, S11)

    /// The characters the strict engine already accepted for the current line: what the player
    /// sees landed, since the field itself only ever shows this prefix.
    private var acceptedPrefix: String {
        let line = session.currentLineCharacters
        let count = min(session.characterIndex, line.count)
        return String(line[..<count])
    }

    private var systemInputBar: some View {
        VStack(spacing: 0) {
            acceptedStrip
            NativeTypingField(
                text: acceptedPrefix,
                revision: nativeRevision,
                focusRequest: focusRequest
            ) { raw in
                handleSystemInput(raw)
            }
            .frame(height: 32)
            .padding(.horizontal, 16)
            .padding(.vertical, 3)
        }
        .background(Theme.keyboardBackground.ignoresSafeArea(edges: .bottom))
    }

    private var acceptedStrip: some View {
        HStack(spacing: 0) {
            if acceptedPrefix.isEmpty {
                Text("Tecleá con el teclado del iPhone")
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
            } else {
                Text(acceptedPrefix)
                    .font(.system(size: 16, weight: .semibold, design: .monospaced))
                    .foregroundStyle(Theme.accent)
                    .lineLimit(1)
                    .truncationMode(.head)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.top, 7)
        .padding(.bottom, 2)
    }

    /// Feeds the system keyboard's text into the engine one character at a time — a third-party
    /// slide keyboard can insert several at once (S13), and each one is judged in order — then
    /// bumps the revision so the field is forced back to the accepted prefix: on a wrong key
    /// the extra character disappears and the cursor did not advance (S5).
    /// Feeds only the characters the field gained since the last sync.
    ///
    /// The field holds `acceptedPrefix + what was just typed`, so its whole text must never be
    /// replayed into the engine: that re-types the accepted prefix and scores an error on every
    /// keystroke. After feeding, the revision bump re-syncs the field, which is what removes a
    /// rejected character (S5: the cursor did not advance).
    private func handleSystemInput(_ raw: String) {
        let delta = TypingDelta.appended(accepted: acceptedPrefix, incoming: raw)
        for character in delta where character != "\n" {
            type(character)
        }
        nativeRevision += 1
    }

    // MARK: - Input

    private func type(_ text: String) {
        guard let character = text.first else { return }
        type(character)
    }

    private func type(_ character: Character) {
        let errorsBefore = session.passErrors
        let result = session.type(character)

        switch result.kind {
        case .ignored:
            break
        case .incorrect:
            Haptics.error()
            flashError()
        case .correct:
            Haptics.correct()
            guard result.didCompletePass else { return }

            if result.passWasPerfect {
                Haptics.passComplete()
                show(.perfect(banked: session.perfectPasses, required: drill.requiredPerfectPasses))
            } else {
                show(.imperfect(errors: errorsBefore))
            }

            if result.didCompleteDrill {
                Haptics.mastered()
                finish()
            }
        }
    }

    private func show(_ banner: PassBanner) {
        withAnimation(.spring(duration: 0.3)) { self.banner = banner }
    }

    private func flashError() {
        withAnimation(.easeOut(duration: 0.08)) { isErrorFlashing = true }
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            withAnimation(.easeIn(duration: 0.12)) { isErrorFlashing = false }
        }
    }

    private func finish() {
        recordIfNeeded()
        isShowingSummary = true
    }

    /// Records the sitting exactly once, however it ends: mastery, "Reiniciar", or
    /// leaving the screen mid-sitting. `Progress.sessions` counts sittings, not passes.
    private func recordIfNeeded() {
        guard !didRecord, session.totalKeystrokes > 0 else { return }
        didRecord = true
        model.record(session)
    }

    private func restart() {
        recordIfNeeded()
        session = DrillSession(drill: drill)
        banner = nil
        didRecord = false
        isShowingSummary = false
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

/// The line being typed, one cell per character, wrapping on narrow screens.
private struct CharacterStrip: View {
    let characters: [Character]
    let typedCount: Int
    let isErrorFlashing: Bool

    private let cellWidth: CGFloat = 22
    private let cellHeight: CGFloat = 38
    private let columns = 15

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, indices in
                HStack(spacing: 0) {
                    ForEach(indices, id: \.self) { index in
                        cell(at: index)
                    }
                }
            }
        }
    }

    private var rows: [[Int]] {
        let count = max(characters.count, 1)
        return stride(from: 0, to: count, by: columns).map { start in
            Array(start..<min(start + columns, characters.count))
        }
    }

    private func cell(at index: Int) -> some View {
        let isCurrent = index == typedCount
        let isTyped = index < typedCount
        let character = index < characters.count ? characters[index] : " "

        return VStack(spacing: 2) {
            Text(display(character))
                .font(.system(size: 24, weight: isCurrent ? .bold : .medium, design: .monospaced))
                .foregroundStyle(color(isTyped: isTyped, isCurrent: isCurrent))
            Rectangle()
                .fill(isCurrent ? (isErrorFlashing ? Theme.error : Theme.accent) : .clear)
                .frame(height: 2)
        }
        .frame(width: cellWidth, height: cellHeight)
    }

    private func color(isTyped: Bool, isCurrent: Bool) -> Color {
        if isCurrent { return isErrorFlashing ? Theme.error : Theme.primaryText }
        return isTyped ? Theme.accent : Theme.pendingText
    }

    /// A space is drawn as a gap, not as a glyph: the cell stays empty so the player sees
    /// where the word ends without mistaking the space for a character to type. The cell
    /// keeps its width and height, so the underline still marks it when it is the next key.
    private func display(_ character: Character) -> String {
        character == " " ? " " : String(character)
    }
}
