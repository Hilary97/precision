import SwiftUI

struct DrillListView: View {
    @Environment(AppModel.self) private var model
    @State private var lockedMessage: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                summaryCard
                cascadaCard
                timedTestCard
                if let remedial = model.remedialDrill {
                    remedialCard(remedial)
                }
                VStack(spacing: 10) {
                    ForEach(Array(model.curriculum.drills.enumerated()), id: \.element.id) { index, drill in
                        row(drill: drill, index: index)
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 32)
        }
        .background(Theme.background.ignoresSafeArea())
        .navigationTitle("Precisión")
        .navigationBarTitleDisplayMode(.large)
        .overlay(alignment: .bottom) {
            if let lockedMessage {
                Text(lockedMessage)
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(Theme.warning)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Theme.surfaceRaised, in: Capsule())
                    .padding(.bottom, 12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    // MARK: - Cards

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sin reloj. Solo exactitud.")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.secondaryText)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(model.masteredCount)")
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.accent)
                Text("de \(model.curriculum.drills.count) drills dominados")
                    .font(.subheadline)
                    .foregroundStyle(Theme.primaryText)
            }

            ProgressView(value: Double(model.masteredCount), total: Double(max(model.curriculum.drills.count, 1)))
                .tint(Theme.accent)

            HStack(spacing: 18) {
                stat(label: "Precisión", value: percent(model.lifetimeAccuracy))
                stat(label: "Teclas", value: "\(model.totalKeystrokes)")
                stat(label: "Sesiones", value: "\(model.progress.sessions)")
            }

            if let storageError = model.storageError {
                Text(storageError)
                    .font(.footnote)
                    .foregroundStyle(Theme.error)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// Cascada (S10, S12): the arcade practice game. Pure practice and entertainment —
    /// it never writes to `Progress`.
    private var cascadaCard: some View {
        NavigationLink(value: CascadeRoute()) {
            HStack(spacing: 14) {
                Image(systemName: "drop.fill")
                    .font(.title2)
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Cascada")
                        .font(.headline)
                        .foregroundStyle(Theme.primaryText)
                    Text("Completá las palabras antes de que toquen el fondo")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(16)
            .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Juego de práctica")
    }

    /// Test de tiempo (S14): the monkeytype-style timed run. Writes only test bests,
    /// never drill progress.
    private var timedTestCard: some View {
        NavigationLink(value: TimedTestRoute()) {
            HStack(spacing: 14) {
                Image(systemName: "timer")
                    .font(.title2)
                    .foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Test de tiempo")
                        .font(.headline)
                        .foregroundStyle(Theme.primaryText)
                    Text("Elegí 15, 30 o 60 segundos y medí tu PPM")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(16)
            .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityHint("Test cronometrado estilo monkeytype")
    }

    private func remedialCard(_ drill: Drill) -> some View {
        NavigationLink(value: drill) {
            HStack(spacing: 14) {
                Image(systemName: "target")
                    .font(.title2)
                    .foregroundStyle(Theme.warning)
                VStack(alignment: .leading, spacing: 3) {
                    Text("Tus teclas flojas")
                        .font(.headline)
                        .foregroundStyle(Theme.primaryText)
                    Text("Drill generado: \(drill.subtitle)")
                        .font(.caption)
                        .foregroundStyle(Theme.secondaryText)
                        .lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(16)
            .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func stat(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.primaryText)
            Text(label)
                .font(.caption2)
                .foregroundStyle(Theme.secondaryText)
        }
    }

    // MARK: - Rows

    @ViewBuilder
    private func row(drill: Drill, index: Int) -> some View {
        let unlocked = model.isUnlocked(drill)
        let mastered = model.isMastered(drill)

        if unlocked {
            NavigationLink(value: drill) {
                rowContent(drill: drill, index: index, mastered: mastered, unlocked: true)
            }
            .buttonStyle(.plain)
        } else {
            Button {
                showLocked()
            } label: {
                rowContent(drill: drill, index: index, mastered: false, unlocked: false)
            }
            .buttonStyle(.plain)
        }
    }

    private func rowContent(drill: Drill, index: Int, mastered: Bool, unlocked: Bool) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(mastered ? Theme.accent.opacity(0.18) : Theme.surfaceRaised)
                if mastered {
                    Image(systemName: "checkmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(Theme.accent)
                } else if unlocked {
                    Text("\(index + 1)")
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.primaryText)
                } else {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Theme.secondaryText)
                }
            }
            .frame(width: 34, height: 34)

            VStack(alignment: .leading, spacing: 3) {
                Text(drill.title)
                    .font(.headline)
                    .foregroundStyle(unlocked ? Theme.primaryText : Theme.secondaryText)
                Text(drill.subtitle)
                    .font(.caption)
                    .foregroundStyle(Theme.secondaryText)
            }

            Spacer()

            passDots(drill: drill, unlocked: unlocked)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(
            Theme.surface.opacity(unlocked ? 1 : 0.45),
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(
                    model.nextDrill?.id == drill.id ? Theme.accent.opacity(0.55) : .clear,
                    lineWidth: 1.5
                )
        }
    }

    private func passDots(drill: Drill, unlocked: Bool) -> some View {
        let banked = model.perfectPasses(drill)
        return HStack(spacing: 5) {
            ForEach(0..<drill.requiredPerfectPasses, id: \.self) { slot in
                Circle()
                    .fill(slot < banked ? Theme.accent : Theme.pendingText.opacity(unlocked ? 1 : 0.5))
                    .frame(width: 8, height: 8)
            }
        }
    }

    private func showLocked() {
        Haptics.error()
        let message = "Terminá los drills anteriores para desbloquear este."
        withAnimation(.easeOut(duration: 0.2)) { lockedMessage = message }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.easeIn(duration: 0.2)) { lockedMessage = nil }
        }
    }

    private func percent(_ value: Double) -> String {
        "\(Int((value * 100).rounded()))%"
    }
}
