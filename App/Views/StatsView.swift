import SwiftUI

struct StatsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingReset = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    accuracyCard
                    weakKeysCard
                    keyboardCard
                    resetCard
                }
                .padding(18)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Estadísticas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Listo") { dismiss() }
                }
            }
            .confirmationDialog(
                "¿Borrar todo el historial?",
                isPresented: $isConfirmingReset,
                titleVisibility: .visible
            ) {
                Button("Borrar historial", role: .destructive) {
                    model.resetProgress()
                }
                Button("Cancelar", role: .cancel) {}
            } message: {
                Text("Se pierden los drills dominados y el perfil de teclas flojas.")
            }
        }
        .preferredColorScheme(.dark)
    }

    private var accuracyCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Precisión histórica")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.secondaryText)

            Text("\(Int((model.lifetimeAccuracy * 100).rounded()))%")
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .foregroundStyle(model.lifetimeAccuracy >= 0.98 ? Theme.accent : Theme.primaryText)

            Text("\(model.totalKeystrokes) teclas en \(model.progress.sessions) sesiones")
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    @ViewBuilder
    private var weakKeysCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Teclas que fallan")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.secondaryText)

            if model.weakKeys.isEmpty {
                Text("Ninguna todavía. Ese es el objetivo.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            } else {
                ForEach(Array(model.weakKeys.enumerated()), id: \.offset) { _, stat in
                    HStack(spacing: 12) {
                        Text(stat.label)
                            .font(.system(size: 15, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Theme.primaryText)
                            .frame(width: 62, alignment: .leading)

                        ProgressView(value: stat.accuracy)
                            .tint(stat.accuracy < 0.9 ? Theme.error : Theme.warning)

                        Text("\(Int((stat.accuracy * 100).rounded()))%")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(Theme.secondaryText)
                            .frame(width: 42, alignment: .trailing)

                        Text("\(stat.errors)")
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Theme.error.opacity(0.8))
                            .frame(width: 26, alignment: .trailing)
                    }
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// The keyboard choice (S9/S11): reachable without relaunching the app.
    private var keyboardCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Teclado")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.secondaryText)

            Picker("Teclado", selection: inputModeBinding) {
                ForEach(InputMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            .pickerStyle(.segmented)

            Text(model.inputMode.explanation)
                .font(.footnote)
                .foregroundStyle(Theme.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var inputModeBinding: Binding<InputMode> {
        Binding(
            get: { model.inputMode },
            set: { model.inputMode = $0 }
        )
    }

    private var resetCard: some View {
        Button {
            isConfirmingReset = true
        } label: {
            Text("Borrar historial")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.error)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}
