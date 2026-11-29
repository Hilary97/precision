import SwiftUI
import UIKit

/// Navigation route for the timed test screen (T13).
struct TimedTestRoute: Hashable {}

/// The monkeytype-style timed test screen (S14, S15): pick a duration, complete words
/// against the clock, and see PPM and accuracy at the end.
///
/// The engine (`TimedTest`) is clock-less: this view owns the only clock, a task loop that
/// measures the real delta between frames and hands it to `advance(by:)` with the same clamp
/// Cascada uses, so a backgrounded app cannot skip the test.
///
/// The typing is permissive (S15) — the whole difference from the drills. The field never
/// snaps back on a wrong character: the parent accepts whatever the keyboard wrote, the
/// field's text *is* the word in progress, and it is cleared only when a word completes.
/// The test starts on the first keystroke, like monkeytype; there is no "Empezar" button.
struct TimedTestView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model

    @State private var duration: TestDuration = .thirty
    @State private var test = TimedTest.standard(config: .init(duration: .thirty))
    /// The accepted field content: whatever the keyboard wrote for the word in progress
    /// (permissive, S15), or the tail after the last completed word. Cleared per word.
    @State private var fieldText = ""
    /// Bumped after every processed change so `NativeTypingField` re-syncs to `fieldText`.
    @State private var nativeRevision = 0
    /// Bumped to ask the field to take keyboard focus again (tap on the words area, restart).
    @State private var focusRequest = 0
    /// Guards `recordTest` to exactly once per finished run.
    @State private var recordedResult = false
    /// Whether the finished run beat the stored best for its duration.
    @State private var newBest = false

    /// How many upcoming words keep the three display lines full.
    private static let visibleWordCount = 21
    /// Fixed height for three wrapping lines of words.
    private static let wordsAreaHeight: CGFloat = 112

    var body: some View {
        VStack(spacing: 0) {
            durationSection
            hud
            wordsArea
                .frame(maxHeight: .infinity, alignment: .top)
            if test.phase == .ready {
                Text("Empezá a teclear para arrancar el reloj")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
                    .padding(.bottom, 14)
            }
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Test de tiempo")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { inputBar }
        .overlay { resultOverlay }
        .task(id: test.phase) { await runClock() }
        .onDisappear { resignKeyboard() }
    }

    // MARK: - Duration picker (S14)

    private var durationSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Picker("Duración", selection: $duration) {
                ForEach(TestDuration.allCases) { option in
                    Text(option.label).tag(option)
                }
            }
            .pickerStyle(.segmented)
            .onChange(of: duration) { _, newValue in
                restart(with: newValue)
            }

            // The stored best for the selected duration (S16).
            if let best = model.testBest(for: duration) {
                Text("Mejor: \(whole(best.wpm)) PPM · \(percent(best.accuracy))")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 6)
    }

    // MARK: - Live HUD

    private var hud: some View {
        HStack(alignment: .firstTextBaseline) {
            Text("\(Int(test.remaining.rounded())) s")
                .font(.system(size: 30, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.primaryText)
                .monospacedDigit()
            Spacer()
            HStack(spacing: 22) {
                hudStat(label: "PPM", value: whole(test.wpm))
                hudStat(label: "Precisión", value: percent(test.accuracy))
            }
        }
        .padding(.horizontal, 18)
        .padding(.bottom, 12)
        .accessibilityElement(children: .combine)
    }

    private func hudStat(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.primaryText)
                .monospacedDigit()
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: - Word display (monkeytype style)

    private var wordsArea: some View {
        let start = min(test.wordIndex, max(test.words.count - 1, 0))
        let visible = Array(test.words.dropFirst(start).prefix(Self.visibleWordCount))

        return WordFlowLayout {
            ForEach(Array(visible.enumerated()), id: \.offset) { index, word in
                wordView(word, isCurrent: index == 0)
            }
        }
        .padding(.horizontal, 18)
        .frame(height: Self.wordsAreaHeight, alignment: .topLeading)
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture { focusRequest += 1 }
        .accessibilityLabel("Palabras del test. Tocá para volver al teclado.")
    }

    @ViewBuilder
    private func wordView(_ word: String, isCurrent: Bool) -> some View {
        Group {
            if isCurrent {
                currentWordText
                    .background(alignment: .bottom) {
                        Rectangle()
                            .fill(Theme.secondaryText.opacity(0.55))
                            .frame(height: 1)
                            .offset(y: 3)
                    }
            } else {
                Text(word)
                    .foregroundColor(Theme.pendingText)
            }
        }
        .font(.system(size: 20, weight: .regular, design: .monospaced))
    }

    /// The word in progress: typed characters in `Theme.accent` when they match and
    /// `Theme.error` when they do not, untyped characters in `Theme.pendingText`, and a
    /// caret marking the next character. Monospaced, so the caret glyph takes one cell.
    private var currentWordText: Text {
        let expected = Array(test.words[test.wordIndex])
        let typed = Array(test.typed)

        var segments: [Text] = []
        for (index, char) in typed.enumerated() {
            let matches = index < expected.count && expected[index] == char
            segments.append(
                Text(String(char)).foregroundColor(matches ? Theme.accent : Theme.error)
            )
        }
        segments.append(Text("|").foregroundColor(Theme.primaryText.opacity(0.7)))
        for index in typed.count..<expected.count {
            segments.append(Text(String(expected[index])).foregroundColor(Theme.pendingText))
        }
        return segments.reduce(Text(""), +)
    }

    // MARK: - Input bar (S9, S11, S13, S15)

    private var inputBar: some View {
        NativeTypingField(
            text: fieldText,
            revision: nativeRevision,
            focusRequest: focusRequest
        ) { raw in
            handleSystemInput(raw)
        }
        .frame(height: 32)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(Theme.keyboardBackground.ignoresSafeArea(edges: .bottom))
    }

    /// Turns one field change into engine input (S15: permissive — never snaps back on a
    /// wrong character). The field's text is the accepted content itself, so it keeps
    /// whatever the player typed, right or wrong; it is cleared only when a word completes.
    private func handleSystemInput(_ raw: String) {
        let incoming = raw.filter { $0 != "\n" }
        defer { nativeRevision += 1 }

        guard test.phase != .finished else {
            fieldText = ""
            return
        }

        // Starts on the first keystroke, like monkeytype.
        if test.phase == .ready {
            test.start()
        }

        // Backspace: the field got shorter, so undo that many characters in the engine.
        // A word already completed is never un-completed: the engine refuses to touch
        // anything before its current word.
        if incoming.count < fieldText.count, fieldText.hasPrefix(incoming) {
            let removed = fieldText.count - incoming.count
            for _ in 0..<removed {
                test.backspace()
            }
            fieldText = incoming
            return
        }

        // Everything past the accepted prefix is new input, accepted as one chunk (S13).
        let chunk = TypingDelta.appended(accepted: fieldText, incoming: incoming)
        guard !chunk.isEmpty else {
            // A rewrite the delta rule cannot judge (third-party keyboard rewrote the
            // field): keep what it shows, feed nothing, stay out of a stuck state.
            fieldText = incoming
            return
        }

        let events = test.type(chunk)
        // A space inside the chunk completed a word: only the tail after the last space
        // belongs to the next word and stays in the field, matching the engine's buffer.
        if let lastSpace = chunk.lastIndex(of: " ") {
            fieldText = String(chunk[chunk.index(after: lastSpace)...])
        } else {
            fieldText = incoming
        }
        handleEvents(events)
    }

    // MARK: - Event handling

    private func handleEvents(_ events: [TimedTest.Event]) {
        for event in events {
            switch event {
            case .wordCompleted(let correct):
                if correct {
                    Haptics.correct()
                }
            case .finished:
                finishRun()
            }
        }
    }

    private func finishRun() {
        resignKeyboard()
        fieldText = ""

        // Exactly one record per finished run. At `.finished` the engine clamped
        // `elapsed` to the full duration, so this never records an empty run; the
        // `elapsed > 0` guard keeps that promise even if the engine ever changes.
        guard !recordedResult else { return }
        recordedResult = true
        guard test.elapsed > 0 else { return }

        let previous = model.testBest(for: test.config.duration)
        newBest = previous.map { test.wpm > $0.wpm } ?? true
        model.recordTest(test)
    }

    // MARK: - Clock

    /// The only clock in the test. Measures the real delta between frames and hands it to
    /// `advance(by:)`, clamped like Cascada so coming back from the background cannot skip
    /// the whole test in one frame.
    private func runClock() async {
        guard test.phase == .running else { return }
        var last = ContinuousClock.now
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1.0 / 60.0))
            if Task.isCancelled { break }
            let now = ContinuousClock.now
            let delta = now - last
            last = now
            let seconds = Double(delta.components.seconds)
                + Double(delta.components.attoseconds) / 1_000_000_000_000_000_000
            guard seconds > 0 else { continue }
            handleEvents(test.advance(by: min(seconds, 0.25)))
        }
    }

    // MARK: - Result card

    @ViewBuilder
    private var resultOverlay: some View {
        if test.phase == .finished {
            VStack(spacing: 14) {
                Text("Tiempo")
                    .font(.title2.bold())
                    .foregroundStyle(Theme.primaryText)
                Text("\(whole(test.wpm))")
                    .font(.system(size: 52, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.accent)
                Text("PPM")
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)

                HStack(spacing: 18) {
                    stat(label: "Precisión", value: percent(test.accuracy))
                    stat(label: "PPM bruto", value: whole(test.rawWpm))
                    stat(label: "Palabras", value: "\(test.outcomes.count)")
                }

                if newBest {
                    Text("¡Nueva mejor marca!")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Theme.accent)
                }

                Button {
                    restart(with: test.config.duration)
                } label: {
                    Text("Otra vez")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(Theme.background)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                Button {
                    dismiss()
                } label: {
                    Text("Volver")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.secondaryText)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
            }
            .padding(24)
            .frame(maxWidth: 320)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.45).ignoresSafeArea())
            .transition(.opacity)
        }
    }

    private func stat(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.primaryText)
                .monospacedDigit()
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: - Actions

    /// A fresh test for the given duration; the keyboard comes back up for the next run.
    private func restart(with newDuration: TestDuration) {
        duration = newDuration
        test = TimedTest.standard(config: .init(duration: newDuration))
        fieldText = ""
        recordedResult = false
        newBest = false
        nativeRevision += 1
        focusRequest += 1
    }

    private func resignKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil, from: nil, for: nil
        )
    }

    // MARK: - Formatting

    private func whole(_ value: Double) -> String {
        "\(Int(value.rounded()))"
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}

/// Wrapping rows for the upcoming words, monkeytype style (about three lines). A plain
/// flow layout: every word is sized naturally and placed left to right, wrapping to the
/// next line when it does not fit.
private struct WordFlowLayout: Layout {
    var wordSpacing: CGFloat = 12
    var lineSpacing: CGFloat = 9

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var (x, y, lineHeight) = (CGFloat(0), CGFloat(0), CGFloat(0))
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            x += size.width + wordSpacing
            lineHeight = max(lineHeight, size.height)
        }
        return CGSize(width: maxWidth.isFinite ? maxWidth : x, height: y + lineHeight)
    }

    func placeSubviews(
        in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
    ) {
        var (x, y, lineHeight) = (bounds.minX, bounds.minY, CGFloat(0))
        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > bounds.minX, x + size.width > bounds.maxX {
                x = bounds.minX
                y += lineHeight + lineSpacing
                lineHeight = 0
            }
            subview.place(at: CGPoint(x: x, y: y), anchor: .topLeading, proposal: .unspecified)
            x += size.width + wordSpacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
