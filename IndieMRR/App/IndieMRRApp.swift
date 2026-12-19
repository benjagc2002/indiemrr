import SwiftUI

@main
struct IndieMRRApp: App {
    @State private var store: MetricsStore

    init() {
        KeysImporter.runIfRequested()
        HeadlessRefresh.runIfRequested()
        SnapshotExporter.runIfRequested()
        let store = MetricsStore()
        _store = State(initialValue: store)
        // Panels need a running NSApplication; start them once the run loop is up.
        DispatchQueue.main.async {
            IndieMRREdge.shared.start(store: store)
        }
    }

    var body: some Scene {
        MenuBarExtra {
            PopoverView(store: store)
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                if let title = store.menuBarTitle {
                    Text(title)
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.window)

        Window("IndieMRR Settings", id: "settings") {
            SettingsView(store: store)
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
    }
}
