import Foundation

/// Persists non-secret `WidgetSnapshot` JSON in the shared App Group container
/// so `IndieMRRWidgets` can read it without ever accessing API keys.
struct SnapshotStore: Sendable {
    let fileURL: URL

    init(fileURL: URL? = nil, appGroupID: String = AppGroup.identifier) {
        if let fileURL {
            self.fileURL = fileURL
        } else if let groupURL = FileManager.default.containerURL(
            forSecurityApplicationGroupIdentifier: appGroupID
        ) {
            self.fileURL = groupURL.appendingPathComponent(AppGroup.snapshotFileName)
        } else {
            let appSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
            self.fileURL = appSupport
                .appendingPathComponent("IndieMRR", isDirectory: true)
                .appendingPathComponent(AppGroup.snapshotFileName)
        }
    }

    /// `~/Library/Application Support/IndieMRR/snapshot.json`, readable by any local tool.
    static var companionMirror: SnapshotStore {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return SnapshotStore(fileURL: appSupport
            .appendingPathComponent("IndieMRR", isDirectory: true)
            .appendingPathComponent(AppGroup.snapshotFileName))
    }

    func load() -> WidgetSnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(WidgetSnapshot.self, from: data)
    }

    func save(_ snapshot: WidgetSnapshot) throws {
        let dir = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(snapshot)
        try data.write(to: fileURL, options: .atomic)
    }

    func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }
}
