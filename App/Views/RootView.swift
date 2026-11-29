import SwiftUI

struct RootView: View {
    @State private var showStats = false

    var body: some View {
        NavigationStack {
            DrillListView()
                .navigationDestination(for: Drill.self) { drill in
                    DrillView(drill: drill)
                }
                .navigationDestination(for: CascadeRoute.self) { _ in
                    CascadaView()
                }
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            showStats = true
                        } label: {
                            Image(systemName: "chart.bar.fill")
                        }
                        .accessibilityLabel("Estadísticas")
                    }
                }
        }
        .sheet(isPresented: $showStats) {
            StatsView()
        }
    }
}
