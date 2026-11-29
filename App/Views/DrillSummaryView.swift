import SwiftUI

struct DrillSummaryView: View {
    let drill: Drill
    let session: DrillSession
    let onContinue: () -> Void
    let onFinish: () -> Void

    @Environment(\.dismiss) private var dismiss

    private var isMastered: Bool {
        session.perfectPasses >= drill.requiredPerfectPasses
    }

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 8) {
                Image(systemName: isMastered ? "checkmark.seal.fill" : "flag.checkered")
                    .font(.system(size: 44))
                    .foregroundStyle(isMastered ? Theme.accent : Theme.secondaryText)

                Text(isMastered ? "Drill dominado" : "Sesión terminada")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(Theme.primaryText)

                Text(drill.title)
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondaryText)
            }

            HStack(spacing: 10) {
                ForEach(0..<drill.requiredPerfectPasses, id: \.self) { slot in
                    Circle()
                        .fill(slot < session.perfectPasses ? Theme.accent : Theme.pendingText)
                        .frame(width: 12, height: 12)
                }
            }

            VStack(spacing: 0) {
                metric("Pasadas perfectas", "\(session.perfectPasses) de \(drill.requiredPerfectPasses)")
                Divider().overlay(Theme.surfaceRaised)
                metric("Precisión", "\(Int((session.sessionAccuracy * 100).rounded()))%")
                Divider().overlay(Theme.surfaceRaised)
                metric("Teclas", "\(session.totalKeystrokes)")
                Divider().overlay(Theme.surfaceRaised)
                metric("Errores", "\(session.totalKeystrokes - session.correctKeystrokes)")
            }
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))

            if !session.keyStats.weakestKeys(limit: 3).isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Para practicar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Theme.secondaryText)
                    HStack(spacing: 8) {
                        ForEach(session.keyStats.weakestKeys(limit: 3), id: \.character) { stat in
                            Text(KeyStats.label(for: Character(stat.character)))
                                .font(.system(size: 15, weight: .semibold, design: .monospaced))
                                .foregroundStyle(Theme.primaryText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Theme.surfaceRaised, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Spacer(minLength: 0)

            VStack(spacing: 10) {
                Button {
                    onContinue()
                    dismiss()
                } label: {
                    Text("Otra vez")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Theme.accent, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(Theme.background)
                }

                Button {
                    onFinish()
                    dismiss()
                } label: {
                    Text("Volver a los drills")
                        .font(.subheadline.weight(.medium))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .padding(22)
        .background(Theme.background.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationBackground(Theme.background)
    }

    private func metric(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(Theme.secondaryText)
            Spacer()
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundStyle(Theme.primaryText)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
