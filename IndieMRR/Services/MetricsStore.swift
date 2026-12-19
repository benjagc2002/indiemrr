import AppKit
import Foundation
import Observation
import os
import WidgetKit

@Observable
@MainActor
final class MetricsStore {
    private static let logger = Logger(subsystem: "io.github.benjagc2002.indiemrr", category: "store")
    private static let refreshIntervalSeconds: TimeInterval = 30 * 60 // 30 minutes
    private static let popoverThrottleSeconds: TimeInterval = 60

    private enum DefaultsKey {
        static let appearanceMode = "indiemrr.appearanceMode"
        static let showEdgeTab = "indiemrr.showEdgeTab"
        static let goalAmount = "indiemrr.goalAmount"
        static let edgeSide = "indiemrr.edgeSide"
        static let edgeTabPosition = "indiemrr.edgeTabPosition"
    }

    private let keychain: any APIKeyStoring
    private let client: RevenueCatClient
    private let historyStore: MRRHistoryStore
    private let snapshotStore: SnapshotStore
    private let defaults: UserDefaults
    private let startBackgroundTimers: Bool

    private var pollingTask: Task<Void, Never>?
    private var wakeObserverTask: Task<Void, Never>?
    private var lastRefreshAttempt: Date?

    let isDemoMode: Bool

    var snapshot: WidgetSnapshot
    var keys: [RevenueCatKeyEntry] = []
    var isLoading: Bool = false
    var errorMessage: String?

    var appearanceMode: AppearanceMode {
        didSet {
            defaults.set(appearanceMode.rawValue, forKey: DefaultsKey.appearanceMode)
            snapshot.appearanceMode = appearanceMode
            if !isDemoMode {
                persistSnapshotAndReloadWidgets()
            }
        }
    }

    /// Whether the always-on-screen edge tab is shown.
    var showEdgeTab: Bool {
        didSet { defaults.set(showEdgeTab, forKey: DefaultsKey.showEdgeTab) }
    }

    /// Monthly MRR goal for the MRR ring.
    var goalAmount: Double {
        didSet {
            defaults.set(goalAmount, forKey: DefaultsKey.goalAmount)
            snapshot.goalAmount = goalAmount
            if !isDemoMode {
                persistSnapshotAndReloadWidgets()
            }
        }
    }

    var edgeSide: EdgeSide {
        didSet { defaults.set(edgeSide.rawValue, forKey: DefaultsKey.edgeSide) }
    }

    /// Vertical position of the edge nub: 0 = top, 1 = bottom of the free height. Default 70 % down.
    var edgeTabPosition: Double {
        didSet { defaults.set(edgeTabPosition, forKey: DefaultsKey.edgeTabPosition) }
    }

    var menuBarTitle: String? {
        guard snapshot.isConfigured else { return nil }
        return CurrencyFormatter.formatCompactCurrency(
            snapshot.totalMRR,
            symbol: snapshot.currencySymbol
        )
    }

    init(
        keychain: any APIKeyStoring = KeychainStore(),
        client: RevenueCatClient = RevenueCatClient(),
        historyStore: MRRHistoryStore = MRRHistoryStore(),
        snapshotStore: SnapshotStore = SnapshotStore(),
        defaults: UserDefaults = .standard,
        isDemoMode: Bool = DemoData.isDemoLaunch(),
        startBackgroundTimers: Bool = true
    ) {
        self.keychain = keychain
        self.client = client
        self.historyStore = historyStore
        self.snapshotStore = snapshotStore
        self.defaults = defaults
        self.isDemoMode = isDemoMode
        self.startBackgroundTimers = startBackgroundTimers

        let savedAppearance = defaults.string(forKey: DefaultsKey.appearanceMode)
            .flatMap(AppearanceMode.init(rawValue:)) ?? .automatic
        self.appearanceMode = savedAppearance
        self.showEdgeTab = defaults.object(forKey: DefaultsKey.showEdgeTab) as? Bool ?? true
        let savedGoal = defaults.object(forKey: DefaultsKey.goalAmount) as? Double
        let initialGoal = GoalProgress.sanitizedGoal(
            savedGoal ?? (isDemoMode ? DemoData.goalAmount : GoalProgress.defaultGoal)
        )
        self.goalAmount = initialGoal
        self.edgeSide = defaults.string(forKey: DefaultsKey.edgeSide)
            .flatMap(EdgeSide.init(rawValue:)) ?? .right

        self.edgeTabPosition = defaults.object(forKey: DefaultsKey.edgeTabPosition) as? Double
            ?? EdgeNubMetrics.defaultVerticalPosition

        if isDemoMode {
            var demo = DemoData.snapshot(appearanceMode: savedAppearance)
            demo.goalAmount = initialGoal
            self.snapshot = demo
        } else {
            if var cached = snapshotStore.load() {
                cached.appearanceMode = savedAppearance
                cached.goalAmount = initialGoal
                self.snapshot = cached
            } else {
                self.snapshot = .unconfigured(appearanceMode: savedAppearance)
            }
            bootstrapLiveMode()
        }
    }

    func stop() {
        pollingTask?.cancel()
        pollingTask = nil
        wakeObserverTask?.cancel()
        wakeObserverTask = nil
    }

    func testKey(_ secretKey: String) async throws -> [RevenueCatProject] {
        try await client.testKey(secretKey)
    }

    func addKey(label: String, secretKey: String) throws {
        guard !isDemoMode else { return }
        let entry = RevenueCatKeyEntry(label: label, secretKey: secretKey)
        guard entry.isValidFormat else {
            throw RevenueCatError.invalidKeyFormat
        }

        var updated = keys
        if let existingIndex = updated.firstIndex(where: { $0.trimmedSecretKey == entry.trimmedSecretKey }) {
            updated[existingIndex].label = entry.label
        } else {
            updated.append(entry)
        }

        try keychain.save(updated)
        keys = updated
        errorMessage = nil

        restartPolling()
        Task {
            await refresh(force: true)
        }
    }

    func removeKey(id: UUID) throws {
        guard !isDemoMode else { return }
        let updated = keys.filter { $0.id != id }
        try keychain.save(updated)
        keys = updated

        if updated.isEmpty {
            pollingTask?.cancel()
            pollingTask = nil
            errorMessage = nil
            snapshot = .unconfigured(appearanceMode: appearanceMode)
            persistSnapshotAndReloadWidgets()
        } else {
            Task {
                await refresh(force: true)
            }
        }
    }

    func refreshIfNeededOnPopoverOpen() {
        guard !isDemoMode, !keys.isEmpty, !isLoading else { return }
        if let lastAttempt = lastRefreshAttempt,
           Date().timeIntervalSince(lastAttempt) < Self.popoverThrottleSeconds
        {
            return
        }
        Task {
            await refresh(force: false)
        }
    }

    func refresh(force: Bool = true) async {
        if isDemoMode {
            snapshot = DemoData.snapshot(appearanceMode: appearanceMode)
            snapshot.goalAmount = goalAmount
            errorMessage = nil
            return
        }

        guard !isLoading else { return }

        let loadedKeys: [RevenueCatKeyEntry]
        do {
            loadedKeys = try keychain.load()
            keys = loadedKeys
        } catch {
            Self.logger.error("Failed to read Keychain keys: \(error.localizedDescription, privacy: .public)")
            errorMessage = error.localizedDescription
            return
        }

        guard !loadedKeys.isEmpty else {
            snapshot = .unconfigured(appearanceMode: appearanceMode)
            errorMessage = nil
            persistSnapshotAndReloadWidgets()
            return
        }

        if !force,
           let lastUpdated = snapshot.lastUpdated,
           Date().timeIntervalSince(lastUpdated) < Self.refreshIntervalSeconds
        {
            return
        }

        lastRefreshAttempt = Date()
        isLoading = true
        defer { isLoading = false }

        do {
            let now = Date()
            let projectMetrics = try await client.fetchAllProjectMetrics(keys: loadedKeys)
            let updatedHistory: MRRHistoryData
            do {
                updatedHistory = try historyStore.record(projects: projectMetrics, on: now)
            } catch {
                Self.logger.error("Failed to persist MRR history: \(error.localizedDescription, privacy: .public)")
                updatedHistory = historyStore.load()
            }

            let nextSnapshot = MetricsAggregator.aggregate(
                projects: projectMetrics,
                history: updatedHistory,
                appearanceMode: appearanceMode,
                asOf: now,
                lastError: nil
            )

            snapshot = nextSnapshot
            errorMessage = nil
            persistSnapshotAndReloadWidgets()
        } catch {
            Self.logger.error("RevenueCat refresh failed: \(error.localizedDescription, privacy: .public)")
            errorMessage = error.localizedDescription
        }
    }

    private func bootstrapLiveMode() {
        do {
            keys = try keychain.load()
        } catch {
            Self.logger.error("Failed to load Keychain keys on launch: \(error.localizedDescription, privacy: .public)")
            keys = []
        }

        if keys.isEmpty {
            snapshot = .unconfigured(appearanceMode: appearanceMode)
            persistSnapshotAndReloadWidgets()
        }

        guard startBackgroundTimers else { return }
        startWakeObserver()

        if !keys.isEmpty {
            restartPolling()
            Task {
                await refresh(force: true)
            }
        }
    }

    private func restartPolling() {
        guard startBackgroundTimers else { return }
        pollingTask?.cancel()

        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    try await Task.sleep(for: .seconds(Self.refreshIntervalSeconds))
                } catch {
                    return
                }
                guard let self, !Task.isCancelled else { return }
                await self.refresh(force: true)
            }
        }
    }

    private func startWakeObserver() {
        wakeObserverTask?.cancel()
        wakeObserverTask = Task { [weak self] in
            let stream = NSWorkspace.shared.notificationCenter.notifications(
                named: NSWorkspace.didWakeNotification
            )
            for await _ in stream {
                guard !Task.isCancelled else { return }
                // Give macOS networking a brief moment to reconnect after wake.
                try? await Task.sleep(for: .seconds(4))
                guard let self, !Task.isCancelled, !self.keys.isEmpty else { continue }
                await self.refresh(force: true)
            }
        }
    }

    private func persistSnapshotAndReloadWidgets() {
        snapshot.goalAmount = goalAmount
        do {
            try snapshotStore.save(snapshot)
        } catch {
            Self.logger.error("Failed to write widget snapshot: \(error.localizedDescription, privacy: .public)")
        }
        // Plain mirror outside the App Group, for companion tools (e.g. Dial) that can't open the
        // group container. Same non-secret content as the widget snapshot: no keys, ever.
        do {
            try SnapshotStore.companionMirror.save(snapshot)
        } catch {
            Self.logger.error("Failed to write companion snapshot: \(error.localizedDescription, privacy: .public)")
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
