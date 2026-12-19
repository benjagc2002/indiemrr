import Foundation

/// Headless refresh: `IndieMRR -refreshSnapshot` loads the keys from the Keychain, runs the same refresh as the
/// menu-bar app (partial key failures included), writes `snapshot.json` (App Group + companion mirror) and exits,
/// without opening a window, an edge panel or a menu-bar item. Meant for companion tools that read the snapshot.
///
/// Exit code: 0 when the snapshot was refreshed (even if one key failed), 1 when there are no keys or every key failed.
@MainActor
enum HeadlessRefresh {
    static func isRequested(arguments: [String] = CommandLine.arguments) -> Bool {
        arguments.contains("-refreshSnapshot")
    }

    static func exitCode(for outcome: MetricsStore.RefreshOutcome) -> Int32 {
        outcome == .succeeded ? 0 : 1
    }

    /// Refreshes `store` once and returns the process exit code.
    static func run(store: MetricsStore) async -> Int32 {
        await store.refresh(force: true)
        return exitCode(for: store.lastRefreshOutcome)
    }

    static func runIfRequested(arguments: [String] = CommandLine.arguments) {
        guard isRequested(arguments: arguments) else { return }
        let store = MetricsStore(isDemoMode: false, startBackgroundTimers: false)
        var code: Int32?
        Task { @MainActor in
            code = await run(store: store)
        }
        // The SwiftUI scene has not started yet; spin the main run loop until the refresh is done.
        while code == nil {
            RunLoop.main.run(mode: .default, before: Date(timeIntervalSinceNow: 0.1))
        }
        let result = code ?? 1
        if result != 0 {
            let reason = store.errorMessage ?? "no RevenueCat keys"
            FileHandle.standardError.write(Data("Refresh failed: \(reason)\n".utf8))
        } else {
            print("Snapshot refreshed.")
        }
        exit(result)
    }
}
