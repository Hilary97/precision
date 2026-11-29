import SwiftUI
import UIKit

/// Navigation route for the Cascada screen (T11).
struct CascadeRoute: Hashable {}

/// The arcade screen (S10, S12): words fall down lanes and the player completes them before
/// they touch the bottom. Practice and entertainment only — it never touches `Progress` and
/// does not affect drill mastery or the weak-key profile.
///
/// The engine (`FallingWordGame`) is clock-less by design: this view owns the only clock, a
/// task loop that measures the real delta between frames and hands it to `advance(by:)`.
/// The input bar mirrors the drill's system-keyboard path (S9, S11): a borderless
/// `NativeTypingField` whose every change goes to the engine as one whole chunk (S13) — the
/// engine owns the buffer, so the field is always re-synced back to empty.
struct CascadaView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var game = FallingWordGame.standard()
    /// Forces `NativeTypingField` back to its empty buffer after every change, even when the
    /// engine ignored the input (paused, game over): otherwise a keystroke typed while paused
    /// would sit in the field and ride along with the next real keystroke.
    @State private var nativeRevision = 0
    @State private var focusRequest = 0
    @State private var isErrorFlashing = false
    @State private var shakeCount = 0
    @State private var pendingFlash: ClearedFlash?
    @State private var clearedFlash: ClearedFlash?

    /// Where a word was when it got cleared, so its capsule can flash in place before going.
    private struct ClearedFlash: Equatable {
        let text: String
        let lane: Int
        let verticalPosition: Double
    }

    private static let capsuleHeight: CGFloat = 38

    var body: some View {
        VStack(spacing: 0) {
            hud
                .modifier(ShakeEffect(animatableData: CGFloat(shakeCount)))
            playArea
                .frame(maxHeight: .infinity)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Cascada")
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom, spacing: 0) { inputBar }
        .overlay { phaseOverlay }
        .task(id: game.phase) { await runClock() }
        .onDisappear { resignKeyboard() }
    }

    // MARK: - HUD

    private var hud: some View {
        HStack(spacing: 14) {
            hearts
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("\(game.score)")
                    .font(.system(size: 24, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.primaryText)
                    .contentTransition(.numericText())
                HStack(spacing: 8) {
                    if game.combo >= 2 {
                        Text("x\(game.combo)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.accent)
                    }
                    Text("mejor x\(game.bestCombo)")
                        .font(.caption2)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            pauseButton
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 10)
        .animation(.easeOut(duration: 0.2), value: game.score)
    }

    private var hearts: some View {
        HStack(spacing: 4) {
            ForEach(0..<max(game.config.lives, 1), id: \.self) { slot in
                Image(systemName: slot < game.lives ? "heart.fill" : "heart")
                    .font(.system(size: 15))
                    .foregroundStyle(slot < game.lives ? Theme.error : Theme.pendingText)
            }
        }
        .accessibilityLabel("Vidas: \(game.lives) de \(game.config.lives)")
    }

    private var pauseButton: some View {
        Button {
            togglePause()
        } label: {
            Image(systemName: game.phase == .paused ? "play.fill" : "pause.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(Theme.primaryText)
                .frame(width: 32, height: 32)
                .background(Theme.surfaceRaised, in: Circle())
        }
        .buttonStyle(.plain)
        .disabled(game.phase != .playing && game.phase != .paused)
        .accessibilityLabel(game.phase == .paused ? "Reanudar" : "Pausar")
    }

    // MARK: - Play area

    private var playArea: some View {
        GeometryReader { geo in
            let lanes = max(game.config.lanes, 1)
            let laneWidth = geo.size.width / CGFloat(lanes)
            ZStack(alignment: .topLeading) {
                laneSeparators(lanes: lanes, laneWidth: laneWidth, height: geo.size.height)
                ForEach(game.words) { word in
                    wordCapsule(word, laneWidth: laneWidth)
                        .position(x: laneWidth * (CGFloat(word.lane) + 0.5),
                                  y: positionY(word.verticalPosition, in: geo))
                }
                if let clearedFlash {
                    flashCapsule(clearedFlash, laneWidth: laneWidth)
                        .position(x: laneWidth * (CGFloat(clearedFlash.lane) + 0.5),
                                  y: positionY(clearedFlash.verticalPosition, in: geo))
                }
            }
        }
        .clipped()
        .overlay {
            RoundedRectangle(cornerRadius: 0, style: .continuous)
                .strokeBorder(isErrorFlashing ? Theme.error : .clear, lineWidth: 2)
        }
    }

    @ViewBuilder
    private func laneSeparators(lanes: Int, laneWidth: CGFloat, height: CGFloat) -> some View {
        if lanes > 1 {
            ForEach(1..<lanes, id: \.self) { index in
                Rectangle()
                    .fill(Theme.pendingText.opacity(0.18))
                    .frame(width: 1, height: height)
                    .position(x: laneWidth * CGFloat(index), y: height / 2)
            }
        }
    }

    private func wordCapsule(_ word: FallingWord, laneWidth: CGFloat) -> some View {
        let matchedEnd = word.text.index(
            word.text.startIndex,
            offsetBy: min(word.progress, word.text.count)
        )
        let matched = String(word.text[..<matchedEnd])
        let rest = String(word.text[matchedEnd...])

        return (Text(matched).foregroundColor(Theme.accent)
                + Text(rest).foregroundColor(Theme.primaryText))
            .font(.system(size: 17, weight: .semibold, design: .monospaced))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(maxWidth: max(laneWidth - 12, 40))
            .background(Theme.surfaceRaised, in: Capsule())
    }

    private func flashCapsule(_ flash: ClearedFlash, laneWidth: CGFloat) -> some View {
        Text(flash.text)
            .font(.system(size: 17, weight: .semibold, design: .monospaced))
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .frame(maxWidth: max(laneWidth - 12, 40))
            .background(Theme.accent, in: Capsule())
            .foregroundStyle(Theme.background)
            .transition(.opacity)
    }

    private func positionY(_ verticalPosition: Double, in geo: GeometryProxy) -> CGFloat {
        let travel = max(geo.size.height - Self.capsuleHeight - 8, 0)
        return Self.capsuleHeight / 2 + 4 + verticalPosition * travel
    }

    // MARK: - Input bar (S9, S11, S13)

    private var inputBar: some View {
        VStack(spacing: 0) {
            bufferStrip
            NativeTypingField(
                text: "",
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

    private var bufferStrip: some View {
        HStack(spacing: 0) {
            if game.buffer.isEmpty {
                Text("Tecleá la palabra que cae")
                    .font(.system(size: 14, design: .monospaced))
                    .foregroundStyle(Theme.secondaryText)
            } else {
                Text(game.buffer)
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

    /// Feeds the system keyboard's change into the engine as one whole chunk (S13): the engine
    /// already judges multi-character inserts in order, so the view never splits them. The
    /// field is then forced back to empty because the buffer lives in the engine.
    private func handleSystemInput(_ raw: String) {
        let chunk = raw.filter { $0 != "\n" }
        defer { nativeRevision += 1 }
        guard game.phase == .playing, !chunk.isEmpty else { return }

        // Snapshot where a word this chunk would complete sits, so the capsule can flash in
        // place before the engine removes it (same "closest to the bottom wins" rule).
        pendingFlash = {
            let buffer = game.buffer + chunk
            guard let best = game.words
                .filter({ $0.text == buffer })
                .max(by: { $0.verticalPosition < $1.verticalPosition })
            else { return nil }
            return ClearedFlash(
                text: best.text,
                lane: best.lane,
                verticalPosition: best.verticalPosition
            )
        }()

        apply(game.type(chunk))
    }

    // MARK: - Event handling

    private func apply(_ events: [GameEvent]) {
        for event in events {
            switch event {
            case .spawned:
                break
            case .wordCompleted:
                Haptics.passComplete()
                if let pending = pendingFlash {
                    showClearedFlash(pending)
                }
                pendingFlash = nil
            case .wrongLetter:
                Haptics.error()
                flashError()
            case .lifeLost:
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred(intensity: 1)
                withAnimation(.easeInOut(duration: 0.4)) { shakeCount += 1 }
            case .gameOver:
                // Drop the keyboard so it does not fight the end card.
                resignKeyboard()
            }
        }
    }

    private func showClearedFlash(_ flash: ClearedFlash) {
        withAnimation(.easeOut(duration: 0.15)) { clearedFlash = flash }
        Task {
            try? await Task.sleep(for: .seconds(0.4))
            withAnimation(.easeIn(duration: 0.25)) { clearedFlash = nil }
        }
    }

    private func flashError() {
        withAnimation(.easeOut(duration: 0.08)) { isErrorFlashing = true }
        Task {
            try? await Task.sleep(for: .milliseconds(160))
            withAnimation(.easeIn(duration: 0.12)) { isErrorFlashing = false }
        }
    }

    // MARK: - Clock

    /// The only clock in the game. The view measures the delta between frames and hands it to
    /// `advance(by:)`; the engine stays clock-less, like `DrillSession` (S4's construction).
    /// The delta is clamped so coming back from the background does not drop every life at
    /// once behind the player's back.
    private func runClock() async {
        guard game.phase == .playing else { return }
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
            apply(game.advance(by: min(seconds, 0.25)))
        }
    }

    // MARK: - Overlays

    @ViewBuilder
    private var phaseOverlay: some View {
        switch game.phase {
        case .ready:
            centerCard { readyCard }
        case .paused:
            centerCard { pauseCard }
        case .over:
            centerCard { endCard }
        case .playing:
            EmptyView()
        }
    }

    @ViewBuilder
    private func centerCard<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        content()
            .padding(24)
            .frame(maxWidth: 320)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(isErrorFlashing ? Theme.error : .clear, lineWidth: 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color.black.opacity(0.45).ignoresSafeArea())
    }

    private var readyCard: some View {
        VStack(spacing: 14) {
            Image(systemName: "drop.fill")
                .font(.largeTitle)
                .foregroundStyle(Theme.accent)
            Text("Cascada")
                .font(.title2.bold())
                .foregroundStyle(Theme.primaryText)
            Text("Completá las palabras antes de que toquen el fondo.")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
            Text("Empezá cuando quieras")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
            Button {
                game.start()
                focusRequest += 1
            } label: {
                Text("Empezar")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(Theme.background)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Theme.accent, in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private var pauseCard: some View {
        VStack(spacing: 14) {
            Text("Pausa")
                .font(.title3.bold())
                .foregroundStyle(Theme.primaryText)
            Text("Las palabras quedan congeladas hasta que vuelvas.")
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
                .multilineTextAlignment(.center)
            Button {
                togglePause()
            } label: {
                Text("Reanudar")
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
    }

    private var endCard: some View {
        VStack(spacing: 14) {
            Text("Se acabó")
                .font(.title2.bold())
                .foregroundStyle(Theme.primaryText)
            Text("\(game.score)")
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.accent)
            Text("puntos")
                .font(.caption)
                .foregroundStyle(Theme.secondaryText)
            HStack(spacing: 18) {
                stat(label: "Mejor combo", value: "x\(game.bestCombo)")
                stat(label: "Palabras", value: "\(game.clearedWords)")
                stat(label: "Errores", value: "\(game.mistakes)")
            }
            Button {
                restart()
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
    }

    private func stat(label: String, value: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.primaryText)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: - Actions

    private func togglePause() {
        game.togglePause()
        if game.phase == .paused {
            // The keyboard must not fight the pause overlay.
            resignKeyboard()
        } else if game.phase == .playing {
            focusRequest += 1
        }
    }

    private func restart() {
        game = FallingWordGame.standard()
        game.start()
        clearedFlash = nil
        pendingFlash = nil
        focusRequest += 1
    }

    private func resignKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil, from: nil, for: nil
        )
    }
}

/// Horizontal shake used when a life is lost. The phase advances in one animated step, so the
/// sine sweeps the HUD side to side once.
private struct ShakeEffect: GeometryEffect {
    var animatableData: CGFloat

    func effectValue(size: CGSize) -> ProjectionTransform {
        guard animatableData != 0 else { return ProjectionTransform(.identity) }
        let translation = 8 * sin(animatableData * .pi * 6)
        return ProjectionTransform(CGAffineTransform(translationX: translation, y: 0))
    }
}
